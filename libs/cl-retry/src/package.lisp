;;;; package.lisp - Package definition for cl-retry

(defpackage #:cl-retry
  (:use #:cl)
  (:export
   ;; Policy class and accessors
   #:retry-policy
   #:policy-max-attempts
   #:policy-base-delay
   #:policy-max-delay
   #:policy-exponential-base
   #:policy-jitter
   #:policy-retryable-p
   
   ;; Policy constructors
   #:make-policy
   #:copy-policy
   
   ;; Pre-built policies
   #:*default-policy*
   #:*aggressive-policy*
   #:*patient-policy*
   #:*no-retry-policy*
   
   ;; Main API
   #:with-retry
   #:retry-call
   
   ;; Conditions
   #:retry-exhausted
   #:retry-exhausted-attempts
   #:retry-exhausted-last-error
   
   ;; Utilities
   #:calculate-delay))
