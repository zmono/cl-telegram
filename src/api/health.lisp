;;;; health.lisp - Health check endpoints

(in-package #:tg.api)

;;; ============================================================
;;; Health Check
;;; ============================================================

(defun health-check (context)
  "Perform health check on the context.

Returns a plist with:
  :status - :healthy, :degraded, or :unhealthy
  :checks - Alist of component -> status
  :timestamp - Universal time of check

Example:
  (health-check ctx)
  ;; => (:status :healthy :checks ((:telegram . :ok) (:rate-limit . :ok)) :timestamp ...)"
  (let ((checks nil))
    ;; Check Telegram API connectivity
    (handler-case
        (progn
         (get-me context)
         (push (cons :telegram :ok) checks))
      (tg-too-many-requests (e)
                            (declare (ignore e))
                            (push (cons :telegram :throttled) checks))
      (tg-error (e)
                (push (cons :telegram (format nil "error: ~a" e)) checks))
      (error (e)
        (push (cons :telegram (format nil "error: ~a" e)) checks)))

    ;; Check rate limiter state (if production context)
    (when (typep context 'production-context)
          (let ((limiter (context-rate-limiter context)))
            (if limiter
                (push (cons :rate-limit :ok) checks)
                (push (cons :rate-limit :disabled) checks)))

          ;; Check shutdown state
          (if (context-shutting-down-p context)
              (push (cons :shutdown :in-progress) checks)
              (push (cons :shutdown :ok) checks)))

    ;; Determine overall status
    (let* ((check-values (mapcar #'cdr checks))
           (status (cond
                    ((every (lambda (v) (member v '(:ok :disabled))) check-values)
                      :healthy)
                    ((some (lambda (v) (member v '(:throttled :in-progress))) check-values)
                      :degraded)
                    (t :unhealthy))))
      (list :status status
            :checks (nreverse checks)
            :timestamp (get-universal-time)))))

;;; ============================================================
;;; Health Check HTTP Handler
;;; ============================================================

(defun make-health-handler (context &key (path "/health"))
  "Create a Clack-compatible health check handler.

Returns a function suitable for use with Clack:clackup.

Example:
  (clack:clackup 
    (lambda (env)
      (funcall (make-health-handler ctx) env))
    :port 8080)"
  (lambda (env)
    (let ((request-path (getf env :path-info))
          (request-method (getf env :request-method)))
      (if (and (eq request-method :get)
               (string= request-path path))
          (let ((health (health-check context)))
            (list (case (getf health :status)
                    (:healthy 200)
                    (:degraded 200)
                    (:unhealthy 503))
                  '(:content-type "application/json")
                  (list (format nil "{\"status\":\"~(~a~)\",\"timestamp\":~d}"
                          (getf health :status)
                          (getf health :timestamp)))))
          '(404 (:content-type "text/plain") ("not found"))))))

;;; ============================================================
;;; Readiness and Liveness Probes
;;; ============================================================

(defun liveness-check (context)
  "Simple liveness check - just returns :alive if context exists.
   Used for Kubernetes liveness probes."
  (declare (ignore context))
  (list :status :alive :timestamp (get-universal-time)))

(defun readiness-check (context)
  "Readiness check - returns :ready if context can accept traffic.
   Used for Kubernetes readiness probes."
  (if (and (typep context 'production-context)
           (context-shutting-down-p context))
      (list :status :not-ready :reason :shutting-down :timestamp (get-universal-time))
      (list :status :ready :timestamp (get-universal-time))))

(defun make-probe-handler (context &key (liveness-path "/healthz")
                                   (readiness-path "/ready")
                                   (health-path "/health"))
  "Create a Clack handler with liveness, readiness, and full health endpoints."
  (lambda (env)
    (let ((path (getf env :path-info))
          (method (getf env :request-method)))
      (cond
       ((and (eq method :get) (string= path liveness-path))
         (let ((check (liveness-check context)))
           `(200 (:content-type "application/json")
                 (,(format nil "{\"status\":\"~(~a~)\"}" (getf check :status))))))

       ((and (eq method :get) (string= path readiness-path))
         (let ((check (readiness-check context)))
           (list (if (eq (getf check :status) :ready) 200 503)
                 '(:content-type "application/json")
                 (list (format nil "{\"status\":\"~(~a~)\"}" (getf check :status))))))

       ((and (eq method :get) (string= path health-path))
         (let ((health (health-check context)))
           (list (case (getf health :status)
                   (:healthy 200)
                   (:degraded 200)
                   (:unhealthy 503))
                 '(:content-type "application/json")
                 (list (format nil "{\"status\":\"~(~a~)\",\"timestamp\":~d}"
                         (getf health :status)
                         (getf health :timestamp))))))

       (t '(404 (:content-type "text/plain") ("not found")))))))
