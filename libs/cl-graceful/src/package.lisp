;;;; package.lisp - Package definition for cl-graceful

(defpackage #:cl-graceful
  (:use #:cl)
  (:export
   ;; Coordinator class
   #:shutdown-coordinator
   #:make-coordinator
   
   ;; Component protocol
   #:component-shutdown
   #:component-name
   
   ;; Coordinator API
   #:register
   #:unregister
   #:initiate-shutdown
   #:shutdown-state
   #:wait-for-shutdown
   
   ;; Signal handling
   #:install-signal-handlers
   #:with-shutdown-handler
   
   ;; States
   #:+running+
   #:+shutting-down+
   #:+stopped+))
