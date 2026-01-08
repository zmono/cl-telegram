# Middleware

Middleware wraps your message handlers to add cross-cutting concerns: logging, rate limiting, error handling, and metrics.

## Middleware Chain

Middleware functions wrap the next handler in the chain:

```lisp
(defun my-middleware (next-handler)
  "Returns a new handler that wraps NEXT-HANDLER."
  (lambda (ctx msg)
    ;; Before
    (format t "Received message from ~a~%" 
            (tg.types:user-id (tg.types:message-from msg)))
    ;; Call next
    (funcall next-handler ctx msg)
    ;; After
    (format t "Handler complete~%")))
```

Build a chain with `make-middleware-chain`:

```lisp
(defvar *handler* 
  (tg.api:make-middleware-chain
    (list #'logging-middleware
          #'rate-limit-middleware
          #'error-handler-middleware)
    #'my-final-handler))
```

Middleware executes in order: `logging → rate-limit → error-handler → final-handler`.

## Logging Middleware

Log all incoming messages with user and chat info:

```lisp
(defun logging-middleware (next)
  (lambda (ctx msg)
    (let* ((user (tg.types:message-from msg))
           (chat (tg.types:message-chat msg))
           (text (tg.types:message-text msg)))
      (format t "[~a] User ~a (@~a) in ~a: ~a~%"
              (format-timestamp (get-universal-time))
              (tg.types:user-id user)
              (or (tg.types:user-username user) "no-username")
              (tg.types:chat-id chat)
              (if (> (length text) 50)
                  (concatenate 'string (subseq text 0 50) "...")
                  text))
      (funcall next ctx msg))))

(defun format-timestamp (universal-time)
  (multiple-value-bind (sec min hour day month year)
      (decode-universal-time universal-time)
    (format nil "~4,'0d-~2,'0d-~2,'0d ~2,'0d:~2,'0d:~2,'0d"
            year month day hour min sec)))
```

Output:
```
[2026-01-09 12:34:56] User 123456 (@johndoe) in -100123: /start
[2026-01-09 12:34:58] User 123456 (@johndoe) in -100123: /weather London
```

## Rate Limiting Middleware

Prevent abuse by limiting messages per user:

```lisp
(defvar *user-limits* (make-hash-table))
(defvar *rate-limit* 20)       ;; messages
(defvar *rate-window* 60)      ;; per 60 seconds

(defun rate-limit-middleware (next)
  (lambda (ctx msg)
    (let* ((user-id (tg.types:user-id (tg.types:message-from msg)))
           (now (get-universal-time))
           (record (gethash user-id *user-limits*)))
      ;; Clean old entries
      (when (and record (> (- now (car record)) *rate-window*))
        (setf record nil))
      ;; Check limit
      (let ((count (if record (cdr record) 0)))
        (if (>= count *rate-limit*)
            (tg.api:reply ctx msg 
              "You're sending messages too fast. Please wait a moment.")
            (progn
              (setf (gethash user-id *user-limits*)
                    (cons (or (car record) now) (1+ count)))
              (funcall next ctx msg)))))))
```

For production rate limiting with proper token buckets, use the production context (see [Production](production.md)).

## Error Handler Middleware

Catch errors and respond gracefully:

```lisp
(defun error-handler-middleware (next)
  (lambda (ctx msg)
    (handler-case
        (funcall next ctx msg)
      (tg.conditions:tg-bad-request (e)
        ;; Invalid request - log and notify user
        (format *error-output* "Bad request: ~a~%" e)
        (tg.api:reply ctx msg 
          "Sorry, I couldn't process that request."))
      (tg.conditions:tg-too-many-requests (e)
        ;; Rate limited by Telegram - back off
        (let ((retry-after (tg.conditions:tg-too-many-requests-retry-after e)))
          (format *error-output* "Rate limited, retry after ~a seconds~%" retry-after)
          (sleep retry-after)))
      (tg.conditions:tg-network-error (e)
        ;; Network issue - log but don't notify user
        (format *error-output* "Network error: ~a~%" e))
      (error (e)
        ;; Unexpected error - log full stacktrace
        (format *error-output* "Unexpected error: ~a~%~a~%" 
                e (trivial-backtrace:print-backtrace-to-string))
        (ignore-errors
          (tg.api:reply ctx msg 
            "An unexpected error occurred. Please try again."))))))
```

## Metrics Middleware

Track handler performance:

```lisp
(defvar *metrics* (make-hash-table :test 'equal))

(defun metrics-middleware (next)
  (lambda (ctx msg)
    (let ((start (get-internal-real-time))
          (command (extract-command (tg.types:message-text msg))))
      (funcall next ctx msg)
      (let ((duration-ms (/ (* 1000 (- (get-internal-real-time) start))
                            internal-time-units-per-second)))
        ;; Increment counters
        (incf (gethash "total_messages" *metrics* 0))
        (when command
          (incf (gethash (format nil "command:~a" command) *metrics* 0)))
        ;; Record timing
        (push duration-ms 
              (gethash "handler_duration_ms" *metrics* nil))))))

(defun extract-command (text)
  (when (and text (char= (char text 0) #\/))
    (let ((space-pos (position #\Space text)))
      (subseq text 1 (or space-pos (length text))))))

(defun get-metrics-summary ()
  (list :total (gethash "total_messages" *metrics* 0)
        :commands (loop for k being the hash-keys of *metrics*
                        when (search "command:" k)
                        collect (cons k (gethash k *metrics*)))))
```

## Authentication Middleware

Restrict commands to authorized users:

```lisp
(defvar *admin-users* '(123456789 987654321)) ;; Telegram user IDs

(defun admin-only-middleware (next)
  (lambda (ctx msg)
    (let ((user-id (tg.types:user-id (tg.types:message-from msg)))
          (text (tg.types:message-text msg)))
      (if (and text
               (or (search "/admin" text)
                   (search "/broadcast" text)
                   (search "/stats" text))
               (not (member user-id *admin-users*)))
          (tg.api:reply ctx msg "This command requires admin access.")
          (funcall next ctx msg)))))
```

## Composing Middleware

Build a complete middleware stack:

```lisp
(defvar *router* (tg.api:command-router))

;; Define your commands...
(tg.api:defcommand (*router* "start") (ctx msg args)
  (tg.api:reply ctx msg "Welcome!"))

;; Build the handler chain
(defvar *handler*
  (tg.api:make-middleware-chain
    (list #'logging-middleware
          #'admin-only-middleware
          #'rate-limit-middleware
          #'error-handler-middleware
          #'metrics-middleware)
    (lambda (ctx msg)
      (tg.api:route-message *router* ctx msg))))

;; Run with the middleware-wrapped handler
(tg.api:poll-updates *ctx* *handler*)
```

## Built-in Middleware

TG provides common middleware out of the box:

```lisp
;; Logging
(tg.api:middleware-logging :output *standard-output*)

;; Error handling
(tg.api:middleware-error-handler 
  :on-error (lambda (e) (format t "Error: ~a~%" e)))

;; Rate limiting
(tg.api:middleware-rate-limit 
  :limit 30 
  :window 60)
```

Combine them:

```lisp
(defvar *handler*
  (tg.api:make-middleware-chain
    (list (tg.api:middleware-logging)
          (tg.api:middleware-rate-limit :limit 30)
          (tg.api:middleware-error-handler))
    #'my-handler))
```

## Conditional Middleware

Apply middleware only to certain messages:

```lisp
(defun private-chat-only (middleware)
  "Apply MIDDLEWARE only to private chats."
  (lambda (next)
    (lambda (ctx msg)
      (if (tg.types:chat-private-p (tg.types:message-chat msg))
          (funcall (funcall middleware next) ctx msg)
          (funcall next ctx msg)))))

;; Usage: rate-limit only in groups
(defvar *handler*
  (tg.api:make-middleware-chain
    (list #'logging-middleware
          (private-chat-only #'rate-limit-middleware))
    #'my-handler))
```

## Next Steps

- [Webhooks](webhook.md) - Deploy without polling
- [Production](production.md) - Built-in production middleware with cl-observability
