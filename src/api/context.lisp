;;;; context.lisp - TG context object

(in-package #:tg.api)

;;; ============================================================
;;; Context Class
;;; ============================================================

(defclass tg-context ()
  ((token
    :initarg :token
    :reader context-token
    :type string
    :documentation "Bot API token")
   (api-url
    :initarg :api-url
    :initform "https://api.telegram.org"
    :reader context-api-url
    :type string
    :documentation "Base API URL (for local Bot API server)")
   (http-backend
    :initarg :http-backend
    :reader context-http
    :documentation "HTTP backend instance")
   (json-backend
    :initarg :json-backend
    :reader context-json
    :documentation "JSON backend instance")
   (thread-backend
    :initarg :thread-backend
    :reader context-thread
    :documentation "Threading backend instance")
   (timeout
    :initarg :timeout
    :initform 30
    :reader context-timeout
    :documentation "Default request timeout in seconds"))
  (:documentation "Context object holding bot configuration and backends."))

(defmethod print-object ((ctx tg-context) stream)
  (print-unreadable-object (ctx stream :type t)
    (let ((token (context-token ctx)))
      (format stream "~a...~a"
              (subseq token 0 (min 8 (length token)))
              (subseq token (max 0 (- (length token) 4)))))))

;;; ============================================================
;;; Constructor
;;; ============================================================

(defun make-context (&key token
                          (api-url "https://api.telegram.org")
                          (http-backend nil)
                          (json-backend nil)
                          (thread-backend nil)
                          (timeout 30))
  "Create a TG context.

TOKEN: Bot API token (required)
API-URL: Base URL (default: https://api.telegram.org)
HTTP-BACKEND: HTTP backend (default: dexador)
JSON-BACKEND: JSON backend (default: jonathan)
THREAD-BACKEND: Threading backend (default: bordeaux-threads)
TIMEOUT: Default timeout in seconds (default: 30)"
  (unless token
    (error "TOKEN is required"))
  (make-instance 'tg-context
                 :token token
                 :api-url api-url
                 :http-backend (or http-backend 
                                   (tg.backends:make-http-backend))
                 :json-backend (or json-backend 
                                   (tg.backends:make-json-backend))
                 :thread-backend (or thread-backend 
                                     (tg.backends:make-thread-backend))
                 :timeout timeout))
