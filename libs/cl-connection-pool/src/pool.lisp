;;;; pool.lisp - Generic resource pool implementation

(in-package #:cl-connection-pool)

;;; ============================================================
;;; Conditions
;;; ============================================================

(define-condition pool-exhausted (error)
  ((pool :initarg :pool :reader pool-exhausted-pool))
  (:report (lambda (c stream)
             (declare (ignore c))
             (format stream "Pool exhausted: no resources available")))
  (:documentation "Signaled when pool has no resources and max-size reached."))

(define-condition pool-timeout (error)
  ((pool :initarg :pool :reader pool-timeout-pool)
   (timeout :initarg :timeout :reader pool-timeout-value))
  (:report (lambda (c stream)
             (format stream "Pool timeout after ~,1f seconds"
                     (pool-timeout-value c))))
  (:documentation "Signaled when timeout expires waiting for a resource."))

(define-condition pool-shutdown-error (error)
  ((pool :initarg :pool :reader pool-shutdown-error-pool))
  (:report (lambda (c stream)
             (declare (ignore c))
             (format stream "Pool has been shut down")))
  (:documentation "Signaled when attempting to use a shut down pool."))

;;; ============================================================
;;; Pooled Resource Wrapper
;;; ============================================================

(defstruct (pooled-resource (:constructor %make-pooled-resource))
  "Wrapper for a pooled resource with metadata."
  (resource nil)
  (created-at (get-internal-real-time) :type integer)
  (last-used (get-internal-real-time) :type integer))

;;; ============================================================
;;; Resource Pool Class
;;; ============================================================

(defclass resource-pool ()
  ((max-size
    :initarg :max-size
    :initform 10
    :reader pool-max-size
    :documentation "Maximum number of resources in the pool")
   (min-size
    :initarg :min-size
    :initform 0
    :reader pool-min-size
    :documentation "Minimum resources to keep (warm pool)")
   (idle-timeout
    :initarg :idle-timeout
    :initform 60
    :reader pool-idle-timeout
    :documentation "Seconds before idle resource is evicted")
   (max-lifetime
    :initarg :max-lifetime
    :initform 3600
    :reader pool-max-lifetime
    :documentation "Maximum seconds a resource can live")
   (create-fn
    :initarg :create
    :initform (error ":create function required")
    :reader pool-create-fn
    :documentation "Function to create new resource")
   (destroy-fn
    :initarg :destroy
    :initform #'identity
    :reader pool-destroy-fn
    :documentation "Function to destroy resource")
   (validate-fn
    :initarg :validate
    :initform (constantly t)
    :reader pool-validate-fn
    :documentation "Function to check if resource is still valid")
   ;; Internal state
   (idle-resources
    :initform nil
    :accessor %pool-idle
    :documentation "List of idle pooled-resource wrappers")
   (active-count
    :initform 0
    :accessor %pool-active-count
    :documentation "Number of resources currently in use")
   (total-created
    :initform 0
    :accessor %pool-total-created
    :documentation "Total resources created over lifetime")
   (shutdown-p
    :initform nil
    :accessor %pool-shutdown-p
    :documentation "T if pool has been shut down")
   (lock
    :initform (bt:make-lock "resource-pool")
    :reader %pool-lock)
   (condition-var
    :initform (bt:make-condition-variable :name "resource-pool-cv")
    :reader %pool-cv))
  (:documentation "Generic resource pool with health checks and idle eviction."))

(defmethod print-object ((pool resource-pool) stream)
  (print-unreadable-object (pool stream :type t)
    (format stream "max=~d idle=~d active=~d~@[ SHUTDOWN~]"
            (pool-max-size pool)
            (length (%pool-idle pool))
            (%pool-active-count pool)
            (%pool-shutdown-p pool))))

;;; ============================================================
;;; Constructor
;;; ============================================================

(defun make-pool (&key (max-size 10)
                       (min-size 0)
                       (idle-timeout 60)
                       (max-lifetime 3600)
                       create
                       (destroy #'identity)
                       (validate (constantly t)))
  "Create a new resource pool.

CREATE: Function that creates a new resource (required)
DESTROY: Function that destroys a resource (default: identity)
VALIDATE: Function that checks if resource is valid (default: always true)
MAX-SIZE: Maximum pool size (default: 10)
MIN-SIZE: Minimum resources to maintain (default: 0)
IDLE-TIMEOUT: Seconds before evicting idle resource (default: 60)
MAX-LIFETIME: Maximum resource age in seconds (default: 3600)"
  (unless create
    (error ":CREATE function is required"))
  (make-instance 'resource-pool
                 :max-size max-size
                 :min-size min-size
                 :idle-timeout idle-timeout
                 :max-lifetime max-lifetime
                 :create create
                 :destroy destroy
                 :validate validate))

;;; ============================================================
;;; Internal Helpers
;;; ============================================================

(defun %resource-expired-p (pool wrapper now)
  "Check if resource has exceeded max lifetime."
  (let ((age (/ (- now (pooled-resource-created-at wrapper))
                internal-time-units-per-second)))
    (> age (pool-max-lifetime pool))))

(defun %resource-idle-too-long-p (pool wrapper now)
  "Check if resource has been idle too long."
  (let ((idle-time (/ (- now (pooled-resource-last-used wrapper))
                      internal-time-units-per-second)))
    (> idle-time (pool-idle-timeout pool))))

(defun %create-resource (pool)
  "Create a new pooled resource."
  (let ((resource (funcall (pool-create-fn pool))))
    (incf (%pool-total-created pool))
    (%make-pooled-resource :resource resource)))

(defun %destroy-resource (pool wrapper)
  "Destroy a pooled resource."
  (ignore-errors
    (funcall (pool-destroy-fn pool) (pooled-resource-resource wrapper))))

(defun %validate-resource (pool wrapper)
  "Check if resource is still valid."
  (ignore-errors
    (funcall (pool-validate-fn pool) (pooled-resource-resource wrapper))))

;;; ============================================================
;;; Main API
;;; ============================================================

(defun pool-acquire (pool &key (timeout nil) (block-p t))
  "Acquire a resource from the pool.

TIMEOUT: Maximum seconds to wait (nil = wait forever)
BLOCK-P: If T, block until available; if NIL, error immediately

Returns the raw resource (not the wrapper)."
  (bt:with-lock-held ((%pool-lock pool))
    (when (%pool-shutdown-p pool)
      (error 'pool-shutdown-error :pool pool))
    
    (let ((deadline (when timeout
                      (+ (get-internal-real-time)
                         (* timeout internal-time-units-per-second))))
          (now (get-internal-real-time)))
      (loop
        ;; Try to get an idle resource
        (loop while (%pool-idle pool)
              for wrapper = (pop (%pool-idle pool))
              do
                 ;; Check if expired or invalid
                 (cond
                   ((%resource-expired-p pool wrapper now)
                    (%destroy-resource pool wrapper))
                   ((not (%validate-resource pool wrapper))
                    (%destroy-resource pool wrapper))
                   (t
                    ;; Good resource
                    (setf (pooled-resource-last-used wrapper) now)
                    (incf (%pool-active-count pool))
                    (return-from pool-acquire (pooled-resource-resource wrapper)))))
        
        ;; No idle resources - can we create a new one?
        (let ((total (+ (%pool-active-count pool) (length (%pool-idle pool)))))
          (when (< total (pool-max-size pool))
            (let ((wrapper (%create-resource pool)))
              (incf (%pool-active-count pool))
              (return-from pool-acquire (pooled-resource-resource wrapper)))))
        
        ;; Pool exhausted
        (unless block-p
          (error 'pool-exhausted :pool pool))
        
        ;; Check timeout
        (when (and deadline (>= (get-internal-real-time) deadline))
          (error 'pool-timeout :pool pool :timeout timeout))
        
        ;; Wait for resource to be released
        (let ((wait-time (if deadline
                             (/ (- deadline (get-internal-real-time))
                                internal-time-units-per-second)
                             1.0)))
          (bt:condition-wait (%pool-cv pool) 
                             (%pool-lock pool)
                             :timeout (max 0.01 wait-time)))
        (setf now (get-internal-real-time))))))

(defun pool-release (pool resource)
  "Return a resource to the pool."
  (bt:with-lock-held ((%pool-lock pool))
    (decf (%pool-active-count pool))
    (cond
      ((%pool-shutdown-p pool)
       ;; Pool is shutting down, destroy the resource
       (ignore-errors
         (funcall (pool-destroy-fn pool) resource)))
      (t
       ;; Return to idle pool
       (let ((wrapper (%make-pooled-resource 
                        :resource resource
                        :created-at (get-internal-real-time)
                        :last-used (get-internal-real-time))))
         (push wrapper (%pool-idle pool)))
       ;; Wake up a waiter
       (bt:condition-notify (%pool-cv pool)))))
  t)

(defun pool-invalidate (pool resource)
  "Remove a resource from the pool without returning it.
Use when a resource is known to be broken."
  (bt:with-lock-held ((%pool-lock pool))
    (decf (%pool-active-count pool))
    (ignore-errors
      (funcall (pool-destroy-fn pool) resource))
    ;; Wake up a waiter (new resource can be created)
    (bt:condition-notify (%pool-cv pool)))
  t)

(defun pool-shutdown (pool &key (timeout 30))
  "Shut down the pool, destroying all resources.

TIMEOUT: Max seconds to wait for active resources to be released."
  (bt:with-lock-held ((%pool-lock pool))
    (setf (%pool-shutdown-p pool) t)
    
    ;; Destroy all idle resources
    (dolist (wrapper (%pool-idle pool))
      (%destroy-resource pool wrapper))
    (setf (%pool-idle pool) nil)
    
    ;; Wait for active resources
    (let ((deadline (+ (get-internal-real-time)
                       (* timeout internal-time-units-per-second))))
      (loop while (and (> (%pool-active-count pool) 0)
                       (< (get-internal-real-time) deadline))
            do (bt:condition-wait (%pool-cv pool) 
                                  (%pool-lock pool)
                                  :timeout 0.1))))
  t)

(defun pool-stats (pool)
  "Return pool statistics as a plist."
  (bt:with-lock-held ((%pool-lock pool))
    (list :max-size (pool-max-size pool)
          :idle-count (length (%pool-idle pool))
          :active-count (%pool-active-count pool)
          :total-created (%pool-total-created pool)
          :shutdown-p (%pool-shutdown-p pool))))

;;; ============================================================
;;; Macro Interface
;;; ============================================================

(defmacro with-pooled-resource ((var pool &key timeout) &body body)
  "Execute BODY with VAR bound to a pooled resource.
Resource is automatically released (or invalidated on error)."
  (let ((pool-var (gensym "POOL"))
        (resource-var (gensym "RESOURCE"))
        (success-var (gensym "SUCCESS")))
    `(let* ((,pool-var ,pool)
            (,resource-var (pool-acquire ,pool-var :timeout ,timeout))
            (,success-var nil))
       (unwind-protect
            (prog1
                (let ((,var ,resource-var))
                  ,@body)
              (setf ,success-var t))
         (if ,success-var
             (pool-release ,pool-var ,resource-var)
             (pool-invalidate ,pool-var ,resource-var))))))
