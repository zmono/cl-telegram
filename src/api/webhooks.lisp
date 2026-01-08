;;;; webhooks.lisp - Webhook mode support

(in-package #:tg.api)

;;; ============================================================
;;; Webhook Configuration
;;; ============================================================

(defun set-webhook (context url &key certificate ip-address max-connections
                            allowed-updates drop-pending-updates secret-token)
  "Set webhook URL for receiving updates."
  (let ((params `(("url" . ,url))))
    (when certificate (push (cons "certificate" certificate) params))
    (when ip-address (push (cons "ip_address" ip-address) params))
    (when max-connections (push (cons "max_connections" max-connections) params))
    (when allowed-updates (push (cons "allowed_updates" allowed-updates) params))
    (when drop-pending-updates (push (cons "drop_pending_updates" t) params))
    (when secret-token (push (cons "secret_token" secret-token) params))
    (api-request context "setWebhook" :params (nreverse params))))

(defun delete-webhook (context &key drop-pending-updates)
  "Remove webhook integration."
  (let ((params nil))
    (when drop-pending-updates (push (cons "drop_pending_updates" t) params))
    (api-request context "deleteWebhook" :params (when params (nreverse params)))))

(defun get-webhook-info (context)
  "Get current webhook status."
  (api-request context "getWebhookInfo"))

;;; ============================================================
;;; Webhook Handler
;;; ============================================================

(defclass webhook-handler ()
    ((context :initarg :context :reader handler-context)
     (update-handler :initarg :handler :reader handler-function)
     (secret-token :initarg :secret-token :initform nil :reader handler-secret-token)
     (path :initarg :path :initform "/webhook" :reader handler-path))
  (:documentation "Handles incoming webhook requests."))

(defun make-webhook-handler (context handler &key secret-token (path "/webhook"))
  "Create a webhook handler."
  (make-instance 'webhook-handler
    :context context :handler handler
    :secret-token secret-token :path path))

;;; ============================================================
;;; Process Webhook Request
;;; ============================================================

(defun process-webhook-request (handler request-body &key secret-token-header)
  "Process an incoming webhook request. Returns (VALUES status-code response-body)."
  (let ((expected-secret (handler-secret-token handler)))
    (when expected-secret
          (unless (and secret-token-header (string= secret-token-header expected-secret))
            (return-from process-webhook-request (values 401 "unauthorized"))))
    (handler-case
        (let* ((ctx (handler-context handler))
               (json (tg.protocols:json-decode (context-json ctx) request-body))
               (update (tg.types:from-json 'tg.types:update json ctx)))
          (handler-case
              (progn (funcall (handler-function handler) ctx update)
                     (values 200 "ok"))
            (error (e)
              (format *error-output* "~&Webhook handler error: ~a~%" e)
              (values 200 "ok"))))
      (error (e)
        (format *error-output* "~&Webhook parse error: ~a~%" e)
        (values 400 "bad request")))))

;;; ============================================================
;;; Clack Integration
;;; ============================================================

(defun make-webhook-app (handler)
  "Create a Clack-compatible application for webhook handling."
  (let ((path (handler-path handler)))
    (lambda (env)
      (let ((request-method (getf env :request-method))
            (path-info (getf env :path-info))
            (content-length (getf env :content-length))
            (raw-body (getf env :raw-body))
            (headers (getf env :headers)))
        (cond
         ((and (eq request-method :get) (string= path-info "/health"))
           '(200 (:content-type "text/plain") ("ok")))
         ((and (eq request-method :post) (string= path-info path))
           (let* ((body (if raw-body
                            (let ((buf (make-string content-length)))
                              (read-sequence buf raw-body) buf)
                            ""))
                  (secret-header (cdr (assoc "x-telegram-bot-api-secret-token"
                                             headers :test #'string-equal))))
             (multiple-value-bind (status response)
                 (process-webhook-request handler body :secret-token-header secret-header)
               (list status '(:content-type "text/plain") (list response)))))
         (t '(404 (:content-type "text/plain") ("not found"))))))))

(defun make-webhook-router-handler (context router &key secret-token (path "/webhook"))
  "Create a webhook handler that uses a command router."
  (make-webhook-handler context
                        (lambda (ctx update)
                          (let ((msg (tg.types:update-message update)))
                            (when msg (route-message router ctx msg))))
                        :secret-token secret-token :path path))
