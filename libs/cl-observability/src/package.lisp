;;;; package.lisp - Package definition for cl-observability

(defpackage #:cl-observability
  (:use #:cl)
  (:nicknames #:obs)
  (:export
   ;; Metrics protocol
   #:metrics-counter
   #:metrics-gauge
   #:metrics-histogram
   #:metrics-timing
   #:with-timing
   
   ;; Logging protocol
   #:log-message
   #:log-debug
   #:log-info
   #:log-warn
   #:log-error
   
   ;; Implementations
   #:null-metrics
   #:null-logger
   #:simple-metrics
   #:stdout-logger
   
   ;; Metrics accessors
   #:metrics-get-counter
   #:metrics-get-gauge
   #:metrics-get-all
   #:metrics-reset
   
   ;; Logger accessors  
   #:logger-min-level))
