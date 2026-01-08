# Docker Deployment

Containerize your Telegram bot for consistent deployments.

## Dockerfile

```dockerfile
FROM clfoundation/sbcl:latest

WORKDIR /app

# Install system dependencies
RUN apt-get update && apt-get install -y \
    libssl-dev \
    && rm -rf /var/lib/apt/lists/*

# Install Quicklisp
RUN curl -O https://beta.quicklisp.org/quicklisp.lisp && \
    sbcl --load quicklisp.lisp \
         --eval '(quicklisp-quickstart:install)' \
         --eval '(ql:add-to-init-file)' \
         --quit && \
    rm quicklisp.lisp

# Copy source
COPY . /app

# Register system with ASDF
RUN mkdir -p ~/.config/common-lisp/source-registry.conf.d && \
    echo '(:tree "/app/")' > ~/.config/common-lisp/source-registry.conf.d/tg.conf

# Load and compile
RUN sbcl --eval '(asdf:load-system :tg)' --quit

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s \
    CMD curl -f http://localhost:8080/health || exit 1

EXPOSE 8080 8443

CMD ["sbcl", "--load", "/app/run.lisp"]
```

## run.lisp

```lisp
(require :asdf)
(asdf:load-system :tg)

(defpackage :bot
  (:use :cl))

(in-package :bot)

(defvar *ctx*
  (tg.api:make-production-context
    :token (uiop:getenv "TELEGRAM_BOT_TOKEN")
    :rate-limit 30
    :retry-attempts 3))

(defvar *router* (tg.api:command-router))

(tg.api:defcommand (*router* "start") (ctx msg args)
  (tg.api:reply ctx msg "Bot running in Docker!"))

(defun handle-update (ctx update)
  (handler-case
      (when-let ((msg (tg.types:update-message update)))
        (tg.api:route-message *router* ctx msg))
    (error (e)
      (format *error-output* "Error: ~a~%" e))))

;; Start health check server
(clack:clackup
  (tg.api:make-health-handler *ctx*)
  :server :hunchentoot
  :port 8080)

;; Install shutdown handler
(tg.api:install-shutdown-handler *ctx*)

;; Run bot
(format t "Starting bot...~%")
(tg.api:run-production-bot *ctx* #'handle-update
  :checkpoint-file "/data/offset.txt")
```

## docker-compose.yml

```yaml
version: '3.8'

services:
  bot:
    build: .
    restart: unless-stopped
    environment:
      - TELEGRAM_BOT_TOKEN=${TELEGRAM_BOT_TOKEN}
    volumes:
      - bot-data:/data
    ports:
      - "8080:8080"   # Health check
      - "8443:8443"   # Webhook (if using)
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8080/health"]
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 10s

volumes:
  bot-data:
```

## Building and Running

```bash
# Build
docker build -t my-telegram-bot .

# Run
docker run -d \
  --name telegram-bot \
  -e TELEGRAM_BOT_TOKEN="your-token" \
  -v bot-data:/data \
  -p 8080:8080 \
  my-telegram-bot

# View logs
docker logs -f telegram-bot

# Stop gracefully
docker stop telegram-bot
```

## With docker-compose

```bash
# Create .env file
echo "TELEGRAM_BOT_TOKEN=your-token" > .env

# Start
docker-compose up -d

# View logs
docker-compose logs -f

# Stop
docker-compose down
```

## Multi-Stage Build

Reduce image size:

```dockerfile
# Build stage
FROM clfoundation/sbcl:latest AS builder

WORKDIR /build
COPY . .

RUN apt-get update && apt-get install -y libssl-dev && \
    curl -O https://beta.quicklisp.org/quicklisp.lisp && \
    sbcl --load quicklisp.lisp \
         --eval '(quicklisp-quickstart:install)' \
         --quit

RUN sbcl --eval '(ql:quickload :tg)' \
         --eval '(sb-ext:save-lisp-and-die "/build/bot" :executable t :toplevel (function bot:main))'

# Runtime stage
FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y \
    libssl3 \
    curl \
    && rm -rf /var/lib/apt/lists/*

COPY --from=builder /build/bot /app/bot

WORKDIR /app
EXPOSE 8080

CMD ["/app/bot"]
```

## Environment Variables

| Variable | Required | Description |
|----------|----------|-------------|
| `TELEGRAM_BOT_TOKEN` | Yes | Bot API token |
| `WEBHOOK_URL` | If webhooks | Full webhook URL |
| `WEBHOOK_SECRET` | If webhooks | Secret token |
| `HEALTH_PORT` | No | Health check port (default: 8080) |
| `LOG_LEVEL` | No | Minimum log level |

## Volumes

| Path | Purpose |
|------|---------|
| `/data` | Persistent data (checkpoints, logs) |
| `/app/config` | Configuration files |

## Logging

Configure structured logging for Docker:

```lisp
(defclass json-docker-logger ()
  ())

(defmethod cl-observability:log-message
    ((logger json-docker-logger) level message &rest args)
  (write-line
    (jonathan:to-json
      (list :timestamp (get-universal-time)
            :level (string level)
            :message (apply #'format nil message args)))
    *standard-output*)
  (force-output))

(tg.api:make-production-context
  :logger-backend (make-instance 'json-docker-logger))
```

View with `docker logs`:

```bash
docker logs -f telegram-bot | jq .
```

## Resource Limits

```yaml
services:
  bot:
    # ...
    deploy:
      resources:
        limits:
          cpus: '0.5'
          memory: 256M
        reservations:
          cpus: '0.1'
          memory: 128M
```

## Network Security

For webhook mode, restrict access to Telegram IPs:

```yaml
services:
  bot:
    # ...
    networks:
      - bot-network
    labels:
      - "traefik.http.middlewares.telegram-ips.ipwhitelist.sourcerange=91.108.0.0/16,149.154.0.0/16"

networks:
  bot-network:
    driver: bridge
```

## Debugging

```bash
# Shell into container
docker exec -it telegram-bot bash

# Run SBCL REPL
docker exec -it telegram-bot sbcl

# Check health
curl http://localhost:8080/health
```
