;;;; package.lisp - Package definition for cl-connection-pool

(defpackage #:cl-connection-pool
  (:use #:cl)
  (:nicknames #:pool)
  (:export
   ;; Pool class and accessors
   #:resource-pool
   #:pool-max-size
   #:pool-min-size
   #:pool-idle-timeout
   #:pool-max-lifetime
   
   ;; Constructor
   #:make-pool
   
   ;; Main API
   #:pool-acquire
   #:pool-release
   #:pool-invalidate
   #:pool-shutdown
   #:pool-stats
   #:with-pooled-resource
   
   ;; Conditions
   #:pool-exhausted
   #:pool-timeout
   #:pool-shutdown-error))
