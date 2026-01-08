;;;; limiter.lisp - Token bucket rate limiter implementation

(in-package #:cl-rate-limit)

;;; ============================================================
;;; Conditions
;;; ============================================================

(define-condition rate-limit-exceeded (error)
    ((limiter :initarg :limiter :reader rate-limit-limiter)
     (key :initarg :key :initform nil :reader rate-limit-key))
  (:report (lambda (c stream)
             (format stream "Rate limit exceeded~@[ for key ~s~]"
               (rate-limit-key c))))
  (:documentation "Signaled when rate limit is exceeded and blocking is disabled."))

(define-condition rate-limit-timeout (error)
    ((limiter :initarg :limiter :reader rate-limit-limiter)
     (timeout :initarg :timeout :reader rate-limit-timeout-value))
  (:report (lambda (c stream)
             (format stream "Rate limit timeout after ~,1f seconds"
               (rate-limit-timeout-value c))))
  (:documentation "Signaled when timeout expires waiting for a token."))

;;; ============================================================
;;; Rate Limiter Class
;;; ============================================================

(defclass rate-limiter ()
    ((rate
      :initarg :rate
      :initform 10.0d0
      :reader limiter-rate
      :type double-float
      :documentation "Tokens added per second")
     (burst
      :initarg :burst
      :initform 10
      :reader limiter-burst
      :type (integer 1 *)
      :documentation "Maximum tokens that can accumulate")
     (tokens
      :initform nil
      :accessor %limiter-tokens
      :type (or null double-float)
      :documentation "Current available tokens")
     (last-update
      :initform nil
      :accessor %limiter-last-update
      :documentation "Last token refill time (internal-real-time)")
     (lock
      :initform (bt:make-lock "rate-limiter")
      :reader %limiter-lock)
     (condition-var
      :initform (bt:make-condition-variable :name "rate-limiter-cv")
      :reader %limiter-cv))
  (:documentation "Token bucket rate limiter with configurable rate and burst size."))

(defmethod initialize-instance :after ((limiter rate-limiter) &key)
  "Initialize tokens to burst size."
  (setf (%limiter-tokens limiter) (coerce (limiter-burst limiter) 'double-float))
  (setf (%limiter-last-update limiter) (get-internal-real-time)))

(defmethod print-object ((limiter rate-limiter) stream)
  (print-unreadable-object (limiter stream :type t)
    (format stream "~,1f/s burst=~d tokens=~,1f"
      (limiter-rate limiter)
      (limiter-burst limiter)
      (or (%limiter-tokens limiter) 0.0d0))))

;;; ============================================================
;;; Constructor
;;; ============================================================

(defun make-limiter (&key (rate 10.0) (burst nil))
  "Create a new rate limiter.

RATE: Tokens per second (default 10.0)
BURST: Maximum accumulated tokens (default = rate, allowing 1 second burst)"
  (make-instance 'rate-limiter
    :rate (coerce rate 'double-float)
    :burst (or burst (ceiling rate))))

;;; ============================================================
;;; Token Management
;;; ============================================================

(defun %refill-tokens (limiter)
  "Refill tokens based on elapsed time. Must be called with lock held."
  (let* ((now (get-internal-real-time))
         (last (%limiter-last-update limiter))
         (elapsed-seconds (/ (- now last)
                             (coerce internal-time-units-per-second 'double-float)))
         (new-tokens (* elapsed-seconds (limiter-rate limiter)))
         (current (%limiter-tokens limiter))
         (max-tokens (coerce (limiter-burst limiter) 'double-float)))
    (setf (%limiter-tokens limiter) (min max-tokens (+ current new-tokens)))
    (setf (%limiter-last-update limiter) now)))

(defun limiter-tokens (limiter)
  "Return current available tokens (thread-safe snapshot)."
  (bt:with-lock-held ((%limiter-lock limiter))
    (%refill-tokens limiter)
    (%limiter-tokens limiter)))

;;; ============================================================
;;; Main API
;;; ============================================================

(defgeneric acquire (limiter &key timeout block-p)
  (:documentation "Acquire a token from LIMITER.

TIMEOUT: Maximum seconds to wait (nil = wait forever)
BLOCK-P: If T (default), block until token available.
         If NIL, signal RATE-LIMIT-EXCEEDED immediately if no token.

Returns T if token acquired.
Signals RATE-LIMIT-EXCEEDED if BLOCK-P is NIL and no token available.
Signals RATE-LIMIT-TIMEOUT if TIMEOUT expires."))

(defmethod acquire ((limiter rate-limiter) &key timeout (block-p t))
  (bt:with-lock-held ((%limiter-lock limiter))
    (let ((deadline (when timeout
                          (+ (get-internal-real-time)
                             (* timeout internal-time-units-per-second)))))
      (loop
       (%refill-tokens limiter)
       (when (>= (%limiter-tokens limiter) 1.0d0)
             (decf (%limiter-tokens limiter) 1.0d0)
             (return t))
       ;; No token available
       (unless block-p
         (error 'rate-limit-exceeded :limiter limiter))
       ;; Check timeout
       (when (and deadline (>= (get-internal-real-time) deadline))
             (error 'rate-limit-timeout :limiter limiter :timeout timeout))
       ;; Wait for token (with timeout)
       (let ((wait-time (if deadline
                            (max 0.001
                              (/ (- deadline (get-internal-real-time))
                                 internal-time-units-per-second))
                            ;; Wait for one token to regenerate
                            (/ 1.0 (limiter-rate limiter)))))
         (bt:condition-wait (%limiter-cv limiter)
                            (%limiter-lock limiter)
                            :timeout wait-time))))))

(defgeneric try-acquire (limiter &key)
  (:documentation "Non-blocking token acquisition. Returns T if acquired, NIL otherwise."))

(defmethod try-acquire ((limiter rate-limiter) &key)
  (handler-case
      (acquire limiter :block-p nil)
    (rate-limit-exceeded () nil)))

(defgeneric release (limiter &key tokens)
  (:documentation "Return tokens to the limiter (for compensation/refund)."))

(defmethod release ((limiter rate-limiter) &key (tokens 1))
  (bt:with-lock-held ((%limiter-lock limiter))
    (let ((max-tokens (coerce (limiter-burst limiter) 'double-float)))
      (setf (%limiter-tokens limiter)
        (min max-tokens (+ (%limiter-tokens limiter) tokens)))
      ;; Wake up any waiting threads
      (bt:condition-notify (%limiter-cv limiter))))
  t)

(defgeneric limiter-stats (limiter &key)
  (:documentation "Return statistics about the limiter as a plist."))

(defmethod limiter-stats ((limiter rate-limiter) &key)
  (bt:with-lock-held ((%limiter-lock limiter))
    (%refill-tokens limiter)
    (list :tokens (%limiter-tokens limiter)
          :rate (limiter-rate limiter)
          :burst (limiter-burst limiter)
          :utilization (- 1.0 (/ (%limiter-tokens limiter)
                                 (limiter-burst limiter))))))

;;; ============================================================
;;; Macro Interface
;;; ============================================================

(defmacro with-rate-limit ((limiter &key timeout) &body body)
  "Execute BODY after acquiring a token from LIMITER.

Example:
  (with-rate-limit (*api-limiter* :timeout 5.0)
    (make-api-call))"
  `(progn
    (acquire ,limiter :timeout ,timeout)
    ,@body))
