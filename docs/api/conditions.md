# Conditions Reference

Error handling hierarchy for Telegram API errors.

## Condition Hierarchy

```
tg-error (base)
├── tg-api-error (API returned error)
│   ├── tg-bad-request (400)
│   ├── tg-unauthorized (401)
│   ├── tg-forbidden (403)
│   ├── tg-not-found (404)
│   ├── tg-too-many-requests (429)
│   └── tg-server-error (5xx)
├── tg-network-error (connection failed)
└── tg-timeout (request timed out)
```

## Base Conditions

### tg-error

Base condition for all TG errors.

```lisp
(tg.conditions:tg-error-message error) → string
```

### tg-api-error

API returned an error response.

```lisp
(tg.conditions:tg-api-error-code error) → integer
(tg.conditions:tg-api-error-description error) → string
```

## Specific API Errors

### tg-bad-request (400)

Invalid request parameters. This is typically a bug in your code.

```lisp
(handler-case
    (tg.api:send-message ctx 123 "")  ;; Empty text
  (tg.conditions:tg-bad-request (e)
    (format t "Bad request: ~a~%" (tg.conditions:tg-api-error-description e))))
```

Common causes:
- Empty message text
- Invalid chat ID
- Missing required parameter
- Text exceeds 4096 characters

### tg-unauthorized (401)

Invalid or expired bot token.

```lisp
(handler-case
    (tg.api:get-me ctx)
  (tg.conditions:tg-unauthorized (e)
    (error "Check your TELEGRAM_BOT_TOKEN")))
```

### tg-forbidden (403)

Bot lacks permission for this action.

```lisp
(handler-case
    (tg.api:send-message ctx blocked-user-id "Hi")
  (tg.conditions:tg-forbidden (e)
    (format t "User blocked the bot~%")))
```

Common causes:
- User blocked the bot
- Bot was removed from group
- Bot lacks admin rights for requested action

### tg-not-found (404)

Requested resource doesn't exist.

```lisp
(handler-case
    (tg.api:get-file ctx "invalid-file-id")
  (tg.conditions:tg-not-found (e)
    (format t "File not found~%")))
```

### tg-too-many-requests (429)

Rate limited by Telegram.

```lisp
(tg.conditions:tg-too-many-requests-retry-after error) → integer
```

```lisp
(handler-case
    (loop (tg.api:send-message ctx id "spam"))
  (tg.conditions:tg-too-many-requests (e)
    (let ((wait (tg.conditions:tg-too-many-requests-retry-after e)))
      (format t "Rate limited, waiting ~a seconds~%" wait)
      (sleep wait))))
```

The production context handles this automatically with retries.

### tg-server-error (5xx)

Telegram server error. Usually transient.

```lisp
(handler-case
    (tg.api:get-me ctx)
  (tg.conditions:tg-server-error (e)
    (format t "Server error, will retry~%")
    (sleep 5)
    (retry)))
```

## Network Conditions

### tg-network-error

Connection failed (DNS, TCP, SSL errors).

```lisp
(handler-case
    (tg.api:get-me ctx)
  (tg.conditions:tg-network-error (e)
    (format t "Network error: ~a~%" e)))
```

### tg-timeout

Request timed out.

```lisp
(handler-case
    (tg.api:get-updates ctx :timeout 60)
  (tg.conditions:tg-timeout (e)
    (format t "Timeout, retrying~%")))
```

## Error Construction

### make-api-error

```lisp
(tg.conditions:make-api-error code description) → condition
```

Creates the appropriate condition subtype based on HTTP status code.

```lisp
(tg.conditions:make-api-error 429 "Too Many Requests: retry after 10")
;; => #<TG-TOO-MANY-REQUESTS ...>
```

## Error Handling Patterns

### Catch All API Errors

```lisp
(handler-case
    (tg.api:send-message ctx chat-id text)
  (tg.conditions:tg-api-error (e)
    (format t "API error ~a: ~a~%"
            (tg.conditions:tg-api-error-code e)
            (tg.conditions:tg-api-error-description e))))
```

### Catch All TG Errors

```lisp
(handler-case
    (tg.api:get-me ctx)
  (tg.conditions:tg-error (e)
    (format t "TG error: ~a~%" (tg.conditions:tg-error-message e))))
```

### Retry on Transient Errors

```lisp
(defun call-with-retry (fn &key (attempts 3))
  (loop for attempt from 1 to attempts
        do (handler-case
               (return (funcall fn))
             (tg.conditions:tg-network-error ()
               (when (= attempt attempts)
                 (error "Max retries exceeded"))
               (sleep (expt 2 attempt)))
             (tg.conditions:tg-too-many-requests (e)
               (sleep (tg.conditions:tg-too-many-requests-retry-after e))))))
```

### Per-Error Type Handling

```lisp
(defun safe-send (ctx chat-id text)
  (handler-case
      (tg.api:send-message ctx chat-id text)
    (tg.conditions:tg-bad-request (e)
      (format *error-output* "Invalid request: ~a~%" e)
      nil)
    (tg.conditions:tg-forbidden ()
      ;; User blocked bot, remove from database
      (remove-user-from-database chat-id)
      nil)
    (tg.conditions:tg-too-many-requests (e)
      ;; Queue for later
      (queue-for-retry chat-id text 
        (tg.conditions:tg-too-many-requests-retry-after e))
      nil)))
```

## Restarts

The following restarts are available in some contexts:

| Restart | Description |
|---------|-------------|
| `retry` | Retry the operation |
| `use-value` | Return a specified value |
| `skip` | Skip the operation |

```lisp
(handler-bind
    ((tg.conditions:tg-network-error
       (lambda (e)
         (format t "Network error, retrying...~%")
         (invoke-restart 'tg.conditions:retry))))
  (tg.api:send-message ctx chat-id text))
```
