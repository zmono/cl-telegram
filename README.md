# TG - Modern Telegram Bot API for Common Lisp

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Lisp](https://img.shields.io/badge/Lisp-SBCL%20%7C%20CCL-green.svg)]()

A powerful, idiomatic Telegram Bot API library for Common Lisp with:

- **Protocol-based backends** - Swap HTTP/JSON libraries without code changes
- **Rich type system** - CLOS classes with REPL-friendly printing
- **Command routing** - `defcommand` macro for clean bot structure
- **Stateful conversations** - Multi-step dialogs with `defstate`
- **Production features** - Rate limiting, retries, metrics, graceful shutdown
- **Both polling and webhooks** - Choose what fits your deployment

## Quick Start

```lisp
(ql:quickload :tg)

;; Create context
(defvar *ctx* (telegram:make-context :token "YOUR_BOT_TOKEN"))

;; Test connection
(telegram:get-me *ctx*)
;; => #<USER MyBot @my_bot (bot)>

;; Send a message
(telegram:send-message *ctx* CHAT-ID "Hello from Common Lisp!")
```

## Echo Bot (Polling)

```lisp
(defvar *ctx* (telegram:make-context :token "YOUR_TOKEN"))

(telegram:poll-updates *ctx*
  (lambda (ctx update)
    (when-let ((msg (telegram:update-message update)))
      (when (telegram:message-text msg)
        (telegram:reply ctx msg (telegram:message-text msg))))))
```

## Command Bot

```lisp
(let ((router (tg.api:make-router)))
  ;; Register commands
  (tg.api:defcommand router "start" (ctx msg args)
    (telegram:reply ctx msg "Welcome! I'm an echo bot. Send me anything!"))
  
  (tg.api:defcommand router "help" (ctx msg args)
    (telegram:reply ctx msg "/start - Start the bot
/echo <text> - Echo your text
/dice - Roll a dice"))
  
  (tg.api:defcommand router "echo" (ctx msg args)
    (telegram:reply ctx msg (format nil "~{~a~^ ~}" args)))
  
  (tg.api:defcommand router "dice" (ctx msg args)
    (tg.api:send-dice ctx (telegram:chat-id (telegram:message-chat msg))))
  
  ;; Run
  (tg.api:run-bot *ctx* router))
```

## Inline Keyboards

```lisp
(telegram:send-message ctx chat-id "Choose an option:"
  :reply-markup 
    (tg.api:make-inline-keyboard
      (list (tg.api:make-callback-button "✅ Yes" "yes")
            (tg.api:make-callback-button "❌ No" "no"))
      (list (tg.api:make-url-button "📖 Docs" "https://docs.example.com"))))

;; Handle callbacks
(tg.api:answer-callback-query ctx callback-id :text "You clicked Yes!")
```

## Multi-Step Conversations

```lisp
(let ((manager (tg.api:make-conversation-manager)))
  ;; Define states
  (tg.api:defstate manager :ask-name (ctx conv msg)
    (telegram:send-message ctx (tg.api:conversation-chat-id conv)
                     "What's your name?")
    :awaiting-name)
  
  (tg.api:defstate manager :awaiting-name (ctx conv msg)
    (setf (tg.api:conv-get conv "name") (telegram:message-text msg))
    (telegram:send-message ctx (tg.api:conversation-chat-id conv)
                     (format nil "Nice to meet you, ~a! How old are you?"
                             (telegram:message-text msg)))
    :awaiting-age)
  
  (tg.api:defstate manager :awaiting-age (ctx conv msg)
    (telegram:send-message ctx (tg.api:conversation-chat-id conv)
                     (format nil "Got it! ~a, age ~a."
                             (tg.api:conv-get conv "name")
                             (telegram:message-text msg)))
    nil)) ; End conversation
```

## Production Context

```lisp
(tg.api:make-enhanced-context
  :token "YOUR_TOKEN"
  :rate-limit 30           ; Requests per second
  :retry-attempts 3        ; Auto-retry failed requests
  :metrics-backend (make-instance 'cl-observability:simple-metrics)
  :logger-backend (make-instance 'cl-observability:stdout-logger 
                                  :min-level :info))
```

## Webhooks

```lisp
;; Configure webhook
(tg.api:set-webhook ctx "https://your-domain.com/webhook"
                    :secret-token "your-secret")

;; Create Clack app
(let ((handler (tg.api:make-webhook-router-handler ctx router 
                 :secret-token "your-secret")))
  (clack:clackup (tg.api:make-webhook-app handler) :port 8443))
```

## Media & Files

```lisp
;; Send photo
(tg.api:send-photo ctx chat-id "https://example.com/photo.jpg"
                   :caption "Check this out!")

;; Send document
(tg.api:send-document ctx chat-id #p"/path/to/file.pdf")

;; Download file
(let ((file (tg.api:get-file ctx file-id)))
  (tg.api:download-file ctx file #p"/path/to/save.jpg"))
```

## API Coverage

| Category | Methods |
|----------|---------|
| Messages | send-message, reply, forward-message, copy-message, delete-message |
| Editing | edit-message-text, edit-message-caption, edit-message-reply-markup |
| Media | send-photo, send-document, send-audio, send-video, send-voice |
| Location | send-location, send-venue, send-contact |
| Polls | send-poll, send-dice |
| Chat | get-chat, ban/unban/promote-chat-member, set-chat-title |
| Keyboards | make-inline-keyboard, make-reply-keyboard, answer-callback-query |
| Inline | answer-inline-query, make-inline-result-* |
| Updates | get-updates, poll-updates, set-webhook |
| Bot | get-me, set-my-commands |

## Foundation Libraries

TG includes 5 standalone, reusable libraries:

| Library | Purpose |
|---------|---------|
| **cl-retry** | Exponential backoff with jitter |
| **cl-rate-limit** | Token bucket rate limiting |
| **cl-connection-pool** | Generic resource pooling |
| **cl-observability** | Metrics and logging protocols |
| **cl-graceful** | Coordinated shutdown |

## Installation

```lisp
;; Add to ASDF central registry
(push "/path/to/tg/" asdf:*central-registry*)

;; Load
(ql:quickload :tg)
```

## Requirements

- SBCL, CCL, or ECL
- Quicklisp
- Dependencies: bordeaux-threads, dexador, jonathan

## License

MIT License - see [LICENSE](LICENSE) for details.
