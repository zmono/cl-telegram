# Webhooks

Webhooks push updates to your server instead of polling. More efficient for production deployments.

## Polling vs Webhooks

| Aspect | Polling | Webhooks |
|--------|---------|----------|
| Setup | Simpler | Requires HTTPS endpoint |
| Latency | ~1 second | Instant |
| Efficiency | Constant requests | On-demand |
| Firewall | Outbound only | Inbound port required |

Use webhooks when:
- Deploying to production
- You have a public HTTPS endpoint
- Low latency matters

Use polling when:
- Developing locally
- Behind NAT/firewall
- Quick prototyping

## Setting Up Webhooks

### 1. Configure Your Domain

You need a public HTTPS endpoint. Telegram accepts:
- Verified SSL certificates (Let's Encrypt works)
- Self-signed certificates (must upload to Telegram)
- Ports: 443, 80, 88, or 8443

### 2. Set the Webhook

```lisp
(tg.api:set-webhook *ctx*
  "https://your-domain.com/telegram/webhook"
  :secret-token "your-random-secret-string")
```

Options:
- `:max-connections 40` - Simultaneous connections (1-100)
- `:allowed-updates '("message" "callback_query")` - Filter update types
- `:drop-pending-updates t` - Ignore old updates
- `:secret-token "..."` - Verify requests come from Telegram

### 3. Verify Setup

```lisp
(tg.api:get-webhook-info *ctx*)
;; => (:url "https://..." :has-custom-certificate nil 
;;     :pending-update-count 0 :last-error-date nil ...)
```

### 4. Delete Webhook

To switch back to polling:

```lisp
(tg.api:delete-webhook *ctx* :drop-pending-updates t)
```

## Webhook Handler

TG provides a Clack-compatible handler:

```lisp
(defvar *ctx* (tg.api:make-context :token (uiop:getenv "TELEGRAM_BOT_TOKEN")))
(defvar *router* (tg.api:command-router))

;; Define commands
(tg.api:defcommand (*router* "start") (ctx msg args)
  (tg.api:reply ctx msg "Hello from webhook!"))

;; Create the Clack handler
(defvar *webhook-handler*
  (tg.api:webhook-handler *ctx*
    (lambda (ctx update)
      (let ((msg (tg.types:update-message update)))
        (when msg
          (tg.api:route-message *router* ctx msg))))
    :secret-token "your-random-secret-string"))
```

The handler:
- Validates the `X-Telegram-Bot-Api-Secret-Token` header
- Parses JSON body into an UPDATE object
- Calls your handler function
- Returns 200 OK (required by Telegram)

## Running with Hunchentoot

```lisp
(ql:quickload '(:tg :hunchentoot :clack))

(defvar *server* nil)

(defun start-webhook-server (&key (port 8443))
  (setf *server*
    (clack:clackup
      (lambda (env)
        (if (string= (getf env :path-info) "/telegram/webhook")
            (funcall *webhook-handler* env)
            '(404 nil ("Not Found"))))
      :server :hunchentoot
      :port port)))

(defun stop-webhook-server ()
  (when *server*
    (clack:stop *server*)
    (setf *server* nil)))

;; Start
(start-webhook-server :port 8443)
```

## Complete Webhook Example

```lisp
(defpackage :webhook-bot
  (:use :cl))

(in-package :webhook-bot)

(defvar *ctx* nil)
(defvar *router* (tg.api:command-router))
(defvar *server* nil)

(tg.api:defcommand (*router* "start") (ctx msg args)
  (tg.api:reply ctx msg 
    "Webhook bot running!

/ping - Check if I'm alive
/time - Current server time"))

(tg.api:defcommand (*router* "ping") (ctx msg args)
  (tg.api:reply ctx msg "pong"))

(tg.api:defcommand (*router* "time") (ctx msg args)
  (multiple-value-bind (sec min hour day month year)
      (decode-universal-time (get-universal-time))
    (tg.api:reply ctx msg
      (format nil "~4,'0d-~2,'0d-~2,'0d ~2,'0d:~2,'0d:~2,'0d UTC"
              year month day hour min sec))))

(defun update-handler (ctx update)
  (handler-case
      (let ((msg (tg.types:update-message update)))
        (when msg
          (tg.api:route-message *router* ctx msg)))
    (error (e)
      (format *error-output* "Handler error: ~a~%" e))))

(defun start (&key (port 8443) (domain "your-domain.com"))
  (setf *ctx* (tg.api:make-context 
                :token (uiop:getenv "TELEGRAM_BOT_TOKEN")))
  
  ;; Set webhook URL
  (tg.api:set-webhook *ctx*
    (format nil "https://~a:~a/webhook" domain port)
    :secret-token (uiop:getenv "WEBHOOK_SECRET"))
  
  ;; Start HTTP server
  (let ((handler (tg.api:webhook-handler *ctx* #'update-handler
                   :secret-token (uiop:getenv "WEBHOOK_SECRET"))))
    (setf *server*
      (clack:clackup
        (lambda (env)
          (cond
            ((string= (getf env :path-info) "/webhook")
             (funcall handler env))
            ((string= (getf env :path-info) "/health")
             '(200 (("Content-Type" . "text/plain")) ("OK")))
            (t
             '(404 nil ("Not Found")))))
        :server :hunchentoot
        :port port
        :ssl t
        :ssl-certificate-file "/etc/letsencrypt/live/your-domain.com/fullchain.pem"
        :ssl-privatekey-file "/etc/letsencrypt/live/your-domain.com/privkey.pem")))
  
  (format t "Webhook server started on port ~a~%" port))

(defun stop ()
  (when *server*
    (clack:stop *server*)
    (setf *server* nil))
  (when *ctx*
    (tg.api:delete-webhook *ctx*)))
```

## SSL with Let's Encrypt

For production, use Let's Encrypt:

```bash
# Install certbot
sudo apt install certbot

# Get certificate
sudo certbot certonly --standalone -d your-domain.com

# Certificate files
# /etc/letsencrypt/live/your-domain.com/fullchain.pem
# /etc/letsencrypt/live/your-domain.com/privkey.pem
```

Renew certificates:

```bash
sudo certbot renew --quiet
```

## Self-Signed Certificates

For testing, generate a self-signed certificate:

```bash
openssl req -newkey rsa:2048 -sha256 -nodes \
  -keyout private.key -x509 -days 365 \
  -out public.pem \
  -subj "/CN=your-domain.com"
```

Upload to Telegram:

```lisp
(tg.api:set-webhook *ctx*
  "https://your-domain.com:8443/webhook"
  :certificate #p"/path/to/public.pem")
```

## Behind a Reverse Proxy

If using nginx or another reverse proxy:

```nginx
server {
    listen 443 ssl;
    server_name your-domain.com;
    
    ssl_certificate /etc/letsencrypt/live/your-domain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/your-domain.com/privkey.pem;
    
    location /webhook {
        proxy_pass http://127.0.0.1:8080;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Telegram-Bot-Api-Secret-Token $http_x_telegram_bot_api_secret_token;
    }
}
```

Then run your Lisp server on port 8080 without SSL.

## Debugging Webhooks

Check webhook status:

```lisp
(let ((info (tg.api:get-webhook-info *ctx*)))
  (format t "URL: ~a~%" (getf info :url))
  (format t "Pending: ~a~%" (getf info :pending-update-count))
  (format t "Last error: ~a at ~a~%" 
          (getf info :last-error-message)
          (getf info :last-error-date)))
```

If updates aren't arriving:
1. Verify the URL is accessible from the internet
2. Check SSL certificate validity
3. Ensure your handler returns 200 OK
4. Check `last-error-message` in webhook info

## Next Steps

- [Production](production.md) - Add health checks and graceful shutdown
- [Docker](../deployment/docker.md) - Containerize your webhook bot
