;;;; coordinator.lisp - Shutdown coordinator implementation

(in-package #:cl-graceful)

;;; ============================================================
;;; States
;;; ============================================================

(defconstant +running+ :running
             "Coordinator is running normally.")

(defconstant +shutting-down+ :shutting-down
             "Shutdown has been initiated.")

(defconstant +stopped+ :stopped
             "All components have been shut down.")

;;; ============================================================
;;; Component Protocol
;;; ============================================================

(defgeneric component-shutdown (component &key timeout)
  (:documentation "Shut down COMPONENT within TIMEOUT seconds.

Implementations should:
1. Stop accepting new work
2. Finish in-flight work (within timeout)
3. Release resources
4. Return T on success, NIL on timeout/failure"))

(defgeneric component-name (component)
  (:documentation "Return human-readable name for COMPONENT."))

;; Default: use class name
(defmethod component-name (component)
  (format nil "~a" (type-of component)))

;;; ============================================================
;;; Registered Component Entry
;;; ============================================================

(defstruct component-entry
  "Entry in the coordinator's component list."
  component
  (priority 100 :type integer)
  (name nil :type (or null string)))

;;; ============================================================
;;; Shutdown Coordinator
;;; ============================================================

(defclass shutdown-coordinator ()
    ((components
      :initform nil
      :accessor %coordinator-components
      :documentation "List of component-entry structs")
     (state
      :initform +running+
      :accessor %coordinator-state
      :documentation "Current state: :running, :shutting-down, :stopped")
     (default-timeout
      :initarg :timeout
      :initform 30
      :reader coordinator-timeout
      :documentation "Default shutdown timeout per component")
     (shutdown-reason
      :initform nil
      :accessor %coordinator-reason
      :documentation "Reason for shutdown (string or condition)")
     (lock
      :initform (bt:make-lock "shutdown-coordinator")
      :reader %coordinator-lock)
     (condition-var
      :initform (bt:make-condition-variable :name "shutdown-cv")
      :reader %coordinator-cv)
     (on-shutdown
      :initarg :on-shutdown
      :initform nil
      :accessor coordinator-on-shutdown
      :documentation "Callback (reason) called when shutdown starts")
     (on-complete
      :initarg :on-complete
      :initform nil
      :accessor coordinator-on-complete
      :documentation "Callback () called when shutdown completes"))
  (:documentation "Coordinates graceful shutdown of multiple components."))

(defmethod print-object ((coord shutdown-coordinator) stream)
  (print-unreadable-object (coord stream :type t)
    (format stream "~a components=~d"
      (%coordinator-state coord)
      (length (%coordinator-components coord)))))

;;; ============================================================
;;; Constructor
;;; ============================================================

(defun make-coordinator (&key (timeout 30)
                              on-shutdown
                              on-complete)
  "Create a new shutdown coordinator.

TIMEOUT: Default per-component shutdown timeout (seconds)
ON-SHUTDOWN: Callback (reason) when shutdown begins
ON-COMPLETE: Callback () when shutdown finishes"
  (make-instance 'shutdown-coordinator
    :timeout timeout
    :on-shutdown on-shutdown
    :on-complete on-complete))

;;; ============================================================
;;; Registration
;;; ============================================================

(defun register (coordinator component &key (priority 100) name)
  "Register COMPONENT for managed shutdown.

PRIORITY: Lower numbers shut down first (default 100)
NAME: Human-readable name (default: class name)

Example:
  (register coord *database-pool* :priority 50 :name \"Database\")
  (register coord *http-server* :priority 100 :name \"HTTP Server\")"
  (bt:with-lock-held ((%coordinator-lock coordinator))
    (when (eq (%coordinator-state coordinator) +running+)
          (push (make-component-entry
                 :component component
                 :priority priority
                 :name (or name (component-name component)))
                (%coordinator-components coordinator))))
  t)

(defun unregister (coordinator component)
  "Remove COMPONENT from managed shutdown."
  (bt:with-lock-held ((%coordinator-lock coordinator))
    (setf (%coordinator-components coordinator)
      (remove component (%coordinator-components coordinator)
        :key #'component-entry-component)))
  t)

;;; ============================================================
;;; State Query
;;; ============================================================

(defun shutdown-state (coordinator)
  "Return current state: :running, :shutting-down, or :stopped."
  (%coordinator-state coordinator))

(defun wait-for-shutdown (coordinator &key timeout)
  "Block until shutdown is initiated.

Returns the shutdown reason, or NIL if timeout expires."
  (bt:with-lock-held ((%coordinator-lock coordinator))
    (loop while (eq (%coordinator-state coordinator) +running+)
          do (unless (bt:condition-wait (%coordinator-cv coordinator)
                                        (%coordinator-lock coordinator)
                                        :timeout (or timeout 1.0))
               (when timeout
                     (return-from wait-for-shutdown nil))))
    (%coordinator-reason coordinator)))

;;; ============================================================
;;; Shutdown Execution
;;; ============================================================

(defun initiate-shutdown (coordinator &key reason (timeout nil))
  "Begin graceful shutdown.

REASON: Reason for shutdown (string, for logging)
TIMEOUT: Override default per-component timeout

Returns T when shutdown completes, NIL if already shutting down."
  (let ((components nil)
        (actual-timeout (or timeout (coordinator-timeout coordinator))))
    ;; Transition to shutting-down state
    (bt:with-lock-held ((%coordinator-lock coordinator))
      (unless (eq (%coordinator-state coordinator) +running+)
        (return-from initiate-shutdown nil))
      (setf (%coordinator-state coordinator) +shutting-down+)
      (setf (%coordinator-reason coordinator) reason)
      ;; Copy and sort components by priority
      (setf components (sort (copy-list (%coordinator-components coordinator))
                           #'< :key #'component-entry-priority))
      ;; Wake up any waiters
      (bt:condition-notify (%coordinator-cv coordinator)))

    ;; Call on-shutdown callback
    (when (coordinator-on-shutdown coordinator)
          (ignore-errors
            (funcall (coordinator-on-shutdown coordinator) reason)))

    ;; Shut down components in priority order
    (dolist (entry components)
      (let ((name (component-entry-name entry))
            (comp (component-entry-component entry)))
        (handler-case
            (progn
             (format *trace-output* "~&Shutting down: ~a~%" name)
             (component-shutdown comp :timeout actual-timeout))
          (error (e)
            (format *error-output* "~&Error shutting down ~a: ~a~%" name e)))))

    ;; Transition to stopped
    (bt:with-lock-held ((%coordinator-lock coordinator))
      (setf (%coordinator-state coordinator) +stopped+)
      (bt:condition-notify (%coordinator-cv coordinator)))

    ;; Call on-complete callback
    (when (coordinator-on-complete coordinator)
          (ignore-errors
            (funcall (coordinator-on-complete coordinator))))

    t))
