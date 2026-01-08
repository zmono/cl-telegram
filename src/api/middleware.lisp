;;;; middleware.lisp - Middleware and production features

(in-package #:tg.api)

;;; ============================================================
;;; Middleware Protocol
;;; ============================================================

(defgeneric apply-middleware (middleware context message next)
  (:documentation "Apply middleware to message processing.
NEXT is a function to call the next middleware or final handler."))

;;; ============================================================
;;; Logging Middleware
;;; ============================================================

(defclass logging-middleware ()
    ((stream :initarg :stream :initform *standard-output* :reader middleware-stream))
  (:documentation "Logs all incoming messages."))

(defmethod apply-middleware ((mw logging-middleware) context message next)
  (let ((from (tg.types:message-from message))
        (text (tg.types:message-text message)))
    (format (middleware-stream mw) "~&[~a] Message from ~a: ~a~%"
      (get-universal-time)
      (when from (tg.types:user-first-name from))
      (or text "[non-text]"))
    (funcall next)))

;;; ============================================================
;;; Error Handling Middleware
;;; ============================================================

(defclass error-handling-middleware ()
    ((on-error :initarg :on-error :initform nil :reader middleware-on-error))
  (:documentation "Catches and handles errors during message processing."))

(defmethod apply-middleware ((mw error-handling-middleware) context message next)
  (handler-case
      (funcall next)
    (error (e)
      (format *error-output* "~&Error processing message: ~a~%" e)
      (when (middleware-on-error mw)
            (funcall (middleware-on-error mw) context message e)))))

;;; ============================================================
;;; Rate Limit Handling Middleware
;;; ============================================================

(defclass rate-limit-middleware ()
    ()
  (:documentation "Automatically handles 429 Too Many Requests."))

(defmethod apply-middleware ((mw rate-limit-middleware) context message next)
  (handler-bind ((tg-too-many-requests
                  (lambda (e)
                    (let ((retry-after (tg-too-many-requests-retry-after e)))
                      (format *error-output* "~&Rate limited, sleeping ~ds~%" retry-after)
                      (sleep retry-after)
                      (continue)))))
    (funcall next)))

;;; ============================================================
;;; Middleware Chain
;;; ============================================================

(defun make-middleware-chain (middlewares final-handler)
  "Create a middleware chain that ends with FINAL-HANDLER."
  (lambda (context message)
    (labels ((run-chain (remaining)
                        (if remaining
                            (apply-middleware (car remaining) context message
                                              (lambda () (run-chain (cdr remaining))))
                            (funcall final-handler context message))))
      (run-chain middlewares))))

;;; ============================================================
;;; Convenience: Run with Middleware
;;; ============================================================

(defun run-with-middleware (context middlewares handler &key (timeout 30))
  "Run poll-updates with middleware chain."
  (let ((chain (make-middleware-chain middlewares handler)))
    (poll-updates context
                  (lambda (ctx update)
                    (let ((msg (tg.types:update-message update)))
                      (when msg (funcall chain ctx msg))))
                  :timeout timeout)))
