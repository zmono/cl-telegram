;;;; signals.lisp - OS signal handling

(in-package #:cl-graceful)

;;; ============================================================
;;; Signal Handling
;;; ============================================================

(defun install-signal-handlers (coordinator &key (signals '(:sigterm :sigint)))
  "Install OS signal handlers that trigger shutdown.

SIGNALS: List of signals to handle (default: SIGTERM, SIGINT)

Supported signals:
  :sigterm - Termination request (common in Docker/Kubernetes)
  :sigint  - Interrupt (Ctrl+C)
  :sighup  - Hangup (terminal disconnect)

Note: Signal handling is implementation-specific. Currently supports SBCL."
  (declare (ignorable coordinator signals))
  
  #+sbcl
  (flet ((make-handler (signal-name)
           (lambda (signal info context)
             (declare (ignore signal info context))
             (format *trace-output* "~&Received ~a, initiating shutdown...~%" signal-name)
             (bt:make-thread 
              (lambda ()
                (initiate-shutdown coordinator 
                                   :reason (format nil "Signal: ~a" signal-name)))
              :name "shutdown-thread"))))
    (dolist (signal signals)
      (let ((unix-signal (case signal
                           (:sigterm sb-unix:sigterm)
                           (:sigint sb-unix:sigint)
                           (:sighup sb-unix:sighup)
                           (otherwise nil))))
        (when unix-signal
          (sb-sys:enable-interrupt unix-signal (make-handler signal))))))
  
  #-sbcl
  (warn "Signal handling not implemented for this Lisp implementation")
  
  t)

;;; ============================================================
;;; Convenience Macro
;;; ============================================================

(defmacro with-shutdown-handler ((coordinator &key (signals '(:sigterm :sigint)))
                                 &body body)
  "Execute BODY with signal handlers installed.

Signals are handled by triggering shutdown on the coordinator.

Example:
  (with-shutdown-handler (coord)
    (run-server))"
  `(progn
     (install-signal-handlers ,coordinator :signals ,signals)
     ,@body))

;;; ============================================================
;;; Simple Shutdown Hook (for components without full protocol)
;;; ============================================================

(defclass function-component ()
  ((name :initarg :name :reader component-name)
   (shutdown-fn :initarg :shutdown-fn :reader function-component-fn))
  (:documentation "Wraps a simple shutdown function as a component."))

(defmethod component-shutdown ((comp function-component) &key timeout)
  (declare (ignore timeout))
  (funcall (function-component-fn comp)))

(defun register-shutdown-hook (coordinator name function &key (priority 100))
  "Register a simple function to be called on shutdown.

NAME: Human-readable name for logging
FUNCTION: Zero-argument function to call
PRIORITY: Shutdown order (lower = earlier)

Example:
  (register-shutdown-hook coord \"Flush logs\" #'flush-logs :priority 200)"
  (register coordinator 
            (make-instance 'function-component
                           :name name
                           :shutdown-fn function)
            :priority priority
            :name name))
