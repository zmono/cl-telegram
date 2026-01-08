;;;; production.lisp - Production-ready context with all features integrated

(in-package #:tg.api)

;;; ============================================================
;;; Production Context
;;; ============================================================

(defclass production-context (tg-context)
    ((rate-limiter
      :initarg :rate-limiter
      :initform nil
      :accessor context-rate-limiter
      :documentation "cl-rate-limit limiter for API calls")
     (retry-policy
      :initarg :retry-policy
      :initform nil
      :accessor context-retry-policy
      :documentation "cl-retry policy for failed requests")
     (metrics
      :initarg :metrics
      :initform nil
      :accessor context-metrics
      :documentation "cl-observability metrics backend")
     (logger
      :initarg :logger
      :initform nil
      :accessor context-logger
      :documentation "cl-observability logger backend")
     (shutdown-coordinator
      :initarg :shutdown
      :initform nil
      :accessor context-shutdown
      :documentation "cl-graceful shutdown coordinator")
     (shutting-down-p
      :initform nil
      :accessor context-shutting-down-p
      :documentation "Flag indicating shutdown in progress"))
  (:documentation "Production context with rate limiting, retries, metrics, logging, and shutdown."))

;;; ============================================================
;;; Production Context Constructor
;;; ============================================================

(defun make-production-context (&key token
                                     (api-url "https://api.telegram.org")
                                     ;; Standard backends
                                     http-backend json-backend thread-backend
                                     ;; Production features
                                     (rate-limit 30)
                                     (retry-attempts 3)
                                     (retry-base-delay 1.0)
                                     (metrics-backend nil)
                                     (logger-backend nil)
                                     (enable-shutdown t)
                                     (timeout 30))
  "Create a production-ready context with all features.

RATE-LIMIT: Requests per second (default 30, Telegram's limit)
RETRY-ATTEMPTS: Max retry attempts for failed requests (default 3)
RETRY-BASE-DELAY: Base delay in seconds for exponential backoff
METRICS-BACKEND: cl-observability metrics backend (nil = no metrics)
LOGGER-BACKEND: cl-observability logger backend (nil = stdout)
ENABLE-SHUTDOWN: Enable graceful shutdown coordination"
  (unless token
    (error "TOKEN is required"))

  (let ((ctx (make-instance 'production-context
               :token token
               :api-url api-url
               :http-backend (or http-backend (tg.backends:make-http-backend))
               :json-backend (or json-backend (tg.backends:make-json-backend))
               :thread-backend (or thread-backend (tg.backends:make-thread-backend))
               :timeout timeout)))

    ;; Rate limiter
    (when (and rate-limit (> rate-limit 0))
          (setf (context-rate-limiter ctx)
            (cl-rate-limit:make-limiter :rate rate-limit)))

    ;; Retry policy
    (when (and retry-attempts (> retry-attempts 0))
          (setf (context-retry-policy ctx)
            (cl-retry:make-policy :max-attempts retry-attempts
                                  :base-delay retry-base-delay
                                  :max-delay 60.0)))

    ;; Metrics (null backend if not provided)
    (setf (context-metrics ctx)
      (or metrics-backend (make-instance 'cl-observability:null-metrics)))

    ;; Logger (stdout if not provided)
    (setf (context-logger ctx)
      (or logger-backend (make-instance 'cl-observability:stdout-logger)))

    ;; Shutdown coordinator
    (when enable-shutdown
          (setf (context-shutdown ctx)
            (cl-graceful:make-coordinator)))

    ctx))

;;; ============================================================
;;; Enhanced API Request with Production Features
;;; ============================================================

(defun api-request-with-features (context method &key params)
  "Make an API request with rate limiting, retries, and observability.

Uses production context's rate limiter, retry policy, metrics, and logging."
  (let ((limiter (context-rate-limiter context))
        (policy (context-retry-policy context))
        (metrics (context-metrics context))
        (logger (context-logger context))
        (start-time (get-internal-real-time)))

    ;; Check shutdown
    (when (context-shutting-down-p context)
          (error "Context is shutting down, not accepting new requests"))

    ;; Log request start
    (when logger
          (cl-observability:log-debug logger "API request: ~a" method))

    ;; Increment request counter
    (when metrics
          (cl-observability:metrics-counter metrics "tg.requests.total"
                                            :tags `(:method ,method)))

    ;; Rate limit (blocks if needed)
    (when limiter
          (cl-rate-limit:acquire limiter)
          (when metrics
                (cl-observability:metrics-counter metrics "tg.ratelimit.acquired")))

    ;; Execute with retry
    (let ((result nil)
          (success nil))
      (unwind-protect
          (handler-case
              (if policy
                  (setf result
                    (cl-retry:with-retry
                     (:policy policy
                              :on-retry (lambda (attempt delay err)
                                          (when logger
                                                (cl-observability:log-warn logger
                                                                           "Retry ~d for ~a after ~,1fs: ~a"
                                                                           attempt method delay err))
                                          (when metrics
                                                (cl-observability:metrics-counter metrics
                                                                                  "tg.requests.retries"
                                                                                  :tags `(:method ,method)))))
                     (api-request context method :params params))
                    success t)
                  (setf result (api-request context method :params params)
                    success t))
            (error (e)
              (when metrics
                    (cl-observability:metrics-counter metrics "tg.requests.errors"
                                                      :tags `(:method ,method)))
              (when logger
                    (cl-observability:log-error logger "API error for ~a: ~a" method e))
              (error e)))
        ;; Always record timing
        (let ((duration-ms (/ (* 1000 (- (get-internal-real-time) start-time))
                              internal-time-units-per-second)))
          (when metrics
                (cl-observability:metrics-histogram metrics "tg.requests.duration_ms"
                                                    duration-ms
                                                    :tags `(:method ,method)))
          (when (and logger success)
                (cl-observability:log-debug logger "API ~a completed in ~,0fms"
                                            method duration-ms))))
      result)))

;;; ============================================================
;;; Production Polling
;;; ============================================================

(defun poll-updates-production (context handler &key (timeout 30))
  "Poll updates with production features: metrics, logging, error handling."
  (let ((metrics (context-metrics context))
        (logger (context-logger context)))
    (when logger
          (cl-observability:log-info logger "Starting update polling..."))

    (poll-updates context
                  (lambda (ctx update)
                    (when metrics
                          (cl-observability:metrics-counter metrics "tg.updates.received"))
                    (let ((start (get-internal-real-time)))
                      (handler-case
                          (progn
                           (funcall handler ctx update)
                           (when metrics
                                 (cl-observability:metrics-counter metrics "tg.updates.processed")))
                        (error (e)
                          (when metrics
                                (cl-observability:metrics-counter metrics "tg.updates.errors"))
                          (when logger
                                (cl-observability:log-error logger "Handler error: ~a" e))))
                      (when metrics
                            (let ((duration-ms (/ (* 1000 (- (get-internal-real-time) start))
                                                  internal-time-units-per-second)))
                              (cl-observability:metrics-histogram metrics
                                                                  "tg.updates.duration_ms"
                                                                  duration-ms)))))
                  :timeout timeout)))

;;; ============================================================
;;; Local Bot API Server Support (Phase 4.7)
;;; ============================================================

(defun make-local-context (token &key (url "http://localhost:8081"))
  "Create a context for usage with a local Bot API server."
  (make-production-context :token token :api-url url))

(defun log-out-bot (context)
  "Log out from the cloud Bot API server before switching to local.
Must be called before using the same token on a local server."
  (api-request context "logOut"))

(defun close-bot (context)
  "Close the bot instance on the Bot API server.
Required for local servers to release the token lock."
  (api-request context "close"))
