# Production Deployment

Production bots need proper observability, error handling, and graceful shutdown. TG's production context integrates all these features.

## Production Context

The `production-context` combines rate limiting, retries, metrics, and logging:

```lisp
(defvar *ctx*
  (tg.api:make-production-context
    :token (uiop:getenv "TELEGRAM_BOT_TOKEN")
    :rate-limit 30          ;; requests per second (Telegram's limit)
    :retry-attempts 3       ;; auto-retry on transient errors
    :retry-base-delay 1.0   ;; seconds before first retry
    :enable-shutdown t))    ;; graceful shutdown coordination
```

### Rate Limiting

The built-in rate limiter uses token bucket algorithm:

```lisp
;; Global limit: 30 requests/second
(tg.api:make-production-context :rate-limit 30)

;; Higher limit for local Bot API server (no limits)
(tg.api:make-production-context :rate-limit 1000)
```

When the limit is reached, requests block until a token is available.

### Automatic Retries

Transient errors are retried with exponential backoff:

```lisp
(tg.api:make-production-context
  :retry-attempts 5
  :retry-base-delay 0.5)

;; Retry schedule: 0.5s, 1s, 2s, 4s, 8s (with jitter)
```

Retried errors:
- `tg-network-error` - Connection failures
- `tg-timeout` - Request timeouts
- `tg-too-many-requests` - Rate limit hit
- `tg-server-error` - 5xx responses

Non-retried errors:
- `tg-bad-request` - Invalid parameters (your bug)
- `tg-unauthorized` - Bad token
- `tg-forbidden` - No permission

## Health Checks

Expose health endpoints for load balancers and orchestrators:

```lisp
(defun start-health-server (ctx &key (port 8080))
  (let ((handler (tg.api:make-health-handler ctx)))
    (clack:clackup
      (lambda (env)
        (let ((path (getf env :path-info)))
          (cond
            ((string= path "/health")
             (funcall handler env))
            ((string= path "/ready")
             (funcall (tg.api:make-probe-handler ctx :readiness) env))
            ((string= path "/live")
             (funcall (tg.api:make-probe-handler ctx :liveness) env))
            (t '(404 nil ("Not Found"))))))
      :server :hunchentoot
      :port port)))
```

### Health Check Response

```lisp
(tg.api:health-check *ctx*)
;; => (:status :healthy
;;     :checks ((:telegram . :ok)
;;              (:rate-limiter . :ok)
;;              (:shutdown . :idle))
;;     :timestamp 3948576234)
```

Possible statuses:
- `:healthy` - All systems operational
- `:degraded` - Partial functionality (e.g., rate-limited)
- `:unhealthy` - Cannot serve requests

### Kubernetes Probes

Liveness probe - "Is the process alive?":

```lisp
(tg.api:make-probe-handler ctx :liveness)
;; Returns 200 OK if process is running
```

Readiness probe - "Can the process handle requests?":

```lisp
(tg.api:make-probe-handler ctx :readiness)
;; Returns 200 OK if Telegram API is reachable and not rate-limited
```

## Graceful Shutdown

Stop accepting new requests and finish in-flight work:

```lisp
;; Install signal handlers (SBCL)
(tg.api:install-shutdown-handler *ctx*)

;; Or manually trigger shutdown
(tg.api:shutdown-context *ctx* :timeout 30)
```

Shutdown sequence:
1. Set shutdown flag (new requests rejected)
2. Wait for in-flight requests (up to timeout)
3. Stop polling/webhook handler
4. Log completion

### Checkpointing

Resume from last processed update after restart:

```lisp
(tg.api:run-production-bot *ctx*
  (lambda (ctx update)
    (handle-update ctx update))
  :checkpoint-file "/var/lib/bot/offset.txt")
```

The checkpoint file stores the last processed update ID.

## Metrics

### Custom Metrics Backend

Implement the metrics protocol for your monitoring system:

```lisp
;; Example: StatsD backend
(defclass statsd-metrics ()
  ((host :initarg :host :initform "localhost")
   (port :initarg :port :initform 8125)))

(defmethod cl-observability:metrics-counter
    ((backend statsd-metrics) name &key tags value)
  (send-statsd backend (format nil "~a:~a|c" name (or value 1))))

(defmethod cl-observability:metrics-histogram
    ((backend statsd-metrics) name value &key tags)
  (send-statsd backend (format nil "~a:~a|h" name value)))

;; Use it
(tg.api:make-production-context
  :metrics-backend (make-instance 'statsd-metrics))
```

### Tracked Metrics

| Metric | Type | Description |
|--------|------|-------------|
| `tg.requests.total` | counter | Total API requests |
| `tg.requests.errors` | counter | Failed requests |
| `tg.requests.retries` | counter | Retry attempts |
| `tg.requests.duration_ms` | histogram | Request latency |
| `tg.updates.received` | counter | Updates polled |
| `tg.updates.processed` | counter | Successfully handled |
| `tg.updates.errors` | counter | Handler errors |
| `tg.ratelimit.acquired` | counter | Rate limit tokens used |

## Logging

### Custom Logger

```lisp
(defclass json-logger ()
  ((output :initarg :output :initform *standard-output*)))

(defmethod cl-observability:log-message
    ((logger json-logger) level message &rest args)
  (let ((log-entry
          (list :timestamp (get-universal-time)
                :level level
                :message (apply #'format nil message args))))
    (write-line (jonathan:to-json log-entry)
                (slot-value logger 'output))))

;; Use it
(tg.api:make-production-context
  :logger-backend (make-instance 'json-logger))
```

### Log Levels

```lisp
(cl-observability:log-debug logger "Processing update ~a" update-id)
(cl-observability:log-info logger "Bot started")
(cl-observability:log-warn logger "Rate limit approaching")
(cl-observability:log-error logger "Request failed: ~a" error)
```

## Complete Production Example

```lisp
(defpackage :production-bot
  (:use :cl))

(in-package :production-bot)

(defvar *ctx* nil)
(defvar *router* (tg.api:command-router))
(defvar *health-server* nil)

(tg.api:defcommand (*router* "start") (ctx msg args)
  (tg.api:reply ctx msg "Production bot running."))

(tg.api:defcommand (*router* "status") (ctx msg args)
  (let ((health (tg.api:health-check ctx)))
    (tg.api:reply ctx msg
      (format nil "Status: ~a~%Checks: ~{~a~^, ~}"
              (getf health :status)
              (mapcar (lambda (c) (format nil "~a=~a" (car c) (cdr c)))
                      (getf health :checks))))))

(defun handle-update (ctx update)
  (handler-case
      (let ((msg (tg.types:update-message update)))
        (when msg
          (tg.api:route-message *router* ctx msg)))
    (error (e)
      (cl-observability:log-error (tg.api:context-logger ctx)
        "Handler error: ~a" e))))

(defun start ()
  ;; Create production context
  (setf *ctx*
    (tg.api:make-production-context
      :token (uiop:getenv "TELEGRAM_BOT_TOKEN")
      :rate-limit 30
      :retry-attempts 3
      :logger-backend (make-instance 'cl-observability:stdout-logger)))
  
  ;; Install signal handlers
  (tg.api:install-shutdown-handler *ctx*)
  
  ;; Start health check server
  (setf *health-server*
    (clack:clackup
      (tg.api:make-health-handler *ctx*)
      :server :hunchentoot
      :port 8080))
  
  ;; Log startup
  (cl-observability:log-info (tg.api:context-logger *ctx*)
    "Bot started: ~a" (tg.api:get-me *ctx*))
  
  ;; Run with checkpointing
  (tg.api:run-production-bot *ctx* #'handle-update
    :checkpoint-file "/var/lib/bot/offset.txt"))

(defun stop ()
  (when *health-server*
    (clack:stop *health-server*))
  (when *ctx*
    (tg.api:shutdown-context *ctx* :timeout 30)))
```

## Environment Variables

| Variable | Required | Default | Description |
|----------|----------|---------|-------------|
| `TELEGRAM_BOT_TOKEN` | Yes | - | Bot API token |
| `WEBHOOK_SECRET` | If using webhooks | - | Webhook verification |
| `HEALTH_PORT` | No | 8080 | Health check port |
| `LOG_LEVEL` | No | info | Minimum log level |
| `CHECKPOINT_PATH` | No | - | Update offset file |

## Next Steps

- [Docker](../deployment/docker.md) - Containerize your bot
- [Kubernetes](../deployment/kubernetes.md) - Deploy to K8s
- [Systemd](../deployment/systemd.md) - Run as a system service
