# cl-retry

A robust retry mechanism for Common Lisp with exponential backoff, jitter, and configurable policies.

## Features

- **Exponential backoff** with configurable base and multiplier
- **Jitter** to prevent thundering herd problems
- **Configurable retry policies** with max attempts, delays, and conditions
- **Pre-built policies** for common use cases
- **Callbacks** for retry, success, and failure events
- **Zero dependencies** (pure Common Lisp)

## Installation

```lisp
;; Add to your project's dependencies
(asdf:load-system :cl-retry)
```

## Quick Start

```lisp
(use-package :cl-retry)

;; Simple retry with defaults (3 attempts, 1s base delay)
(with-retry ()
  (unreliable-http-request))

;; Custom policy
(with-retry (:policy (make-policy :max-attempts 5 :base-delay 0.5))
  (database-query))

;; With callbacks
(with-retry (:policy *aggressive-policy*
             :on-retry (lambda (attempt delay err)
                         (format t "Retry ~d in ~,1fs: ~a~%" attempt delay err)))
  (external-api-call))
```

## API Reference

### Policies

#### `make-policy`

```lisp
(make-policy &key (max-attempts 3)
                  (base-delay 1.0)
                  (max-delay 60.0)
                  (exponential-base 2.0)
                  (jitter 0.1)
                  (retryable-p (constantly t)))
```

| Parameter | Default | Description |
|-----------|---------|-------------|
| `:max-attempts` | 3 | Total attempts including initial try |
| `:base-delay` | 1.0 | Initial delay in seconds |
| `:max-delay` | 60.0 | Maximum delay cap |
| `:exponential-base` | 2.0 | Multiplier per retry (1.0 = constant) |
| `:jitter` | 0.1 | Random variance ±10% |
| `:retryable-p` | `(constantly t)` | Predicate `(condition) -> bool` |

#### Pre-built Policies

| Policy | Attempts | Base Delay | Description |
|--------|----------|------------|-------------|
| `*default-policy*` | 3 | 1.0s | Balanced default |
| `*aggressive-policy*` | 10 | 0.1s | Quick retries |
| `*patient-policy*` | 5 | 5.0s | Slow recovery |
| `*no-retry-policy*` | 1 | - | Single attempt |

### Retry Functions

#### `with-retry`

```lisp
(with-retry ((&key policy on-retry on-success on-failure) &body body)
```

Execute `body` with automatic retries.

#### `retry-call`

```lisp
(retry-call thunk &key policy on-retry on-success on-failure)
```

Functional version of `with-retry`.

### Callbacks

| Callback | Arguments | Called When |
|----------|-----------|-------------|
| `:on-retry` | `(attempt delay condition)` | Before each retry |
| `:on-success` | `(result attempts)` | After success |
| `:on-failure` | `(condition attempts)` | When exhausted |

### Conditions

#### `retry-exhausted`

Signaled when all retry attempts fail.

```lisp
(handler-case
    (with-retry (:policy (make-policy :max-attempts 3))
      (always-fails))
  (retry-exhausted (e)
    (format t "Failed after ~d attempts: ~a"
            (retry-exhausted-attempts e)
            (retry-exhausted-last-error e))))
```

## Examples

### HTTP Request with Logging

```lisp
(defun fetch-with-retry (url)
  (with-retry (:policy (make-policy :max-attempts 5 :base-delay 1.0)
               :on-retry (lambda (n delay err)
                           (log:warn "Retry ~d for ~a: ~a" n url err)))
    (dex:get url)))
```

### Selective Retry by Error Type

```lisp
(defun retry-on-timeout (url)
  (with-retry (:policy (make-policy 
                         :retryable-p (lambda (e)
                                        (typep e 'dexador:timeout))))
    (dex:get url)))
```

### Database with Exponential Backoff

```lisp
(defun robust-query (sql)
  (with-retry (:policy (make-policy :base-delay 0.1
                                     :max-delay 10.0
                                     :exponential-base 2.0))
    (execute-query sql)))
```

## Testing

```bash
# Using Roswell
ros -e '(asdf:test-system :cl-retry)'

# Using SBCL
sbcl --eval '(ql:quickload :cl-retry/tests)' \
     --eval '(asdf:test-system :cl-retry)'
```

## License

MIT
