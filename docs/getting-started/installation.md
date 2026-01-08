# Installation

## Requirements

- SBCL 2.0+ (recommended), CCL, or ECL
- Quicklisp
- An active internet connection for API calls

## Quick Start

```lisp
;; Load via Quicklisp (after registering)
(ql:quickload :tg)

;; Or load directly from source
(push #p"/path/to/tg/" asdf:*central-registry*)
(asdf:load-system :tg)
```

## Dependencies

TG pulls in these libraries automatically:

| Library | Purpose |
|---------|---------|
| `dexador` | HTTP client |
| `jonathan` | JSON encoding/decoding |
| `bordeaux-threads` | Threading primitives |
| `alexandria` | Common utilities |

For production features, additional foundation libraries are included:

| Library | Purpose |
|---------|---------|
| `cl-retry` | Exponential backoff retries |
| `cl-rate-limit` | Token bucket rate limiting |
| `cl-observability` | Metrics and logging protocols |
| `cl-graceful` | Graceful shutdown coordination |

## Project Structure

```
tg/
├── src/
│   ├── packages.lisp      # Package definitions
│   ├── protocols/         # Backend protocols
│   ├── backends/          # Default implementations
│   ├── types/             # CLOS type definitions
│   ├── conditions/        # Error hierarchy
│   └── api/               # API methods
├── libs/                  # Foundation libraries
└── tests/                 # Test suite
```

## Verifying Installation

```lisp
(ql:quickload :tg)

;; Create a context (no network call yet)
(defvar *ctx* (tg.api:make-context :token "YOUR_BOT_TOKEN"))

;; Test API connectivity
(tg.api:get-me *ctx*)
;; => #<USER MyBot @my_bot (bot)>
```

If `get-me` returns your bot's user object, the installation is complete.

## Getting a Bot Token

1. Message [@BotFather](https://t.me/BotFather) on Telegram
2. Send `/newbot` and follow the prompts
3. Copy the token (format: `123456789:ABCdefGHIjklMNOpqrsTUVwxyz`)

Store the token securely. Never commit it to version control.

```lisp
;; Load from environment variable
(defvar *token* (uiop:getenv "TELEGRAM_BOT_TOKEN"))

(defvar *ctx* (tg.api:make-context :token *token*))
```

## Next Steps

- [Basic Bot](basic-bot.md) - Build a command-driven bot
- [Middleware](middleware.md) - Add logging, rate limiting, error handling
- [Production](production.md) - Deploy with health checks and graceful shutdown
