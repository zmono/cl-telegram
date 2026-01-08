# cl-rate-limit

Token bucket rate limiter for Common Lisp with per-key support.

## Features

- **Token bucket algorithm** for smooth rate limiting
- **Configurable rate and burst** size
- **Per-key limiting** for user/IP/resource isolation
- **Thread-safe** with proper locking
- **Blocking and non-blocking** modes
- **Timeout support** for bounded waits

## Installation

```lisp
(asdf:load-system :cl-rate-limit)
```

## Quick Start

```lisp
(use-package :cl-rate-limit)

;; Create a limiter: 10 requests/second, burst of 10
(defvar *limiter* (make-limiter :rate 10 :burst 10))

;; Blocking acquire (waits if needed)
(with-rate-limit (*limiter*)
  (make-api-call))

;; Non-blocking check
(if (try-acquire *limiter*)
    (make-api-call)
    (format t "Rate limited!~%"))
```

## API Reference

### Basic Limiter

#### `make-limiter`

```lisp
(make-limiter &key (rate 10.0) (burst nil))
```

| Parameter | Default | Description |
|-----------|---------|-------------|
| `:rate` | 10.0 | Tokens per second |
| `:burst` | rate | Maximum accumulated tokens |

#### `acquire`

```lisp
(acquire limiter &key timeout block-p)
```

Acquire a token. Blocks by default until available.

| Parameter | Default | Description |
|-----------|---------|-------------|
| `:timeout` | nil | Max seconds to wait (nil = forever) |
| `:block-p` | t | If nil, error immediately when unavailable |

#### `try-acquire`

```lisp
(try-acquire limiter)
```

Non-blocking acquire. Returns `T` if token acquired, `NIL` otherwise.

#### `release`

```lisp
(release limiter &key (tokens 1))
```

Return tokens to the limiter (for compensation/refund).

#### `limiter-stats`

```lisp
(limiter-stats limiter)
```

Returns plist: `(:tokens N :rate R :burst B :utilization U)`

### Keyed Limiter

For per-user, per-IP, or per-resource limiting:

```lisp
(defvar *user-limiter* (make-keyed-limiter :rate 5 :burst 5))

;; Each user gets their own limit
(acquire *user-limiter* :key user-id)
(try-acquire *user-limiter* :key ip-address)
```

#### `make-keyed-limiter`

```lisp
(make-keyed-limiter &key (rate 10.0) (burst nil))
```

#### Key-specific operations

```lisp
(acquire limiter :key "user-123")
(try-acquire limiter :key "user-123")  
(release limiter :key "user-123")
(limiter-stats limiter :key "user-123")
```

#### Cleanup idle keys

```lisp
(clear-idle-keys *user-limiter* :idle-seconds 3600)
```

### Macro

```lisp
(with-rate-limit (limiter &key timeout) &body body)
```

Execute body after acquiring a token.

### Conditions

| Condition | When |
|-----------|------|
| `rate-limit-exceeded` | Non-blocking acquire fails |
| `rate-limit-timeout` | Timeout expires waiting |

## Examples

### API Rate Limiting

```lisp
(defvar *api-limiter* (make-limiter :rate 30))  ; 30 req/sec

(defun call-api (endpoint)
  (with-rate-limit (*api-limiter* :timeout 5.0)
    (http-request endpoint)))
```

### Per-User Limits

```lisp
(defvar *user-limiter* (make-keyed-limiter :rate 10))

(defun handle-request (user-id)
  (handler-case
      (progn
        (acquire *user-limiter* :key user-id :block-p nil)
        (process-request))
    (rate-limit-exceeded ()
      (return-429-response))))
```

### Burst Handling

```lisp
;; Allow bursts of 100, refill at 10/sec
(defvar *burst-limiter* (make-limiter :rate 10 :burst 100))
```

## License

MIT
