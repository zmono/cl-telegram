;;;; policy.lisp - Retry policy definition and utilities

(in-package #:cl-retry)

;;; ============================================================
;;; Retry Policy Class
;;; ============================================================

(defclass retry-policy ()
  ((max-attempts
    :initarg :max-attempts
    :initform 3
    :reader policy-max-attempts
    :type (integer 1 *)
    :documentation "Maximum number of attempts (including initial try)")
   (base-delay
    :initarg :base-delay
    :initform 1.0
    :reader policy-base-delay
    :type (real 0 *)
    :documentation "Base delay in seconds before exponential increase")
   (max-delay
    :initarg :max-delay
    :initform 60.0
    :reader policy-max-delay
    :type (real 0 *)
    :documentation "Maximum delay cap in seconds")
   (exponential-base
    :initarg :exponential-base
    :initform 2.0
    :reader policy-exponential-base
    :type (real 1 *)
    :documentation "Base for exponential backoff (1.0 = constant delay)")
   (jitter
    :initarg :jitter
    :initform 0.1
    :reader policy-jitter
    :type (real 0 1)
    :documentation "Jitter factor (0.0-1.0) as fraction of delay")
   (retryable-p
    :initarg :retryable-p
    :initform (constantly t)
    :reader policy-retryable-p
    :type function
    :documentation "Predicate (condition) -> boolean to decide if error is retryable"))
  (:documentation "Configuration for retry behavior with exponential backoff."))

(defmethod print-object ((policy retry-policy) stream)
  (print-unreadable-object (policy stream :type t)
    (format stream "max=~d base=~,1fs exp=~,1f jitter=~,0f%"
            (policy-max-attempts policy)
            (policy-base-delay policy)
            (policy-exponential-base policy)
            (* 100 (policy-jitter policy)))))

;;; ============================================================
;;; Policy Constructors
;;; ============================================================

(defun make-policy (&key (max-attempts 3)
                         (base-delay 1.0)
                         (max-delay 60.0)
                         (exponential-base 2.0)
                         (jitter 0.1)
                         (retryable-p (constantly t)))
  "Create a new retry policy.

MAX-ATTEMPTS: Total attempts including the initial try (default 3)
BASE-DELAY: Initial delay in seconds (default 1.0)
MAX-DELAY: Maximum delay cap in seconds (default 60.0)
EXPONENTIAL-BASE: Multiplier for each retry (default 2.0, set to 1.0 for constant)
JITTER: Random variance as fraction of delay (default 0.1 = ±10%)
RETRYABLE-P: Predicate function (condition) -> bool (default: retry all)"
  (make-instance 'retry-policy
                 :max-attempts max-attempts
                 :base-delay (coerce base-delay 'double-float)
                 :max-delay (coerce max-delay 'double-float)
                 :exponential-base (coerce exponential-base 'double-float)
                 :jitter (coerce jitter 'double-float)
                 :retryable-p retryable-p))

(defun copy-policy (policy &key max-attempts base-delay max-delay 
                                exponential-base jitter retryable-p)
  "Create a copy of POLICY with optional overrides."
  (make-policy
   :max-attempts (or max-attempts (policy-max-attempts policy))
   :base-delay (or base-delay (policy-base-delay policy))
   :max-delay (or max-delay (policy-max-delay policy))
   :exponential-base (or exponential-base (policy-exponential-base policy))
   :jitter (or jitter (policy-jitter policy))
   :retryable-p (or retryable-p (policy-retryable-p policy))))

;;; ============================================================
;;; Pre-built Policies
;;; ============================================================

(defvar *default-policy*
  (make-policy)
  "Default retry policy: 3 attempts, 1s base delay, 2x exponential, 10% jitter.")

(defvar *aggressive-policy*
  (make-policy :max-attempts 10
               :base-delay 0.1
               :max-delay 10.0)
  "Aggressive retry: many quick retries for transient failures.")

(defvar *patient-policy*
  (make-policy :max-attempts 5
               :base-delay 5.0
               :max-delay 300.0)
  "Patient retry: fewer attempts with longer waits for slow recovery.")

(defvar *no-retry-policy*
  (make-policy :max-attempts 1)
  "No retry: single attempt only (useful for testing/debugging).")

;;; ============================================================
;;; Delay Calculation
;;; ============================================================

(defun calculate-delay (policy attempt)
  "Calculate delay for ATTEMPT (0-indexed) with exponential backoff and jitter.

Returns the delay in seconds as a double-float."
  (let* ((base (policy-base-delay policy))
         (exp-base (policy-exponential-base policy))
         (max-delay (policy-max-delay policy))
         (jitter-factor (policy-jitter policy))
         ;; Exponential backoff: base * exp-base^attempt
         (raw-delay (* base (expt exp-base attempt)))
         ;; Cap at max-delay
         (capped-delay (min raw-delay max-delay))
         ;; Add jitter: ±jitter% of delay
         (jitter-range (* capped-delay jitter-factor))
         (jitter-offset (if (zerop jitter-range)
                            0.0d0
                            (- (random (* 2.0d0 jitter-range)) jitter-range))))
    (max 0.0d0 (+ capped-delay jitter-offset))))
