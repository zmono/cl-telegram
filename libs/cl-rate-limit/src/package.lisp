;;;; package.lisp - Package definition for cl-rate-limit

(defpackage #:cl-rate-limit
  (:use #:cl)
  (:export
   ;; Rate limiter class and accessors
   #:rate-limiter
   #:limiter-rate
   #:limiter-burst
   #:limiter-tokens
   
   ;; Keyed rate limiter
   #:keyed-rate-limiter
   
   ;; Constructor
   #:make-limiter
   #:make-keyed-limiter
   
   ;; Main API
   #:acquire
   #:try-acquire
   #:release
   #:limiter-stats
   #:with-rate-limit
   
   ;; Conditions
   #:rate-limit-exceeded
   #:rate-limit-timeout))
