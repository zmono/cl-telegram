# API Methods Reference

Complete reference of all exported API methods.

## Context Management

### make-context

```lisp
(tg.api:make-context &key token api-url http-backend json-backend thread-backend timeout)
```

Create a basic bot context.

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `token` | string | required | Bot API token |
| `api-url` | string | `"https://api.telegram.org"` | API base URL |
| `http-backend` | object | dexador | HTTP backend |
| `json-backend` | object | jonathan | JSON backend |
| `timeout` | integer | 30 | Request timeout seconds |

### make-production-context

```lisp
(tg.api:make-production-context &key token api-url rate-limit retry-attempts
                                      retry-base-delay metrics-backend logger-backend
                                      enable-shutdown timeout)
```

Create a production context with rate limiting, retries, and observability.

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `rate-limit` | integer | 30 | Requests per second |
| `retry-attempts` | integer | 3 | Max retry attempts |
| `retry-base-delay` | float | 1.0 | Base delay for backoff |
| `metrics-backend` | object | null-metrics | Metrics collector |
| `logger-backend` | object | stdout-logger | Log output |
| `enable-shutdown` | boolean | t | Enable shutdown coordination |

### make-local-context

```lisp
(tg.api:make-local-context token &key (url "http://localhost:8081"))
```

Create a context for local Bot API server.

## Core Methods

### get-me

```lisp
(tg.api:get-me context) → user
```

Get bot information. Returns a `user` object.

```lisp
(tg.api:get-me *ctx*)
;; => #<USER TestBot @test_bot (bot)>
```

### api-request

```lisp
(tg.api:api-request context method &key params) → result
```

Low-level API call. Returns parsed JSON response.

```lisp
(tg.api:api-request *ctx* "getChat" 
  :params '(("chat_id" . 123456)))
```

## Message Methods

### send-message

```lisp
(tg.api:send-message context chat-id text 
                     &key parse-mode disable-notification reply-to-message-id)
  → message
```

Send a text message.

| Parameter | Type | Description |
|-----------|------|-------------|
| `chat-id` | integer/string | Target chat ID or @username |
| `text` | string | Message text (1-4096 chars) |
| `parse-mode` | keyword | `:markdown`, `:markdown-v2`, `:html` |
| `disable-notification` | boolean | Send silently |
| `reply-to-message-id` | integer | Message to reply to |

```lisp
(tg.api:send-message *ctx* 123456 "*Bold* and _italic_" 
  :parse-mode :markdown)
```

### reply

```lisp
(tg.api:reply context message text &key parse-mode disable-notification) → message
```

Reply to a message. Convenience wrapper for `send-message`.

```lisp
(tg.api:reply ctx msg "Got it!")
```

### send-photo

```lisp
(tg.api:send-photo context chat-id photo 
                   &key caption parse-mode disable-notification
                        reply-to-message-id reply-markup)
  → message
```

Send a photo. `photo` can be a file ID, URL, or pathname.

### send-document

```lisp
(tg.api:send-document context chat-id document 
                      &key caption parse-mode disable-notification reply-to-message-id)
  → message
```

### send-audio

```lisp
(tg.api:send-audio context chat-id audio 
                   &key caption performer title duration 
                        disable-notification reply-to-message-id)
  → message
```

### send-video

```lisp
(tg.api:send-video context chat-id video 
                   &key caption duration width height
                        disable-notification reply-to-message-id)
  → message
```

### send-voice

```lisp
(tg.api:send-voice context chat-id voice 
                   &key caption duration disable-notification reply-to-message-id)
  → message
```

### send-animation

```lisp
(tg.api:send-animation context chat-id animation 
                       &key caption parse-mode duration width height
                            disable-notification reply-to-message-id)
  → message
```

### send-video-note

```lisp
(tg.api:send-video-note context chat-id video-note 
                        &key duration length disable-notification reply-to-message-id)
  → message
```

### send-sticker

```lisp
(tg.api:send-sticker context chat-id sticker 
                     &key emoji disable-notification reply-to-message-id reply-markup)
  → message
```

### send-location

```lisp
(tg.api:send-location context chat-id latitude longitude 
                      &key live-period disable-notification reply-to-message-id)
  → message
```

### send-venue

```lisp
(tg.api:send-venue context chat-id latitude longitude title address 
                   &key foursquare-id foursquare-type 
                        disable-notification reply-to-message-id)
  → message
```

### send-contact

```lisp
(tg.api:send-contact context chat-id phone-number first-name 
                     &key last-name vcard disable-notification reply-to-message-id)
  → message
```

### send-poll

```lisp
(tg.api:send-poll context chat-id question options 
                  &key is-anonymous type allows-multiple-answers
                       correct-option-id explanation open-period close-date
                       disable-notification reply-to-message-id)
  → message
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `options` | list | 2-10 answer strings |
| `type` | string | `"regular"` or `"quiz"` |
| `correct-option-id` | integer | For quiz: 0-based correct answer |

### send-dice

```lisp
(tg.api:send-dice context chat-id 
                  &key emoji disable-notification reply-to-message-id)
  → message
```

`emoji`: One of "🎲", "🎯", "🏀", "⚽", "🎳", "🎰"

### send-media-group

```lisp
(tg.api:send-media-group context chat-id media 
                         &key disable-notification reply-to-message-id)
  → list of messages
```

Send 2-10 photos/videos as an album. Use `make-input-media-photo` and `make-input-media-video`.

## Message Editing

### edit-message-text

```lisp
(tg.api:edit-message-text context text 
                          &key chat-id message-id inline-message-id
                               parse-mode disable-web-page-preview reply-markup)
  → message or t
```

### edit-message-caption

```lisp
(tg.api:edit-message-caption context 
                             &key chat-id message-id inline-message-id
                                  caption parse-mode reply-markup)
  → message or t
```

### edit-message-media

```lisp
(tg.api:edit-message-media context media 
                           &key chat-id message-id inline-message-id reply-markup)
  → message or t
```

### edit-message-reply-markup

```lisp
(tg.api:edit-message-reply-markup context 
                                  &key chat-id message-id inline-message-id reply-markup)
  → message or t
```

### delete-message

```lisp
(tg.api:delete-message context chat-id message-id) → t
```

### forward-message

```lisp
(tg.api:forward-message context chat-id from-chat-id message-id 
                        &key disable-notification)
  → message
```

### copy-message

```lisp
(tg.api:copy-message context chat-id from-chat-id message-id 
                     &key caption parse-mode disable-notification reply-to-message-id)
  → message-id
```

## Keyboard Builders

### make-inline-keyboard

```lisp
(tg.api:make-inline-keyboard &rest rows) → keyboard-markup
```

Each row is a list of buttons from `make-inline-button`.

### make-inline-button

```lisp
(tg.api:make-inline-button text 
                           &key url callback-data 
                                switch-inline-query switch-inline-query-current-chat)
  → button
```

### make-callback-button

```lisp
(tg.api:make-callback-button text data) → button
```

Shorthand for callback button.

### make-url-button

```lisp
(tg.api:make-url-button text url) → button
```

Shorthand for URL button.

### make-reply-keyboard

```lisp
(tg.api:make-reply-keyboard rows 
                            &key resize one-time selective placeholder)
  → keyboard-markup
```

### remove-keyboard

```lisp
(tg.api:remove-keyboard &key selective) → markup
```

### force-reply

```lisp
(tg.api:force-reply &key selective placeholder) → markup
```

## Callback Queries

### answer-callback-query

```lisp
(tg.api:answer-callback-query context callback-query-id 
                              &key text show-alert url cache-time)
  → t
```

### parse-callback-data

```lisp
(tg.api:parse-callback-data data &key (separator ":")) → list
```

Parse `"action:arg1:arg2"` into `("action" "arg1" "arg2")`.

### make-callback-data

```lisp
(tg.api:make-callback-data &rest parts) → string
```

Build callback data: `(make-callback-data "vote" "yes")` → `"vote:yes"`.

## Inline Mode

### answer-inline-query

```lisp
(tg.api:answer-inline-query context inline-query-id results 
                            &key cache-time is-personal next-offset
                                 switch-pm-text switch-pm-parameter)
  → t
```

### Inline Result Builders

All return alist structures for use with `answer-inline-query`:

- `make-inline-result-article`
- `make-inline-result-photo`
- `make-inline-result-gif`
- `make-inline-result-mpeg4-gif`
- `make-inline-result-video`
- `make-inline-result-audio`
- `make-inline-result-voice`
- `make-inline-result-document`
- `make-inline-result-location`
- `make-inline-result-venue`
- `make-inline-result-contact`

### Input Message Content

- `make-input-text-message-content`
- `make-input-location-message-content`

## Updates

### get-updates

```lisp
(tg.api:get-updates context &key offset limit timeout allowed-updates) → list
```

### poll-updates

```lisp
(tg.api:poll-updates context handler &key timeout) → nil
```

Continuously poll for updates. `handler` receives `(ctx update)`.

### poll-updates-production

```lisp
(tg.api:poll-updates-production context handler &key timeout) → nil
```

Poll with metrics and logging from production context.

## Webhooks

### set-webhook

```lisp
(tg.api:set-webhook context url 
                    &key certificate max-connections allowed-updates
                         ip-address drop-pending-updates secret-token)
  → t
```

### delete-webhook

```lisp
(tg.api:delete-webhook context &key drop-pending-updates) → t
```

### webhook-handler

```lisp
(tg.api:webhook-handler context handler &key secret-token) → clack-handler
```

## Health & Shutdown

### health-check

```lisp
(tg.api:health-check context) → plist
```

Returns `(:status :healthy/:degraded/:unhealthy :checks (...) :timestamp ...)`.

### shutdown-context

```lisp
(tg.api:shutdown-context context &key timeout) → t
```

### install-shutdown-handler

```lisp
(tg.api:install-shutdown-handler context) → t
```

Install SIGTERM/SIGINT handlers (SBCL only).

### run-production-bot

```lisp
(tg.api:run-production-bot context handler &key checkpoint-file timeout) → nil
```

## Local Server

### log-out-bot

```lisp
(tg.api:log-out-bot context) → t
```

Log out from cloud API before switching to local server.

### close-bot

```lisp
(tg.api:close-bot context) → t
```

Close bot instance to release token lock.
