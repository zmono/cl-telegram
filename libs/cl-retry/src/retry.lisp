;;;; retry.lisp - Core retry logic and API

(in-package #:cl-retry)

;;; ============================================================
;;; Conditions
;;; ============================================================

(define-condition retry-exhausted (error)
  ((attempts
    :initarg :attempts
    :reader retry-exhausted-attempts
    :documentation "Number of attempts made")
   (last-error
    :initarg :last-error
    :reader retry-exhausted-last-error
    :documentation "The last error that caused the retry to fail"))
  (:report (lambda (c stream)
             (format stream "Retry exhausted after ~d attempts. Last error: ~a"
                     (retry-exhausted-attempts c)
                     (retry-exhausted-last-error c))))
  (:documentation "Signaled when all retry attempts have been exhausted."))

;;; ============================================================
;;; Core Retry Function
;;; ============================================================

(defun retry-call (thunk &key (policy *default-policy*)
                              on-retry
                              on-success
                              on-failure)
  "Execute THUNK with automatic retries according to POLICY.

THUNK: A function of zero arguments to execute.
POLICY: A RETRY-POLICY object (default: *DEFAULT-POLICY*).
ON-RETRY: Called before each retry with (attempt delay condition).
          ATTEMPT is 1-indexed (1 = first retry after initial failure).
          DELAY is the calculated wait time in seconds.
          CONDITION is the error that triggered the retry.
ON-SUCCESS: Called after successful execution with (result attempts).
ON-FAILURE: Called when retries are exhausted with (condition attempts).

Returns the result of THUNK if successful.
Signals RETRY-EXHAUSTED if all attempts fail with a non-retryable error
or if max-attempts is reached.

Example:
  (retry-call (lambda () (http-request url))
              :policy *aggressive-policy*
              :on-retry (lambda (attempt delay err)
                          (log:warn \"Retry ~d after ~,1fs: ~a\" attempt delay err)))"
  (let ((max-attempts (policy-max-attempts policy))
        (retryable-p (policy-retryable-p policy)))
    (loop for attempt from 0 below max-attempts
          do (handler-case
                 (let ((result (funcall thunk)))
                   ;; Success!
                   (when on-success
                     (funcall on-success result (1+ attempt)))
                   (return result))
               (error (e)
                 ;; Check if we should retry
                 (let ((should-retry (and (< (1+ attempt) max-attempts)
                                          (funcall retryable-p e))))
                   (unless should-retry
                     ;; Not retryable or out of attempts
                     (when on-failure
                       (funcall on-failure e (1+ attempt)))
                     (error 'retry-exhausted
                            :attempts (1+ attempt)
                            :last-error e))
                   ;; Calculate delay and wait
                   (let ((delay (calculate-delay policy attempt)))
                     (when on-retry
                       (funcall on-retry (1+ attempt) delay e))
                     (sleep delay))))))))

;;; ============================================================
;;; Macro Interface
;;; ============================================================

(defmacro with-retry ((&key (policy '*default-policy*)
                            on-retry
                            on-success
                            on-failure)
                      &body body)
  "Execute BODY with automatic retries according to POLICY.

This is a convenience macro around RETRY-CALL.

Arguments:
  :POLICY - A retry policy (default: *DEFAULT-POLICY*)
  :ON-RETRY - Callback (attempt delay condition) before each retry
  :ON-SUCCESS - Callback (result attempts) after success
  :ON-FAILURE - Callback (condition attempts) when exhausted

Example:
  (with-retry (:policy *aggressive-policy*
               :on-retry (lambda (n d e) (format t \"Retry ~d~%\" n)))
    (unstable-operation))

  ;; Simple usage with defaults
  (with-retry ()
    (http-request url))"
  `(retry-call (lambda () ,@body)
               :policy ,policy
               :on-retry ,on-retry
               :on-success ,on-success
               :on-failure ,on-failure))
