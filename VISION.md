# telegram: A Telegram API Library for Common Lisp

> *"The best code is the code that lets humans express intent, not implementation."*

## The Vision

**TG** aims to be the definitive Telegram Bot API library for Common Lisp—not merely a binding, but a *native* Common Lisp experience that feels as natural as writing in the language itself.

We envision a library where:

- **Bots are actors**, not callback spaghetti
- **Updates flow as streams**, not polling loops  
- **Errors are conditions**, not cryptic JSON responses
- **Types are rich**, not stringly-typed maps
- **The REPL is home**, not an afterthought

---

## Core Principles

### 1. Abstraction-First Architecture

No code in this library should depend directly on any external library. All dependencies go through our own abstraction layers:

```lisp
;; Define protocols (generic functions) for all external capabilities
(defgeneric http-request (backend method url &key headers body timeout))
(defgeneric json-encode (backend object))
(defgeneric json-decode (backend string))
(defgeneric spawn-thread (backend name function))
```

Then provide implementations:

```lisp
;; Default implementation using Dexador
(defmethod http-request ((backend dexador-backend) method url &key headers body timeout)
  (dex:request url :method method :headers headers :content body :read-timeout timeout))

;; Alternative implementation using Drakma
(defmethod http-request ((backend drakma-backend) method url &key headers body timeout)
  (drakma:http-request url :method method :additional-headers headers :content body))
```

This architecture provides:

- **Swappable backends**: Change HTTP client without touching bot logic
- **Testability**: Mock any layer for unit tests
- **Future-proofing**: New libraries emerge, old ones die—we adapt
- **Portability**: Different Lisp implementations may need different backends

The library ships with sensible defaults, but users can inject their own implementations.

### 2. Lisp-Native, Not API-Faithful

The Telegram API speaks JSON over HTTP. We don't.

We translate the imperative, request-response model into idiomatic Lisp patterns:

```lisp
;; Not this (raw API translation)
(send-message :chat-id 12345 :text "Hello" :parse-mode "Markdown")

;; But this (rich, typed, Lispy)
(send (make-message :to chat :text (markdown "Hello, *world*!")))
```

Method names, parameter orders, and return types will diverge from the official API where it makes the library more pleasant to use. A separate "raw" layer can exist for those who need exact API parity.

### 2. Condition System Over Exceptions

Telegram's API can fail in many ways: rate limits, invalid tokens, network issues, malformed requests. Each of these deserves a restartable condition:

```lisp
(handler-bind
    ((rate-limit-exceeded 
      (lambda (c)
        (sleep (retry-after c))
        (invoke-restart 'retry))))
  (send-bulk-messages messages))
```

### 3. REPL-Driven Development

Building a bot should feel like sculpting, not compiling:

```lisp
;; Connect to your bot in the REPL
CL-USER> (defvar *bot* (make-bot :token "..."))

;; Inspect incoming updates live
CL-USER> (next-update *bot*)
#<UPDATE :message #<MESSAGE :from "Alice" :text "Hello!">>

;; Respond interactively
CL-USER> (reply * "Hi Alice!")
```

Hot-reloading handlers, inspecting state, and debugging live bots—this is the Lisp way.

### 4. Actors and Concurrency

Modern bots handle many conversations simultaneously. We embrace the actor model:

```lisp
(define-bot-actor conversation-handler ()
  (:on-message (msg)
    (case (state self)
      (:awaiting-name
       (setf (user-name self) (text msg))
       (reply msg "Nice to meet you! How old are you?")
       (transition :awaiting-age))
      (:awaiting-age
       (setf (user-age self) (parse-integer (text msg)))
       (reply msg (format nil "Got it, ~a (~a years old)!" 
                          (user-name self) (user-age self)))
       (transition :complete)))))
```

Each conversation gets its own actor. State is encapsulated. Crashes are isolated.

### 5. Streaming Updates

Updates arrive as a lazy, infinite sequence:

```lisp
(dolist (update (updates *bot*))
  (when (command-p update "/start")
    (handle-start update)))
```

Under the hood: long-polling, webhooks, or WebSockets—transparent to the user.

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                      User-Facing API                        │
│  (send, reply, forward, edit, delete, answer-callback, ...) │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                    Actor / Handler Layer                    │
│  (bot actors, conversation state machines, middleware)      │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                      Type System Layer                      │
│  (Message, User, Chat, Update, InlineQuery, ...)            │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                    Transport Layer                          │
│  (API client, rate limiting, retries, connection pooling)   │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                  Backend Abstractions                       │
│  (HTTP protocol, JSON protocol, Threading protocol, ...)    │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                  Pluggable Implementations                  │
│  (Dexador/Drakma, Jonathan/Shasht, BT/Lparallel, ...)       │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
                    ┌─────────────────┐
                    │  Telegram API   │
                    └─────────────────┘
```

### Backend Protocols

| Protocol | Purpose | Default Implementation |
|----------|---------|------------------------|
| `http-backend` | HTTP requests | Dexador |
| `json-backend` | JSON encode/decode | Jonathan |
| `thread-backend` | Thread spawning | Bordeaux-Threads |
| `queue-backend` | Message queues | Native CL |
| `timer-backend` | Scheduling | Trivial-timers |
| `websocket-backend` | WebSocket connections | Websocket-driver |
| `crypto-backend` | Encryption (Passport) | Ironclad |

---

## Type System

Every Telegram entity becomes a proper CLOS class with:

- **Slot accessors** for all fields
- **Print-object** methods for readable REPL output
- **Type predicates** (`message-p`, `user-p`, etc.)
- **Constructors** that validate at creation time

```lisp
(defclass message ()
  ((id :reader message-id :type integer)
   (from :reader message-from :type (or user null))
   (chat :reader message-chat :type chat)
   (date :reader message-date :type timestamp)
   (text :reader message-text :type (or string null))
   ...))
```

Optional fields are truly optional—no sentinel values, no fake nulls.

---

## Media and Files

Telegram's file handling is complex: file IDs, URLs, local paths, byte vectors. We unify:

```lisp
;; All of these work
(send-photo chat (path #p"~/photo.jpg"))
(send-photo chat (url "https://example.com/photo.jpg"))
(send-photo chat (file-id "AgACAgIAAxk..."))
(send-photo chat (bytes photo-bytes :filename "photo.jpg"))
```

Uploads are streamed, not buffered. Large files don't blow up memory.

---

## Inline Mode and Callbacks

First-class support for Telegram's interactive features:

```lisp
(define-inline-handler (query)
  (let ((results (search-database (inline-query-text query))))
    (answer-inline query
      (mapcar #'result->inline-article results))))

(define-callback-handler (callback)
  (case (parse-callback-data callback)
    (:confirm (process-confirmation callback))
    (:cancel  (cancel-operation callback))))
```

---

## Webhooks

Production bots use webhooks. We make it trivial:

```lisp
(start-webhook-server *bot*
  :host "0.0.0.0"
  :port 8443
  :certificate #p"/path/to/cert.pem"
  :handler #'process-update)
```

Integrates with Hunchentoot, Woo, or any other server.

---

## Testing

Bots should be testable without hitting Telegram's servers:

```lisp
(with-mock-telegram ()
  (simulate-message *bot* :text "/start")
  (assert-sent (lambda (msg)
                 (search "Welcome" (message-text msg)))))
```

Mock the transport, test the logic.

---

## Roadmap

### Phase 1: Foundation
- [ ] Backend protocol definitions (HTTP, JSON, Threading)
- [ ] Default backend implementations (Dexador, Jonathan, BT)
- [ ] Core type definitions (Message, User, Chat, Update)
- [ ] Basic API methods (getMe, sendMessage, getUpdates)
- [ ] Condition system for API errors

### Phase 2: Rich API
- [ ] All Bot API methods
- [ ] File upload/download
- [ ] Inline mode
- [ ] Callback queries
- [ ] Reply keyboards and inline keyboards

### Phase 3: Ergonomics
- [ ] Actor model for conversations
- [ ] State machine DSL
- [ ] Middleware system
- [ ] Command parsing utilities
- [ ] Webhook server integration

### Phase 4: Production
- [ ] Connection pooling
- [ ] Rate limit handling
- [ ] Automatic retries with exponential backoff
- [ ] Metrics and logging hooks
- [ ] Documentation and examples

### Phase 5: Beyond
- [ ] Telegram Login Widget support
- [ ] Payments API
- [ ] Passport API
- [ ] MTProto client (user accounts, not just bots)

---

## Non-Goals

- **100% API parity with ugly names**: We'll rename things to be Lispy.
- **Hard dependency on specific libraries**: All external libs go through abstractions.
- **Supporting ancient Lisps**: SBCL, CCL, ECL. Modern implementations only.
- **Being everything to everyone**: Bots first. MTProto later, maybe.

---

## Inspiration

- **Telebot** (Python): Simple, popular, but dynamically typed chaos
- **Teloxide** (Rust): Beautiful, typed, but Rust's verbosity
- **cl-telegram-bot**: Exists, but minimal and unmaintained
- **Erlang/OTP**: The actor model done right

We take the best ideas and make them feel like Common Lisp.

---

## Name

**TG** — short, memorable, obvious.

The package will be `tg`, methods like `telegram:send`, `telegram:reply`.

---

## Contributing

This is a vision document. The code doesn't exist yet.

If you want to help build it:

1. Discuss the design in Issues
2. Pick a Phase 1 task
3. Write code, write tests, write docs
4. Submit a PR

Let's build something beautiful.

---

*"Programs must be written for people to read, and only incidentally for machines to execute."*  
— Harold Abelson, Structure and Interpretation of Computer Programs
