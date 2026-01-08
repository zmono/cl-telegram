;;;; keyed-limiter.lisp - Per-key rate limiting

(in-package #:cl-rate-limit)

;;; ============================================================
;;; Keyed Rate Limiter
;;; ============================================================

(defclass keyed-rate-limiter ()
  ((default-rate
    :initarg :rate
    :initform 10.0d0
    :reader keyed-limiter-rate
    :documentation "Default rate for new keys")
   (default-burst
    :initarg :burst
    :initform nil
    :reader keyed-limiter-burst
    :documentation "Default burst for new keys")
   (limiters
    :initform (make-hash-table :test 'equal)
    :reader %keyed-limiters
    :documentation "Hash table of key -> rate-limiter")
   (lock
    :initform (bt:make-lock "keyed-rate-limiter")
    :reader %keyed-lock))
  (:documentation "Rate limiter that maintains separate limits per key.

Useful for per-user, per-IP, or per-resource rate limiting."))

(defmethod print-object ((limiter keyed-rate-limiter) stream)
  (print-unreadable-object (limiter stream :type t)
    (format stream "~,1f/s keys=~d"
            (keyed-limiter-rate limiter)
            (hash-table-count (%keyed-limiters limiter)))))

;;; ============================================================
;;; Constructor
;;; ============================================================

(defun make-keyed-limiter (&key (rate 10.0) (burst nil))
  "Create a keyed rate limiter.

Each unique key gets its own independent rate limit.

RATE: Tokens per second per key (default 10.0)
BURST: Maximum accumulated tokens per key (default = rate)"
  (make-instance 'keyed-rate-limiter
                 :rate (coerce rate 'double-float)
                 :burst (or burst (ceiling rate))))

;;; ============================================================
;;; Internal: Get or Create Limiter for Key
;;; ============================================================

(defun %get-limiter (keyed-limiter key)
  "Get or create a limiter for KEY. Must be called with lock held."
  (let ((limiters (%keyed-limiters keyed-limiter)))
    (or (gethash key limiters)
        (setf (gethash key limiters)
              (make-limiter :rate (keyed-limiter-rate keyed-limiter)
                           :burst (or (keyed-limiter-burst keyed-limiter)
                                     (ceiling (keyed-limiter-rate keyed-limiter))))))))

;;; ============================================================
;;; Main API for Keyed Limiter
;;; ============================================================

(defmethod acquire ((limiter keyed-rate-limiter) &key key timeout (block-p t))
  "Acquire a token for KEY from the keyed limiter.

KEY: The key to rate limit (string, number, or any equal-comparable value)
TIMEOUT: Maximum seconds to wait
BLOCK-P: If T, block until available; if NIL, error immediately"
  (unless key
    (error "KEY is required for keyed-rate-limiter"))
  (let ((inner-limiter (bt:with-lock-held ((%keyed-lock limiter))
                         (%get-limiter limiter key))))
    (handler-case
        (acquire inner-limiter :timeout timeout :block-p block-p)
      (rate-limit-exceeded (e)
        (declare (ignore e))
        (error 'rate-limit-exceeded :limiter limiter :key key)))))

(defmethod try-acquire ((limiter keyed-rate-limiter) &key key)
  "Non-blocking acquire for KEY."
  (unless key
    (error "KEY is required for keyed-rate-limiter"))
  (let ((inner-limiter (bt:with-lock-held ((%keyed-lock limiter))
                         (%get-limiter limiter key))))
    (try-acquire inner-limiter)))

(defmethod release ((limiter keyed-rate-limiter) &key key (tokens 1))
  "Return tokens to the limiter for KEY."
  (unless key
    (error "KEY is required for keyed-rate-limiter"))
  (let ((inner-limiter (bt:with-lock-held ((%keyed-lock limiter))
                         (gethash key (%keyed-limiters limiter)))))
    (when inner-limiter
      (release inner-limiter :tokens tokens))))

(defmethod limiter-stats ((limiter keyed-rate-limiter) &key key)
  "Get stats for the keyed limiter.

If KEY is provided, return stats for that key.
Otherwise, return aggregate stats."
  (if key
      (let ((inner-limiter (bt:with-lock-held ((%keyed-lock limiter))
                             (gethash key (%keyed-limiters limiter)))))
        (if inner-limiter
            (limiter-stats inner-limiter)
            (list :tokens nil :key-exists nil)))
      ;; Aggregate stats
      (bt:with-lock-held ((%keyed-lock limiter))
        (let ((total-tokens 0.0d0)
              (key-count (hash-table-count (%keyed-limiters limiter))))
          (maphash (lambda (k v)
                     (declare (ignore k))
                     (incf total-tokens (limiter-tokens v)))
                   (%keyed-limiters limiter))
          (list :key-count key-count
                :total-tokens total-tokens
                :default-rate (keyed-limiter-rate limiter))))))

;;; ============================================================
;;; Cleanup
;;; ============================================================

(defun clear-idle-keys (keyed-limiter &key (idle-seconds 3600))
  "Remove keys that haven't been used in IDLE-SECONDS.

Returns the number of keys removed."
  (let ((now (get-internal-real-time))
        (threshold (* idle-seconds internal-time-units-per-second))
        (removed 0))
    (bt:with-lock-held ((%keyed-lock keyed-limiter))
      (maphash (lambda (key inner-limiter)
                 (let ((last-update (%limiter-last-update inner-limiter)))
                   (when (> (- now last-update) threshold)
                     (remhash key (%keyed-limiters keyed-limiter))
                     (incf removed))))
               (%keyed-limiters keyed-limiter)))
    removed))
