# TG Implementation Plan

This document contains the detailed implementation plan for the TG library. Each task includes rationale, technical approach, and acceptance criteria.

## Current Implementation Status (Updated 2026-01-08)

| Phase | Status | Files | Lines |
|-------|--------|-------|-------|
| Phase 0: Foundation Libraries | ✅ Complete | 26 | ~1200 |
| Phase 1: TG Foundation | ✅ Complete | 17 | ~1800 |
| Phase 2: Rich API | ✅ Complete | 8 | ~2000 |
| Phase 3: Bot Framework | ✅ Complete | 9 | ~1200 |
| Phase 4: Production Features | ✅ Complete | 5 | ~1000 |
| **Total** | | **65+** | **~9200** |

**All phases complete.** Including: Foundation libs, Rich API, Actors/State Machines, Production-grade framework, CI/CD, and Documentation stubs.

---

## Phase 0: Foundation Libraries ✅

Before building TG itself, we create **5 standalone libraries** that are reusable across any Common Lisp project. These fill gaps in the CL ecosystem and allow us to focus TG purely on Telegram-specific logic.

### Library Overview

| Library | Purpose | Dependencies |
|---------|---------|--------------|
| **cl-retry** | Exponential backoff with jitter | None (pure CL) |
| **cl-rate-limit** | Token bucket rate limiting | bordeaux-threads |
| **cl-connection-pool** | Generic resource pooling | bordeaux-threads |
| **cl-observability** | Metrics + Logging protocols | None (protocols only) |
| **cl-graceful** | Shutdown coordination | bordeaux-threads, trivial-signal |

---

### 0.1 cl-retry

**Goal**: Provide a robust retry mechanism with exponential backoff, jitter, and configurable policies.

**Repository**: `github.com/USER/cl-retry`

#### API Design:

```lisp
(defclass retry-policy ()
  ((max-attempts :initarg :max-attempts :initform 3)
   (base-delay :initarg :base-delay :initform 1.0)
   (max-delay :initarg :max-delay :initform 60.0)
   (exponential-base :initarg :exponential-base :initform 2.0)
   (jitter :initarg :jitter :initform 0.1)
   (retryable-p :initarg :retryable-p :initform (constantly t))))

(defmacro with-retry ((&key policy on-retry) &body body)
  "Execute BODY with automatic retries according to POLICY.")

(defun retry-call (policy thunk &key on-retry)
  "Functional version of WITH-RETRY.")

(defun make-policy (&key (max-attempts 3) (base-delay 1.0) 
                         (max-delay 60.0) (jitter 0.1)
                         (retryable-p (constantly t)))
  "Create a retry policy.")

;; Pre-built policies
(defvar *default-policy* (make-policy))
(defvar *aggressive-policy* (make-policy :max-attempts 10 :base-delay 0.1))
(defvar *patient-policy* (make-policy :max-attempts 5 :base-delay 5.0 :max-delay 300.0))
```

#### Features:
- Pure Common Lisp (no dependencies)
- Configurable backoff curves (exponential, linear, constant)
- Random jitter to prevent thundering herd
- Condition-based retry decisions
- Hooks for logging/metrics on each retry

**Acceptance Criteria**:
- Works on SBCL, CCL, ECL
- 100% test coverage
- Documented with examples
- Published to Quicklisp (or Ultralisp)

---

### 0.2 cl-rate-limit

**Goal**: Token bucket rate limiter with support for multiple limits (global, per-key).

**Repository**: `github.com/USER/cl-rate-limit`

#### API Design:

```lisp
(defclass rate-limiter ()
  ((tokens-per-second :initarg :rate :initform 10)
   (burst-size :initarg :burst :initform 10)))

(defclass keyed-rate-limiter (rate-limiter)
  ((key-limits :initform (make-hash-table :test 'equal))))

(defgeneric acquire (limiter &key key timeout block-p)
  (:documentation "Acquire a token. Blocks if BLOCK-P is true (default).
                   Returns T if acquired, NIL if timed out."))

(defgeneric try-acquire (limiter &key key)
  (:documentation "Non-blocking acquire. Returns T if acquired, NIL otherwise."))

(defgeneric release (limiter &key key tokens)
  (:documentation "Return tokens to the limiter (for compensation)."))

(defgeneric limiter-stats (limiter &key key)
  (:documentation "Return (available-tokens last-refill-time)."))

(defmacro with-rate-limit ((limiter &key key timeout) &body body)
  "Execute BODY after acquiring a token from LIMITER.")
```

#### Features:
- Thread-safe token bucket algorithm
- Per-key rate limiting (e.g., per-user, per-chat)
- Configurable burst size
- Non-blocking try-acquire
- Stats for monitoring

**Acceptance Criteria**:
- Thread-safe under concurrent access
- Accurate rate limiting (within 5% of target rate)
- No busy-waiting (uses condition variables)
- Handles clock drift gracefully

---

### 0.3 cl-connection-pool

**Goal**: Generic resource pooling with health checks, idle timeout, and metrics.

**Repository**: `github.com/USER/cl-connection-pool`

#### API Design:

```lisp
(defclass pool ()
  ((max-size :initarg :max-size :initform 10)
   (min-size :initarg :min-size :initform 0)
   (idle-timeout :initarg :idle-timeout :initform 60)
   (max-lifetime :initarg :max-lifetime :initform 3600)
   (create-fn :initarg :create :initform (error "Required"))
   (destroy-fn :initarg :destroy :initform #'identity)
   (validate-fn :initarg :validate :initform (constantly t))))

(defgeneric pool-acquire (pool &key timeout)
  (:documentation "Get a resource from the pool. Blocks until available."))

(defgeneric pool-release (pool resource)
  (:documentation "Return a resource to the pool."))

(defgeneric pool-invalidate (pool resource)
  (:documentation "Remove a resource from the pool (e.g., after error)."))

(defgeneric pool-shutdown (pool &key timeout)
  (:documentation "Close all resources and shut down the pool."))

(defgeneric pool-stats (pool)
  (:documentation "Return pool statistics as plist."))

(defmacro with-pooled-resource ((var pool &key timeout) &body body)
  "Execute BODY with VAR bound to a pooled resource.")
```

#### Features:
- Generic (works for connections, threads, any resource)
- Health checks before returning resources
- Idle eviction with configurable timeout
- Maximum lifetime to prevent stale resources
- Warm-up support (min-size)
- Detailed statistics

**Acceptance Criteria**:
- No resource leaks under any condition
- Thread-safe acquire/release
- Respects max-size limit
- Idle resources are evicted
- Clean shutdown waits for in-use resources

---

### 0.4 cl-observability

**Goal**: Define protocol-only interfaces for metrics and logging, with null and simple implementations.

**Repository**: `github.com/USER/cl-observability`

#### API Design:

```lisp
;;; ============ METRICS PROTOCOL ============
(defgeneric metrics-counter (backend name &key tags delta)
  (:documentation "Increment a counter by DELTA (default 1)."))

(defgeneric metrics-gauge (backend name value &key tags)
  (:documentation "Set a gauge to VALUE."))

(defgeneric metrics-histogram (backend name value &key tags)
  (:documentation "Record a histogram observation."))

(defgeneric metrics-timing (backend name duration-ms &key tags)
  (:documentation "Record a timing in milliseconds."))

(defmacro with-timing ((backend name &key tags) &body body)
  "Execute BODY and record its duration.")

;;; ============ LOGGING PROTOCOL ============
(defgeneric log-message (backend level message &rest args)
  (:documentation "Log a message at LEVEL (:debug :info :warn :error)."))

(defmacro log-debug (backend message &rest args) ...)
(defmacro log-info (backend message &rest args) ...)
(defmacro log-warn (backend message &rest args) ...)
(defmacro log-error (backend message &rest args) ...)

;;; ============ IMPLEMENTATIONS ============
(defclass null-metrics () ())   ;; No-op, zero overhead
(defclass null-logger () ())    ;; No-op

(defclass stdout-logger ()
  ((min-level :initarg :min-level :initform :info)
   (format :initarg :format :initform :text)))  ;; :text or :json

(defclass simple-metrics ()
  ((counters :initform (make-hash-table :test 'equal))
   (gauges :initform (make-hash-table :test 'equal))))
```

#### Features:
- Protocol-only (no forced dependencies)
- Null implementations for production (zero overhead)
- Simple stdout logger included
- In-memory metrics for testing
- Easy integration points for Prometheus, StatsD, Log4CL

**Acceptance Criteria**:
- Null backends have no runtime cost
- Protocols are extensible
- Works with any logging/metrics library
- Thread-safe metric updates

---

### 0.5 cl-graceful

**Goal**: Coordinate graceful shutdown across multiple components with signal handling.

**Repository**: `github.com/USER/cl-graceful`

#### API Design:

```lisp
(defclass shutdown-coordinator ()
  ((components :initform nil)
   (state :initform :running)  ;; :running, :shutting-down, :stopped
   (timeout :initarg :timeout :initform 30)))

(defgeneric register (coordinator component &key priority name)
  (:documentation "Register a component for shutdown. Lower priority = shutdown first."))

(defgeneric unregister (coordinator component)
  (:documentation "Remove a component from shutdown."))

(defgeneric initiate-shutdown (coordinator &key reason timeout)
  (:documentation "Begin graceful shutdown. Returns when complete or timeout."))

(defgeneric shutdown-state (coordinator)
  (:documentation "Return current state: :running, :shutting-down, :stopped."))

;;; Component protocol (what components implement)
(defgeneric component-shutdown (component &key timeout)
  (:documentation "Shut down this component within TIMEOUT seconds."))

(defgeneric component-name (component)
  (:documentation "Human-readable name for logging."))

;;; Signal handling
(defun install-signal-handlers (coordinator &key (signals '(:sigterm :sigint)))
  "Install OS signal handlers that trigger shutdown.")

;;; Utilities
(defmacro with-shutdown-handler ((coordinator) &body body)
  "Execute BODY with shutdown handling installed.")

(defun wait-for-shutdown (coordinator &key timeout)
  "Block until shutdown is initiated or TIMEOUT.")
```

#### Features:
- Priority-based shutdown ordering
- Timeout enforcement per component
- Signal handling (SIGTERM, SIGINT)
- State machine with clear transitions
- Thread coordination (wait for workers)

**Acceptance Criteria**:
- Components shut down in priority order
- Respects per-component timeouts
- Handles SIGTERM/SIGINT on SBCL, CCL
- Thread-safe state transitions
- Logs shutdown progress

---

### Phase 0 Implementation Order

```
1. cl-retry (0 deps, used by everything)
     ↓
2. cl-rate-limit (uses bt only)
     ↓
3. cl-connection-pool (uses bt only)
     ↓
4. cl-observability (0 deps, protocols only)
     ↓
5. cl-graceful (uses bt + signals)
```

Each library should be:
- In its own Git repository
- Registered with Ultralisp/Quicklisp
- MIT licensed
- Documented with README + examples

---

## Phase 1: Foundation ✅

### 1.1 Project Structure and Build System ✅

**Goal**: Establish the ASDF system definition and package structure.

**Tasks**:

```
[x] Create tg.asd with system definition
[x] Define package hierarchy:
    - tg.protocols    (backend protocols)
    - tg.backends     (default implementations)
    - tg.types        (CLOS type definitions)
    - tg.api          (Telegram API methods)
    - tg.conditions   (condition types)
    - tg              (main re-exporting package)
[x] Set up directory structure:
    src/
      protocols/
      backends/
      types/
      api/
      conditions/
    tests/
```

**Rationale**: A clean package structure prevents symbol conflicts and allows users to load only what they need. The protocol/backend split enforces our abstraction-first principle.

**Acceptance Criteria**:
- ✅ `(ql:quickload :tg)` loads without errors
- ✅ Each sub-package is independently loadable
- ✅ No circular dependencies between packages

---

### 1.2 Backend Protocols

**Goal**: Define generic function protocols for all external dependencies.

**Protocols to Define**:

#### 1.2.1 HTTP Protocol (`src/protocols/http.lisp`)

```lisp
(defgeneric http-request (backend method url &key headers body timeout stream)
  (:documentation "Perform an HTTP request. Returns (values body status-code headers)."))

(defgeneric http-request-async (backend method url callback &key headers body timeout)
  (:documentation "Perform async HTTP request. Calls CALLBACK with (body status headers error)."))

(defgeneric http-download (backend url destination &key headers progress-callback)
  (:documentation "Download file to DESTINATION path or stream."))

(defgeneric http-upload (backend url source &key headers filename content-type)
  (:documentation "Upload file from SOURCE path or stream."))
```

#### 1.2.2 JSON Protocol (`src/protocols/json.lisp`)

```lisp
(defgeneric json-encode (backend object &key stream)
  (:documentation "Encode OBJECT to JSON. Returns string or writes to STREAM."))

(defgeneric json-decode (backend source &key key-fn)
  (:documentation "Decode JSON from string or stream. KEY-FN transforms object keys."))

(defgeneric json-encode-to-stream (backend object stream)
  (:documentation "Encode directly to stream for efficiency."))
```

#### 1.2.3 Threading Protocol (`src/protocols/threading.lisp`)

```lisp
(defgeneric make-thread (backend function &key name)
  (:documentation "Create and start a new thread running FUNCTION."))

(defgeneric make-lock (backend &key name)
  (:documentation "Create a mutex lock."))

(defgeneric with-lock-held (backend lock thunk)
  (:documentation "Execute THUNK with LOCK held."))

(defgeneric make-condition-variable (backend)
  (:documentation "Create a condition variable for signaling."))

(defgeneric condition-wait (backend cv lock &key timeout)
  (:documentation "Wait on condition variable CV, releasing LOCK."))

(defgeneric condition-notify (backend cv)
  (:documentation "Wake one thread waiting on CV."))
```

#### 1.2.4 Timer Protocol (`src/protocols/timer.lisp`)

```lisp
(defgeneric schedule-timer (backend delay function &key repeat name)
  (:documentation "Schedule FUNCTION to run after DELAY seconds. If REPEAT, reschedule after each run."))

(defgeneric cancel-timer (backend timer)
  (:documentation "Cancel a scheduled timer."))
```

**Rationale**: These protocols cover 95% of external dependency needs. The generic functions allow CLOS dispatch to select implementations at runtime.

**Acceptance Criteria**:
- All protocols have comprehensive docstrings
- Each generic function has a `:documentation` option
- No protocol imports any external library

---

### 1.3 Default Backend Implementations

**Goal**: Provide working implementations using common CL libraries.

#### 1.3.1 Dexador HTTP Backend (`src/backends/http-dexador.lisp`)

```lisp
(defclass dexador-backend () ())

(defmethod http-request ((backend dexador-backend) method url &key headers body timeout stream)
  (multiple-value-bind (body status response-headers)
      (dex:request url
                   :method method
                   :headers headers
                   :content body
                   :read-timeout (or timeout 30)
                   :want-stream stream)
    (values body status response-headers)))
```

**Dependencies**: `dexador`

#### 1.3.2 Jonathan JSON Backend (`src/backends/json-jonathan.lisp`)

```lisp
(defclass jonathan-backend () ())

(defmethod json-encode ((backend jonathan-backend) object &key stream)
  (let ((json (jonathan:to-json object)))
    (if stream
        (write-string json stream)
        json)))

(defmethod json-decode ((backend jonathan-backend) source &key key-fn)
  (jonathan:parse source :keyword-normalizer (or key-fn #'identity)))
```

**Dependencies**: `jonathan`

#### 1.3.3 Bordeaux-Threads Backend (`src/backends/threading-bt.lisp`)

```lisp
(defclass bt-backend () ())

(defmethod make-thread ((backend bt-backend) function &key name)
  (bt:make-thread function :name name))

(defmethod make-lock ((backend bt-backend) &key name)
  (bt:make-lock :name name))
```

**Dependencies**: `bordeaux-threads`

**Rationale**: These are the most popular and well-maintained libraries for each domain. Users can swap them if needed.

**Acceptance Criteria**:
- Each backend passes its protocol's test suite
- Backends are loaded conditionally (via ASDF `:feature` or separate systems)
- Default backend selection works automatically

---

### 1.4 Context Object

**Goal**: Create a central configuration object that holds all backends and bot settings.

```lisp
(defclass tg-context ()
  ((token :initarg :token :reader context-token)
   (api-url :initarg :api-url :reader context-api-url
            :initform "https://api.telegram.org")
   (http-backend :initarg :http-backend :reader context-http)
   (json-backend :initarg :json-backend :reader context-json)
   (thread-backend :initarg :thread-backend :reader context-thread)
   (timer-backend :initarg :timer-backend :reader context-timer)))

(defun make-context (&key token
                          (api-url "https://api.telegram.org")
                          (http-backend (make-instance 'dexador-backend))
                          (json-backend (make-instance 'jonathan-backend))
                          (thread-backend (make-instance 'bt-backend))
                          (timer-backend (make-instance 'trivial-timer-backend)))
  (make-instance 'tg-context
                 :token token
                 :api-url api-url
                 :http-backend http-backend
                 :json-backend json-backend
                 :thread-backend thread-backend
                 :timer-backend timer-backend))
```

**Rationale**: A context object allows multiple bot instances with different backends in the same Lisp image. It also makes testing trivial—just inject mock backends.

**Acceptance Criteria**:
- Context creation works with minimal arguments (just token)
- All backends are customizable
- Context can be passed to all API functions

---

### 1.5 Core Types

**Goal**: Define CLOS classes for fundamental Telegram entities.

#### Priority Types (Phase 1):

| Type | Fields | Notes |
|------|--------|-------|
| `user` | id, is-bot, first-name, last-name, username, language-code | Core entity |
| `chat` | id, type, title, username | Minimal for now |
| `message` | id, from, chat, date, text, entities | Most important type |
| `message-entity` | type, offset, length, url, user | Text formatting |
| `update` | id, message, edited-message, callback-query, ... | Polymorphic |

#### Design Pattern:

```lisp
(defclass user ()
  ((id :initarg :id :reader user-id :type integer)
   (is-bot :initarg :is-bot :reader user-bot-p :type boolean)
   (first-name :initarg :first-name :reader user-first-name :type string)
   (last-name :initarg :last-name :reader user-last-name :type (or string null))
   (username :initarg :username :reader user-username :type (or string null))
   (language-code :initarg :language-code :reader user-language-code :type (or string null))))

;; Pretty printing for REPL
(defmethod print-object ((user user) stream)
  (print-unreadable-object (user stream :type t)
    (format stream "~a~@[ @~a~]" 
            (user-first-name user)
            (user-username user))))

;; Type predicate
(defun user-p (object)
  (typep object 'user))
```

#### JSON Deserialization:

```lisp
(defgeneric from-json (type json-data context)
  (:documentation "Convert JSON plist/hash to CLOS object."))

(defmethod from-json ((type (eql 'user)) data context)
  (make-instance 'user
                 :id (getf data :|id|)
                 :is-bot (getf data :|is_bot|)
                 :first-name (getf data :|first_name|)
                 :last-name (getf data :|last_name|)
                 :username (getf data :|username|)
                 :language-code (getf data :|language_code|)))
```

**Acceptance Criteria**:
- All core types have CLOS definitions
- `print-object` produces readable REPL output
- `from-json` correctly deserializes API responses
- Optional fields are truly `nil` when absent

---

### 1.6 Condition System

**Goal**: Define restartable conditions for all API error cases.

#### Condition Hierarchy:

```
tg-error (error)
├── tg-api-error
│   ├── tg-bad-request (400)
│   ├── tg-unauthorized (401)
│   ├── tg-forbidden (403)
│   ├── tg-not-found (404)
│   ├── tg-conflict (409)
│   ├── tg-too-many-requests (429)
│   │   └── retry-after slot
│   └── tg-server-error (5xx)
├── tg-network-error
│   ├── tg-timeout
│   └── tg-connection-failed
└── tg-parse-error
```

#### Implementation:

```lisp
(define-condition tg-error (error)
  ((context :initarg :context :reader tg-error-context)))

(define-condition tg-api-error (tg-error)
  ((status-code :initarg :status-code :reader tg-error-status-code)
   (description :initarg :description :reader tg-error-description)
   (error-code :initarg :error-code :reader tg-error-code))
  (:report (lambda (c stream)
             (format stream "Telegram API error ~a: ~a"
                     (tg-error-status-code c)
                     (tg-error-description c)))))

(define-condition tg-too-many-requests (tg-api-error)
  ((retry-after :initarg :retry-after :reader tg-error-retry-after))
  (:report (lambda (c stream)
             (format stream "Rate limited. Retry after ~a seconds."
                     (tg-error-retry-after c)))))
```

#### Restarts:

```lisp
(defun call-api (context method params)
  (restart-case
      (perform-request context method params)
    (retry ()
      :report "Retry the API call"
      (call-api context method params))
    (use-value (value)
      :report "Return a specific value instead"
      :interactive (lambda () (list (read)))
      value)
    (skip ()
      :report "Skip this operation and return NIL"
      nil)))
```

**Acceptance Criteria**:
- All Telegram error codes have dedicated conditions
- `retry-after` is extracted for 429 errors
- Restarts allow graceful error handling
- Conditions print readable error messages

---

### 1.7 API Request Layer

**Goal**: Build the low-level API request infrastructure.

#### Base Request Function:

```lisp
(defun api-request (context method &key params files)
  "Make a Telegram Bot API request.
   METHOD is the API method name (string).
   PARAMS is a plist of parameters.
   FILES is an alist of (field-name . file-spec) for multipart uploads."
  (let* ((url (build-url context method))
         (body (prepare-body context params files))
         (headers (prepare-headers files)))
    (with-api-error-handling (context)
      (multiple-value-bind (response status)
          (http-request (context-http context) :post url
                        :headers headers
                        :body body)
        (parse-response context response status)))))

(defun build-url (context method)
  (format nil "~a/bot~a/~a"
          (context-api-url context)
          (context-token context)
          method))
```

#### Response Parsing:

```lisp
(defun parse-response (context response status)
  (let ((json (json-decode (context-json context) response)))
    (if (getf json :|ok|)
        (getf json :|result|)
        (signal-api-error context json status))))
```

**Acceptance Criteria**:
- All requests go through `api-request`
- Error handling is centralized
- Multipart file uploads work
- Response is parsed and typed

---

### 1.8 Basic API Methods

**Goal**: Implement the minimum methods for a working bot.

#### Methods for Phase 1:

| Method | Purpose |
|--------|---------|
| `get-me` | Verify bot token, get bot info |
| `get-updates` | Long-poll for updates |
| `send-message` | Send text message |
| `reply` | Convenience wrapper for replies |

#### Implementation Style:

```lisp
(defun get-me (context)
  "Get basic information about the bot.
   Returns a USER object."
  (let ((result (api-request context "getMe")))
    (from-json 'user result context)))

(defun send-message (context chat-id text &key parse-mode
                                               disable-notification
                                               reply-to-message-id
                                               reply-markup)
  "Send a text message.
   CHAT-ID is an integer or @username string.
   TEXT is the message text.
   Returns the sent MESSAGE object."
  (let ((result (api-request context "sendMessage"
                             :params (list :|chat_id| chat-id
                                          :|text| text
                                          :|parse_mode| parse-mode
                                          :|disable_notification| disable-notification
                                          :|reply_to_message_id| reply-to-message-id
                                          :|reply_markup| (when reply-markup
                                                            (json-encode (context-json context) reply-markup))))))
    (from-json 'message result context)))

(defun reply (context message text &rest args)
  "Reply to MESSAGE with TEXT.
   Convenience function that sets reply-to-message-id automatically."
  (apply #'send-message context
         (chat-id (message-chat message))
         text
         :reply-to-message-id (message-id message)
         args))
```

**Acceptance Criteria**:
- `get-me` returns a `user` object
- `send-message` sends a message and returns `message` object
- `get-updates` returns a list of `update` objects
- All functions have docstrings

---

### 1.9 Update Polling

**Goal**: Implement reliable long-polling for updates.

```lisp
(defun get-updates (context &key offset limit timeout allowed-updates)
  "Long-poll for updates.
   OFFSET: identifier of first update to return
   LIMIT: max number of updates (1-100, default 100)
   TIMEOUT: long-polling timeout in seconds (default 30)
   ALLOWED-UPDATES: list of update types to receive"
  (let ((result (api-request context "getUpdates"
                             :params (list :|offset| offset
                                          :|limit| (or limit 100)
                                          :|timeout| (or timeout 30)
                                          :|allowed_updates| allowed-updates))))
    (mapcar (lambda (u) (from-json 'update u context)) result)))

(defun poll-updates (context handler &key (timeout 30) allowed-updates)
  "Continuously poll for updates and call HANDLER on each.
   HANDLER is called with (context update).
   Returns when interrupted."
  (let ((offset nil))
    (loop
      (handler-case
          (let ((updates (get-updates context
                                      :offset offset
                                      :timeout timeout
                                      :allowed-updates allowed-updates)))
            (dolist (update updates)
              (setf offset (1+ (update-id update)))
              (funcall handler context update)))
        (tg-network-error (e)
          (declare (ignore e))
          (sleep 1))
        (tg-too-many-requests (e)
          (sleep (tg-error-retry-after e)))))))
```

**Acceptance Criteria**:
- Long-polling works with configurable timeout
- Offset is tracked correctly (no duplicate updates)
- Rate limits are handled gracefully
- Network errors cause retry, not crash

---

### 1.10 Testing Infrastructure

**Goal**: Create mock backends for unit testing.

#### Mock HTTP Backend:

```lisp
(defclass mock-http-backend ()
  ((responses :initarg :responses :accessor mock-responses :initform nil)
   (requests :accessor mock-requests :initform nil)))

(defmethod http-request ((backend mock-http-backend) method url &key headers body timeout stream)
  (declare (ignore timeout stream))
  (push (list :method method :url url :headers headers :body body)
        (mock-requests backend))
  (let ((response (pop (mock-responses backend))))
    (if response
        (values (first response) (second response) (third response))
        (error "No mock response configured"))))
```

#### Test Helpers:

```lisp
(defmacro with-mock-telegram ((&key responses) &body body)
  "Execute BODY with mocked Telegram API.
   RESPONSES is a list of (body status headers) to return in order."
  `(let* ((mock-http (make-instance 'mock-http-backend :responses ,responses))
          (mock-json (make-instance 'jonathan-backend))
          (ctx (make-context :token "test-token"
                            :http-backend mock-http
                            :json-backend mock-json)))
     ,@body))
```

**Acceptance Criteria**:
- Tests don't make real HTTP requests
- Mock responses can be configured per test
- Request history is captured for assertions
- Tests run in under 1 second total

---

## Phase 2: Rich API 🔄

### 2.1 Type Code Generation ✅

**Goal**: Auto-generate 100+ CLOS types from Telegram's API specification instead of hand-writing them.

#### Why Generate?

- Telegram has **100+ types** and **90+ methods** — hand-writing is error-prone
- API updates frequently — regeneration is faster than manual updates
- Consistency — all types follow the same patterns
- Complete coverage — no missed fields

#### Data Source

Telegram publishes a machine-readable API spec:
- **Source**: https://github.com/nicoptere/telegram-bot-api (TypeScript definitions)
- **Alternative**: https://core.telegram.org/bots/api (HTML, needs scraping)
- **Best**: Parse the TypeScript `.d.ts` files which have complete type info

#### Generator Design (`tools/generate-types.lisp`):

```lisp
(defun generate-all (spec-file output-dir)
  "Generate all types and methods from API spec."
  (let ((spec (parse-typescript-spec spec-file)))
    ;; Generate types
    (dolist (type (spec-types spec))
      (generate-type-file type output-dir))
    ;; Generate methods
    (dolist (method (spec-methods spec))
      (generate-method-file method output-dir))
    ;; Generate package definition
    (generate-package-file spec output-dir)))

(defun generate-type-file (type output-dir)
  "Generate a single type file."
  (let ((path (merge-pathnames (format nil "~a.lisp" (type-name type)) output-dir)))
    (with-open-file (out path :direction :output :if-exists :supersede)
      (format out ";;;; Auto-generated from Telegram Bot API spec~%")
      (format out ";;;; DO NOT EDIT — regenerate with tools/generate-types.lisp~%~%")
      (print-defclass type out)
      (print-from-json type out)
      (print-to-json type out)
      (print-print-object type out)
      (print-predicate type out)
      (print-builder type out))))
```

#### Generated Code Example:

**Input** (from TypeScript):
```typescript
interface User {
  id: number;
  is_bot: boolean;
  first_name: string;
  last_name?: string;
  username?: string;
  language_code?: string;
}
```

**Output** (generated Lisp):
```lisp
;;;; Auto-generated from Telegram Bot API spec
;;;; DO NOT EDIT — regenerate with tools/generate-types.lisp

(in-package :tg.types)

(defclass user ()
  ((id
    :initarg :id
    :reader user-id
    :type integer
    :documentation "Unique identifier for this user")
   (is-bot
    :initarg :is-bot
    :reader user-bot-p
    :type boolean
    :documentation "True if this user is a bot")
   (first-name
    :initarg :first-name
    :reader user-first-name
    :type string
    :documentation "User's first name")
   (last-name
    :initarg :last-name
    :reader user-last-name
    :type (or string null)
    :initform nil
    :documentation "User's last name (optional)")
   (username
    :initarg :username
    :reader user-username
    :type (or string null)
    :initform nil
    :documentation "User's username (optional)")
   (language-code
    :initarg :language-code
    :reader user-language-code
    :type (or string null)
    :initform nil
    :documentation "IETF language tag (optional)"))
  (:documentation "Represents a Telegram user or bot."))

(defmethod from-json ((type (eql 'user)) data context)
  (make-instance 'user
    :id (gethash "id" data)
    :is-bot (gethash "is_bot" data)
    :first-name (gethash "first_name" data)
    :last-name (gethash "last_name" data)
    :username (gethash "username" data)
    :language-code (gethash "language_code" data)))

(defmethod to-json ((obj user) context)
  (let ((ht (make-hash-table :test 'equal)))
    (setf (gethash "id" ht) (user-id obj))
    (setf (gethash "is_bot" ht) (user-bot-p obj))
    (setf (gethash "first_name" ht) (user-first-name obj))
    (when (user-last-name obj)
      (setf (gethash "last_name" ht) (user-last-name obj)))
    (when (user-username obj)
      (setf (gethash "username" ht) (user-username obj)))
    (when (user-language-code obj)
      (setf (gethash "language_code" ht) (user-language-code obj)))
    ht))

(defmethod print-object ((user user) stream)
  (print-unreadable-object (user stream :type t)
    (format stream "~a~@[ @~a~]"
            (user-first-name user)
            (user-username user))))

(defun user-p (object)
  "Return T if OBJECT is a USER."
  (typep object 'user))

(defun make-user (&key id is-bot first-name last-name username language-code)
  "Create a USER instance."
  (make-instance 'user
    :id id
    :is-bot is-bot
    :first-name first-name
    :last-name last-name
    :username username
    :language-code language-code))
```

#### Naming Conventions:

| Telegram Name | Lisp Name | Accessor |
|---------------|-----------|----------|
| `first_name` | `:first-name` | `user-first-name` |
| `is_bot` | `:is-bot` | `user-bot-p` |
| `chat_id` | `:chat-id` | `message-chat-id` |
| `ChatMemberOwner` | `chat-member-owner` | `chat-member-owner-p` |

#### Build Integration:

```lisp
;; In tg.asd
(defsystem "tg"
  :build-operation "program-op"
  :build-pathname "generate-types"
  :components
  ((:module "tools"
    :components ((:file "spec-parser")
                 (:file "generator")))
   (:module "src"
    :depends-on ("tools")
    :components ...)))

;; Makefile
generate-types:
	sbcl --load tools/generate-types.lisp \
	     --eval '(generate-all "spec/api.d.ts" "src/types/generated/")'
```

**Acceptance Criteria**:
- All 100+ types are generated correctly
- Generated code compiles without warnings
- JSON round-trip works: `(= obj (from-json type (to-json obj)))`
- Regeneration is idempotent
- Diff shows only API changes, not generator changes

### 2.2 File Handling

```lisp
(defgeneric file-source (source)
  (:documentation "Create a file source for uploads."))

(defmethod file-source ((path pathname))
  (make-instance 'file-path-source :path path))

(defmethod file-source ((url string))
  (make-instance 'file-url-source :url url))

(defmethod file-source ((bytes vector))
  (make-instance 'file-bytes-source :bytes bytes))
```

### 2.3 All Message Methods

Implement send-* methods:
- `send-photo`, `send-audio`, `send-document`, `send-video`
- `send-animation`, `send-voice`, `send-video-note`
- `send-location`, `send-venue`, `send-contact`
- `send-poll`, `send-dice`, `send-sticker`
- `send-media-group`

### 2.4 Message Editing

- `edit-message-text`
- `edit-message-caption`
- `edit-message-media`
- `edit-message-reply-markup`
- `delete-message`

### 2.5 Inline Mode

- InlineQuery handling
- InlineQueryResult types (all 20)
- `answer-inline-query`

### 2.6 Callback Queries

- CallbackQuery type
- `answer-callback-query`
- Callback data parsing utilities

---

## Phase 3: Ergonomics ✅

### 3.1 Actor Model

```lisp
(defclass bot-actor ()
  ((context :initarg :context)
   (state :initarg :initial-state :accessor actor-state)
   (mailbox :initform (make-mailbox))))

(defmacro define-bot-actor (name (&rest slots) &body handlers)
  ...)
```

### 3.2 State Machine DSL

```lisp
(define-state-machine order-flow ()
  (:initial :start)
  (:states
    (:start
     (on-message (msg)
       (reply msg "What would you like to order?")
       (transition :awaiting-item)))
    (:awaiting-item
     (on-message (msg)
       (setf (order-item self) (text msg))
       (reply msg "How many?")
       (transition :awaiting-quantity)))))
```

### 3.3 Command Parsing

```lisp
(define-command "/start" (ctx msg &rest args)
  (send-message ctx (chat-id msg) "Welcome!"))

(define-command "/help" (ctx msg &key topic)
  (send-message ctx (chat-id msg) (get-help topic)))
```

### 3.4 Middleware System

```lisp
(defun make-bot (&key token middlewares handlers)
  ...)

(defun logging-middleware (handler)
  (lambda (ctx update)
    (log:info "Received update ~a" (update-id update))
    (funcall handler ctx update)))
```

### 3.5 Webhook Server

Integrate with HTTP servers:
- Hunchentoot backend
- Woo backend
- Clack adapter for portability

---

## Phase 4: Production ✅

### 4.1 Connection Pooling

**Goal**: Reuse HTTP connections to reduce latency and resource usage.

#### Connection Pool Protocol (`src/protocols/pool.lisp`)

```lisp
(defgeneric pool-acquire (pool &key timeout)
  (:documentation "Acquire a connection from the pool. Blocks if none available."))

(defgeneric pool-release (pool connection)
  (:documentation "Return a connection to the pool."))

(defgeneric pool-shutdown (pool &key timeout)
  (:documentation "Close all connections and shut down the pool."))

(defgeneric pool-stats (pool)
  (:documentation "Return pool statistics: active, idle, waiting, total."))
```

#### Implementation:

```lisp
(defclass connection-pool ()
  ((max-connections :initarg :max-connections :initform 10)
   (idle-timeout :initarg :idle-timeout :initform 60) ;; seconds
   (connections :initform (make-queue))
   (active-count :initform 0)
   (lock :initform (bt:make-lock))
   (condition :initform (bt:make-condition-variable))))

(defmethod pool-acquire ((pool connection-pool) &key (timeout 30))
  (with-lock-held (pool-lock pool)
    (loop
      (when-let ((conn (queue-pop (pool-connections pool))))
        (if (connection-alive-p conn)
            (progn (incf (pool-active-count pool))
                   (return conn))
            (connection-close conn)))  ;; Discard stale connection
      (when (< (pool-active-count pool) (pool-max-connections pool))
        (incf (pool-active-count pool))
        (return (make-new-connection pool)))
      (unless (condition-wait (pool-condition pool) (pool-lock pool) :timeout timeout)
        (error 'pool-timeout)))))
```

#### Context Integration:

```lisp
(defclass tg-context ()
  (...
   (connection-pool :initarg :connection-pool :reader context-pool
                    :initform nil)
   (use-pooling :initarg :use-pooling :initform t)))

(defun api-request (context method &key params files)
  (if (and (context-use-pooling context) (context-pool context))
      (with-pooled-connection (conn (context-pool context))
        (perform-request-with-connection context conn method params files))
      (perform-request context method params files)))
```

**Rationale**: Telegram Bot API calls are frequent. Creating a new TCP+TLS connection for each request adds ~100-300ms latency. Connection pooling amortizes this cost.

**Acceptance Criteria**:
- Pool respects `max-connections` limit
- Idle connections are closed after timeout
- Pool gracefully handles connection failures
- `pool-stats` returns accurate metrics
- Tests verify no connection leaks

---

### 4.2 Rate Limit Handling

**Goal**: Automatically respect Telegram's rate limits to avoid 429 errors.

#### Rate Limiter Design:

```lisp
(defclass rate-limiter ()
  ((requests-per-second :initarg :rps :initform 30)  ;; Global limit
   (per-chat-limit :initarg :per-chat :initform 1)   ;; 1 msg/sec per chat
   (per-group-limit :initarg :per-group :initform 20) ;; 20 msg/min per group
   (tokens :initform 30)
   (last-refill :initform (get-universal-time))
   (chat-timestamps :initform (make-hash-table))
   (lock :initform (bt:make-lock))))

(defgeneric rate-limit-acquire (limiter &key chat-id chat-type)
  (:documentation "Block until rate limit allows a request."))

(defgeneric rate-limit-report-429 (limiter retry-after)
  (:documentation "Report a 429 response, adjusting the limiter."))
```

#### Token Bucket Implementation:

```lisp
(defmethod rate-limit-acquire ((limiter rate-limiter) &key chat-id chat-type)
  (with-lock-held (limiter-lock limiter)
    ;; Refill tokens based on elapsed time
    (refill-tokens limiter)
    ;; Check per-chat limit
    (when chat-id
      (wait-for-chat-limit limiter chat-id chat-type))
    ;; Acquire global token
    (loop while (<= (limiter-tokens limiter) 0)
          do (sleep 0.05)
             (refill-tokens limiter))
    (decf (limiter-tokens limiter))
    ;; Record chat timestamp
    (when chat-id
      (setf (gethash chat-id (limiter-chat-timestamps limiter))
            (get-internal-real-time)))))

(defun refill-tokens (limiter)
  (let* ((now (get-universal-time))
         (elapsed (- now (limiter-last-refill limiter)))
         (new-tokens (* elapsed (limiter-requests-per-second limiter))))
    (setf (limiter-tokens limiter)
          (min (limiter-requests-per-second limiter)  ;; Max burst
               (+ (limiter-tokens limiter) new-tokens)))
    (setf (limiter-last-refill limiter) now)))
```

#### Automatic 429 Handling:

```lisp
(defmethod rate-limit-report-429 ((limiter rate-limiter) retry-after)
  (with-lock-held (limiter-lock limiter)
    ;; Drain all tokens
    (setf (limiter-tokens limiter) 0)
    ;; Set a "locked until" timestamp
    (setf (limiter-locked-until limiter)
          (+ (get-universal-time) retry-after))))
```

#### Context Integration:

```lisp
(defclass tg-context ()
  (...
   (rate-limiter :initarg :rate-limiter :reader context-rate-limiter
                 :initform (make-instance 'rate-limiter))))
```

**Telegram's Documented Limits**:
- 30 messages/second to different chats (global)
- 1 message/second to same chat
- 20 messages/minute to same group/channel
- Bulk operations: 30 calls/second

**Acceptance Criteria**:
- Requests are throttled before hitting Telegram
- 429 responses trigger automatic backoff
- Per-chat limits are tracked separately
- Rate limiter is thread-safe
- Tests simulate burst traffic without errors

---

### 4.3 Automatic Retries with Exponential Backoff

**Goal**: Transparently retry failed requests with intelligent backoff.

#### Retry Policy:

```lisp
(defclass retry-policy ()
  ((max-retries :initarg :max-retries :initform 3)
   (base-delay :initarg :base-delay :initform 1.0)    ;; seconds
   (max-delay :initarg :max-delay :initform 60.0)
   (exponential-base :initarg :exponential-base :initform 2.0)
   (jitter :initarg :jitter :initform 0.1)            ;; 10% random jitter
   (retryable-errors :initarg :retryable-errors
                     :initform '(tg-network-error tg-timeout tg-too-many-requests
                                 tg-server-error))))

(defun calculate-delay (policy attempt)
  "Calculate delay for ATTEMPT (0-indexed) with exponential backoff and jitter."
  (let* ((base-delay (* (retry-policy-base-delay policy)
                        (expt (retry-policy-exponential-base policy) attempt)))
         (capped-delay (min base-delay (retry-policy-max-delay policy)))
         (jitter-range (* capped-delay (retry-policy-jitter policy)))
         (jitter (- (random (* 2 jitter-range)) jitter-range)))
    (max 0 (+ capped-delay jitter))))
```

#### Retry Wrapper:

```lisp
(defun with-retry (policy thunk &key on-retry)
  "Execute THUNK with automatic retries according to POLICY.
   ON-RETRY is called with (attempt delay condition) before each retry."
  (let ((attempt 0))
    (loop
      (handler-case
          (return (funcall thunk))
        (tg-error (e)
          (unless (and (< attempt (retry-policy-max-retries policy))
                       (retryable-p policy e))
            (error e))
          (let ((delay (if (typep e 'tg-too-many-requests)
                           (tg-error-retry-after e)  ;; Use server's suggestion
                           (calculate-delay policy attempt))))
            (when on-retry
              (funcall on-retry attempt delay e))
            (sleep delay)
            (incf attempt)))))))

(defun retryable-p (policy condition)
  (some (lambda (type) (typep condition type))
        (retry-policy-retryable-errors policy)))
```

#### Integration with API Layer:

```lisp
(defun api-request (context method &key params files)
  (with-retry (context-retry-policy context)
      (lambda ()
        (rate-limit-acquire (context-rate-limiter context)
                            :chat-id (getf params :|chat_id|))
        (perform-request context method params files))
    :on-retry (lambda (attempt delay condition)
                (log-retry context method attempt delay condition))))
```

**Backoff Schedule Example** (base=1s, exp=2):
| Attempt | Base Delay | With Jitter |
|---------|------------|-------------|
| 1 | 1s | 0.9-1.1s |
| 2 | 2s | 1.8-2.2s |
| 3 | 4s | 3.6-4.4s |
| 4 | 8s | 7.2-8.8s |

**Acceptance Criteria**:
- Transient errors trigger automatic retry
- Permanent errors (400, 401) are not retried
- 429 errors respect `retry-after` header
- Jitter prevents thundering herd
- `max-retries` is honored
- Each retry is logged

---

### 4.4 Metrics and Logging Protocols

**Goal**: Provide hooks for observability without depending on specific libraries.

#### Metrics Protocol (`src/protocols/metrics.lisp`)

```lisp
(defgeneric metrics-increment (backend name &key tags value)
  (:documentation "Increment a counter metric."))

(defgeneric metrics-gauge (backend name value &key tags)
  (:documentation "Set a gauge metric."))

(defgeneric metrics-histogram (backend name value &key tags)
  (:documentation "Record a histogram observation."))

(defgeneric metrics-timing (backend name duration-ms &key tags)
  (:documentation "Record a timing metric in milliseconds."))
```

#### Logging Protocol (`src/protocols/logging.lisp`)

```lisp
(defgeneric log-message (backend level message &key context tags)
  (:documentation "Log a message at LEVEL (:debug :info :warn :error)."))

(defgeneric log-request (backend context method params duration-ms status)
  (:documentation "Log an API request with timing."))

(defgeneric log-error (backend condition &key context)
  (:documentation "Log an error condition."))
```

#### Null Implementation (default):

```lisp
(defclass null-metrics-backend () ())
(defmethod metrics-increment ((b null-metrics-backend) name &key tags value)
  (declare (ignore name tags value)))
;; ... other methods also no-op

(defclass null-logging-backend () ())
(defmethod log-message ((b null-logging-backend) level message &key context tags)
  (declare (ignore level message context tags)))
```

#### Standard Output Logging Backend:

```lisp
(defclass stdout-logging-backend ()
  ((min-level :initarg :min-level :initform :info)))

(defmethod log-message ((backend stdout-logging-backend) level message &key context tags)
  (when (>= (level-priority level) (level-priority (backend-min-level backend)))
    (format t "~&[~a] [~a] ~a~@[ ~s~]~%"
            (format-timestamp (get-universal-time))
            level
            message
            tags)))
```

#### Prometheus Metrics Backend (example):

```lisp
(defclass prometheus-backend ()
  ((registry :initarg :registry)))

(defmethod metrics-increment ((backend prometheus-backend) name &key tags value)
  (prom:counter.inc (get-or-create-counter backend name tags)
                    :value (or value 1)))
```

#### Built-in Metrics:

| Metric | Type | Description |
|--------|------|-------------|
| `tg.requests.total` | Counter | Total API requests |
| `tg.requests.success` | Counter | Successful requests |
| `tg.requests.error` | Counter | Failed requests (by error type) |
| `tg.requests.duration_ms` | Histogram | Request latency |
| `tg.updates.received` | Counter | Updates received |
| `tg.updates.processed` | Counter | Updates processed |
| `tg.updates.errors` | Counter | Handler errors |
| `tg.pool.active` | Gauge | Active connections |
| `tg.pool.idle` | Gauge | Idle connections |
| `tg.pool.waiting` | Gauge | Requests waiting for connection |
| `tg.ratelimit.throttled` | Counter | Requests delayed by rate limiter |

#### Context Integration:

```lisp
(defclass tg-context ()
  (...
   (metrics-backend :initarg :metrics :reader context-metrics
                    :initform (make-instance 'null-metrics-backend))
   (logging-backend :initarg :logging :reader context-logging
                    :initform (make-instance 'stdout-logging-backend))))
```

**Rationale**: Observability is critical for production systems. By defining protocols, users can integrate with any monitoring stack (Prometheus, StatsD, Datadog, Log4CL, syslog, etc.) without library lock-in.

**Acceptance Criteria**:
- All API calls emit timing metrics
- All errors are logged with context
- Null backends have zero overhead
- At least one real logging backend included
- Metrics protocol matches common patterns (Prometheus/StatsD)

---

### 4.5 Graceful Shutdown

**Goal**: Clean shutdown that finishes in-flight requests and doesn't lose updates.

#### Shutdown Protocol:

```lisp
(defgeneric shutdown (component &key timeout)
  (:documentation "Gracefully shut down COMPONENT within TIMEOUT seconds."))

(defmethod shutdown ((context tg-context) &key (timeout 30))
  "Shut down the bot context gracefully."
  (log-message (context-logging context) :info "Initiating shutdown...")
  
  ;; 1. Stop accepting new updates
  (setf (context-shutting-down-p context) t)
  
  ;; 2. Wait for in-flight handlers to complete
  (wait-for-handlers context :timeout timeout)
  
  ;; 3. Close connection pool
  (when (context-pool context)
    (pool-shutdown (context-pool context) :timeout 5))
  
  ;; 4. Flush metrics
  (when (context-metrics context)
    (metrics-flush (context-metrics context)))
  
  (log-message (context-logging context) :info "Shutdown complete."))
```

#### Signal Handling (SBCL example):

```lisp
(defun install-shutdown-handler (context)
  "Install handlers for SIGTERM and SIGINT."
  #+sbcl
  (sb-sys:enable-interrupt
   sb-unix:sigterm
   (lambda (signal info context)
     (declare (ignore signal info context))
     (shutdown context)))
  #+sbcl
  (sb-sys:enable-interrupt
   sb-unix:sigint
   (lambda (signal info context)
     (declare (ignore signal info context))
     (shutdown context))))
```

#### Update Checkpointing:

```lisp
(defclass checkpointing-poller ()
  ((context :initarg :context)
   (last-offset :initform nil :accessor poller-last-offset)
   (checkpoint-file :initarg :checkpoint-file :initform nil)))

(defmethod poll-with-checkpoint ((poller checkpointing-poller) handler)
  "Poll updates with offset persistence for crash recovery."
  ;; Load last offset on startup
  (when (poller-checkpoint-file poller)
    (setf (poller-last-offset poller)
          (load-checkpoint (poller-checkpoint-file poller))))
  
  (poll-updates (poller-context poller)
    (lambda (ctx update)
      ;; Process update
      (funcall handler ctx update)
      ;; Checkpoint after successful processing
      (setf (poller-last-offset poller) (1+ (update-id update)))
      (when (poller-checkpoint-file poller)
        (save-checkpoint (poller-checkpoint-file poller)
                        (poller-last-offset poller))))
    :offset (poller-last-offset poller)))
```

**Acceptance Criteria**:
- Shutdown completes within timeout
- In-flight requests complete before shutdown
- Connection pool is drained
- Updates are not lost on restart (with checkpointing)
- Works with SIGTERM and SIGINT

---

### 4.6 Health Checks

**Goal**: Provide health check endpoints for load balancers and orchestrators.

```lisp
(defun health-check (context)
  "Return health status as plist.
   :status is :healthy, :degraded, or :unhealthy."
  (let ((issues nil))
    ;; Check Telegram connectivity
    (handler-case
        (progn
          (get-me context)
          (push (cons :telegram :ok) issues))
      (tg-error (e)
        (push (cons :telegram (format nil "error: ~a" e)) issues)))
    
    ;; Check connection pool health
    (when-let ((pool (context-pool context)))
      (let ((stats (pool-stats pool)))
        (if (> (getf stats :waiting) 10)
            (push (cons :pool :congested) issues)
            (push (cons :pool :ok) issues))))
    
    ;; Check rate limiter state
    (when-let ((limiter (context-rate-limiter context)))
      (if (limiter-locked-p limiter)
          (push (cons :rate-limit :throttled) issues)
          (push (cons :rate-limit :ok) issues)))
    
    ;; Determine overall status
    (let ((status (cond
                    ((every (lambda (x) (eq (cdr x) :ok)) issues) :healthy)
                    ((some (lambda (x) (member (cdr x) '(:congested :throttled))) issues) :degraded)
                    (t :unhealthy))))
      (list :status status
            :checks (nreverse issues)
            :timestamp (get-universal-time)))))

(defun health-check-handler (context request)
  "HTTP handler for health checks. Returns JSON."
  (let ((health (health-check context)))
    (values (json-encode (context-json context) health)
            (case (getf health :status)
              (:healthy 200)
              (:degraded 200)
              (:unhealthy 503)))))
```

**Acceptance Criteria**:
- Health check returns within 5 seconds
- Returns appropriate HTTP status codes
- Detects Telegram API connectivity issues
- Detects pool exhaustion
- Detects rate limiting state

---

### 4.7 Local Bot API Server Support

**Goal**: Support Telegram's local Bot API server for higher limits.

Telegram offers a [local Bot API server](https://core.telegram.org/bots/api#using-a-local-bot-api-server) that removes many limits:
- 2000 MB file upload (vs 50 MB)
- No limits on file downloads
- Webhook without HTTPS
- Custom `api_id` for MTProto

```lisp
(defun make-local-context (&key token 
                                local-server-url
                                (http-backend (make-instance 'dexador-backend))
                                &allow-other-keys)
  "Create a context configured for a local Bot API server."
  (make-context :token token
                :api-url local-server-url  ;; e.g., "http://localhost:8081"
                :http-backend http-backend))

;; Local server management
(defun log-out (context)
  "Log out from the cloud Bot API server before switching to local.
   Required before running a local server."
  (api-request context "logOut"))

(defun close-bot (context)
  "Close the bot instance before moving between local servers."
  (api-request context "close"))
```

**Acceptance Criteria**:
- Context accepts custom `api-url`
- `log-out` and `close` methods work
- File uploads > 50MB work with local server
- Documentation explains local server setup

---

### 4.8 Documentation

**Goal**: Comprehensive documentation for all audiences.

#### Documentation Structure:

```
docs/
├── README.md              # Quick start guide
├── installation.md        # Installation instructions
├── getting-started.md     # Tutorial: first bot
├── concepts/
│   ├── architecture.md    # System architecture
│   ├── backends.md        # How to swap backends
│   ├── error-handling.md  # Condition system guide
│   └── concurrency.md     # Threading model
├── guides/
│   ├── echo-bot.md        # Simple echo bot
│   ├── command-bot.md     # Bot with commands
│   ├── inline-bot.md      # Inline mode bot
│   ├── payment-bot.md     # Payments integration
│   ├── webhook.md         # Webhook deployment
│   └── production.md      # Production checklist
├── api/
│   ├── methods.md         # All API methods
│   ├── types.md           # All types
│   └── conditions.md      # All conditions
├── deployment/
│   ├── docker.md          # Docker deployment
│   ├── systemd.md         # Systemd service
│   ├── kubernetes.md      # K8s deployment
│   └── monitoring.md      # Prometheus/Grafana setup
└── contributing.md        # How to contribute
```

#### Docstring Requirements:

Every exported symbol must have:
- Description of purpose
- All parameters documented
- Return value documented
- Example usage
- Cross-references to related functions

```lisp
(defun send-message (context chat-id text &key parse-mode
                                               disable-notification
                                               reply-to-message-id
                                               reply-markup)
  "Send a text message to a chat.

CONTEXT is a TG-CONTEXT object.
CHAT-ID is an integer chat ID or @username string.
TEXT is the message text (1-4096 characters).

Keyword arguments:
  PARSE-MODE - Text formatting: :markdown, :markdown-v2, :html, or NIL
  DISABLE-NOTIFICATION - If T, sends silently
  REPLY-TO-MESSAGE-ID - Integer ID of message to reply to
  REPLY-MARKUP - Keyboard markup (see MAKE-INLINE-KEYBOARD)

Returns the sent MESSAGE object.

Signals TG-BAD-REQUEST if the chat doesn't exist or text is too long.
Signals TG-TOO-MANY-REQUESTS if rate limited (automatically retried).

Example:
  (send-message ctx 12345 \"Hello, world!\")
  (send-message ctx \"@channel\" \"*Bold text*\" :parse-mode :markdown)

See also: REPLY, FORWARD-MESSAGE, EDIT-MESSAGE-TEXT"
  ...)
```

#### Auto-generated Reference:

```lisp
;; Generate API reference from docstrings
(defun generate-api-docs (packages output-dir)
  (dolist (pkg packages)
    (do-external-symbols (sym pkg)
      (when (fboundp sym)
        (write-function-doc sym output-dir))
      (when (find-class sym nil)
        (write-class-doc sym output-dir)))))
```

**Acceptance Criteria**:
- README has 5-minute quickstart
- Every exported symbol has docstring
- At least 3 tutorial guides
- API reference is auto-generated
- Production deployment guide exists
- Docker example works out of the box

---

## CI/CD and Quality Assurance

### Continuous Integration (GitHub Actions)

**File**: `.github/workflows/ci.yml`

```yaml
name: CI

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main]

jobs:
  test:
    strategy:
      matrix:
        lisp: [sbcl, ccl, ecl]
        os: [ubuntu-latest, macos-latest]
    runs-on: ${{ matrix.os }}
    
    steps:
      - uses: actions/checkout@v4
      
      - name: Install Roswell
        run: |
          curl -L https://raw.githubusercontent.com/roswell/roswell/master/scripts/install-for-ci.sh | sh
          ros install ${{ matrix.lisp }}
      
      - name: Install dependencies
        run: ros install ci-utils
      
      - name: Run tests
        run: |
          ros -s fiveam -e '(ql:quickload :tg/tests)' \
              -e '(setf fiveam:*on-failure* :debug)' \
              -e '(asdf:test-system :tg)'
      
      - name: Check for warnings
        run: |
          ros -e '(handler-bind ((warning #'\''error)) (ql:quickload :tg))'

  coverage:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      
      - name: Install SBCL and coverage tools
        run: |
          curl -L https://raw.githubusercontent.com/roswell/roswell/master/scripts/install-for-ci.sh | sh
          ros install sbcl
      
      - name: Generate coverage report
        run: |
          ros -e '(ql:quickload :sb-cover)' \
              -e '(declaim (optimize sb-cover:store-coverage-data))' \
              -e '(ql:quickload :tg/tests)' \
              -e '(asdf:test-system :tg)' \
              -e '(sb-cover:report "coverage/")'
      
      - name: Upload coverage
        uses: codecov/codecov-action@v3

  lint:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      
      - name: Check formatting
        run: |
          ros install sblint
          ros -e '(ql:quickload :sblint)' \
              -e '(sblint:run-sblint "src/")'
```

### Test Coverage Targets

| Component | Target | Rationale |
|-----------|--------|-----------|
| Core types | 90%+ | Critical for correctness |
| API methods | 80%+ | Mocked, but need coverage |
| Condition handling | 95%+ | Error paths must work |
| Backends | 70%+ | Integration-like tests |
| Overall | **80%+** | Industry standard |

### Release Process

**For Foundation Libraries** (Phase 0):
1. Each library has its own repo
2. Semantic versioning (1.0.0, 1.1.0, 2.0.0)
3. Register with Ultralisp for immediate availability
4. Submit to Quicklisp after stabilization

**For TG Library**:
```
1. Version bump in tg.asd
2. Update CHANGELOG.md
3. Create GitHub Release with tag
4. Ultralisp picks up automatically
5. (Optional) PR to Quicklisp dist
```

### Pre-commit Hooks

**File**: `.pre-commit-config.yaml`

```yaml
repos:
  - repo: local
    hooks:
      - id: lisp-check
        name: Check Lisp syntax
        entry: ros -e '(handler-bind ((error (lambda (e) (format t "~a~%" e) (uiop:quit 1)))) (ql:quickload :tg))'
        language: system
        files: '\.lisp$'
      
      - id: run-tests
        name: Run tests
        entry: ros -e '(asdf:test-system :tg)'
        language: system
        pass_filenames: false
```

---

## Implementation Order (Updated)

### Phase 0: Foundation Libraries (Prerequisites)

```
0.1 cl-retry        → 0 deps, pure CL
      ↓
0.2 cl-rate-limit   → bt
      ↓
0.3 cl-connection-pool → bt
      ↓
0.4 cl-observability → 0 deps (protocols)
      ↓
0.5 cl-graceful     → bt + signals
```

### Phase 1: TG Foundation

```
1.1 Project Structure
      ↓
1.2 Backend Protocols
      ↓
1.3 Default Backends
      ↓
1.4 Context Object
      ↓
1.5 Core Types (hand-written subset)
      ↓
1.6 Condition System
      ↓
1.7 API Request Layer
      ↓
1.8 Basic API Methods
      ↓
1.9 Update Polling
      ↓
1.10 Testing Infrastructure
```

### Phase 2-4: Continue after Phase 1 works

---

## Success Metrics

### After Phase 0:

Each foundation library is independently usable:

```lisp
;; cl-retry
(ql:quickload :cl-retry)
(cl-retry:with-retry (:max-attempts 3)
  (unreliable-operation))

;; cl-rate-limit
(ql:quickload :cl-rate-limit)
(defvar *limiter* (cl-rate-limit:make-limiter :rate 10))
(cl-rate-limit:with-rate-limit (*limiter*)
  (make-api-call))
```

### After Phase 1:

A working echo bot:

```lisp
(ql:quickload :tg)

(defvar *ctx* (telegram:make-context :token "YOUR_BOT_TOKEN"))

;; Verify connection
(telegram:get-me *ctx*)
;; => #<USER Telegram Bot @your_bot>

;; Echo bot
(telegram:poll-updates *ctx*
  (lambda (ctx update)
    (when-let ((msg (update-message update)))
      (when (message-text msg)
        (telegram:reply ctx msg (message-text msg))))))
```

### After Phase 4:

Production-ready bot with observability:

```lisp
(defvar *ctx*
  (telegram:make-context
    :token "TOKEN"
    :metrics (make-instance 'prometheus-backend :port 9090)
    :logging (make-instance 'json-logger :output *standard-output*)
    :rate-limiter (make-instance 'rate-limiter :rate 30)
    :retry-policy (make-policy :max-attempts 5)))

;; Health check endpoint available
;; Metrics exported at :9090/metrics
;; Graceful shutdown on SIGTERM
```

