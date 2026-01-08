# Types Reference

CLOS types for Telegram objects with their accessors.

## User

Represents a Telegram user or bot.

```lisp
(defclass user ()
  ((id :reader user-id)
   (is-bot :reader user-bot-p)
   (first-name :reader user-first-name)
   (last-name :reader user-last-name)
   (username :reader user-username)
   (language-code :reader user-language-code)))
```

### Accessors

| Function | Returns | Description |
|----------|---------|-------------|
| `user-id` | integer | Unique identifier |
| `user-bot-p` | boolean | True if user is a bot |
| `user-first-name` | string | First name |
| `user-last-name` | string/nil | Last name |
| `user-username` | string/nil | @username (without @) |
| `user-language-code` | string/nil | IETF language tag |

### Example

```lisp
(let ((user (tg.types:message-from msg)))
  (format t "Message from ~a (@~a)~%"
          (tg.types:user-first-name user)
          (or (tg.types:user-username user) "no-username")))
```

## Chat

Represents a chat (private, group, supergroup, or channel).

```lisp
(defclass chat ()
  ((id :reader chat-id)
   (type :reader chat-type)
   (title :reader chat-title)
   (username :reader chat-username)))
```

### Accessors

| Function | Returns | Description |
|----------|---------|-------------|
| `chat-id` | integer | Unique identifier |
| `chat-type` | string | `"private"`, `"group"`, `"supergroup"`, `"channel"` |
| `chat-title` | string/nil | Title (groups/channels) |
| `chat-username` | string/nil | @username |

### Predicates

| Function | Description |
|----------|-------------|
| `chat-private-p` | True for private chats |
| `chat-group-p` | True for groups |
| `chat-supergroup-p` | True for supergroups |
| `chat-channel-p` | True for channels |

### Example

```lisp
(let ((chat (tg.types:message-chat msg)))
  (cond
    ((tg.types:chat-private-p chat)
     (format t "Private chat~%"))
    ((tg.types:chat-group-p chat)
     (format t "Group: ~a~%" (tg.types:chat-title chat)))))
```

## Message

Represents a message.

```lisp
(defclass message ()
  ((message-id :reader message-id)
   (from :reader message-from)
   (chat :reader message-chat)
   (date :reader message-date)
   (text :reader message-text)
   (reply-to-message :reader message-reply-to-message)))
```

### Accessors

| Function | Returns | Description |
|----------|---------|-------------|
| `message-id` | integer | Unique message identifier |
| `message-from` | user/nil | Sender (nil for channels) |
| `message-chat` | chat | Chat the message belongs to |
| `message-date` | integer | Unix timestamp |
| `message-text` | string/nil | Text content |
| `message-reply-to-message` | message/nil | Replied-to message |

### Example

```lisp
(when-let ((msg (tg.types:update-message update)))
  (when-let ((text (tg.types:message-text msg)))
    (when (string= (subseq text 0 1) "/")
      (handle-command ctx msg text))))
```

## Update

Represents an incoming update.

```lisp
(defclass update ()
  ((update-id :reader update-id)
   (message :reader update-message)
   (edited-message :reader update-edited-message)
   (callback-query :reader update-callback-query)))
```

### Accessors

| Function | Returns | Description |
|----------|---------|-------------|
| `update-id` | integer | Unique update identifier |
| `update-message` | message/nil | New message |
| `update-edited-message` | message/nil | Edited message |
| `update-callback-query` | callback-query/nil | Button press |

### Example

```lisp
(tg.api:poll-updates *ctx*
  (lambda (ctx update)
    (cond
      ((tg.types:update-message update)
       (handle-message ctx (tg.types:update-message update)))
      ((tg.types:update-callback-query update)
       (handle-callback ctx (tg.types:update-callback-query update))))))
```

## InlineQuery

Represents an incoming inline query.

```lisp
(defclass inline-query ()
  ((id :reader inline-query-id)
   (from :reader inline-query-from)
   (query :reader inline-query-text)
   (offset :reader inline-query-offset)
   (chat-type :reader inline-query-chat-type)))
```

### Accessors

| Function | Returns | Description |
|----------|---------|-------------|
| `inline-query-id` | string | Unique identifier |
| `inline-query-from` | user | Query sender |
| `inline-query-text` | string | Query text |
| `inline-query-offset` | string | Pagination offset |
| `inline-query-chat-type` | string/nil | Chat type where query originated |

## JSON Conversion

### from-json

```lisp
(tg.types:from-json type data context) → object
```

Convert JSON alist to CLOS object.

```lisp
(tg.types:from-json 'tg.types:user 
  '(("id" . 123) ("first_name" . "John") ("is_bot" . nil))
  *ctx*)
;; => #<USER John>
```

### to-json

```lisp
(tg.types:to-json object) → alist
```

Convert CLOS object to JSON alist.

## Utility Functions

### getj

```lisp
(tg.types:getj alist key &optional default) → value
```

Get value from JSON alist by string key.

```lisp
(tg.types:getj '(("id" . 123) ("name" . "test")) "id")
;; => 123
```

### getjk

```lisp
(tg.types:getjk alist &rest keys) → value
```

Nested access with multiple keys.

```lisp
(tg.types:getjk response "result" "user" "id")
```

## Type Predicates

| Function | Description |
|----------|-------------|
| `user-p` | True if object is a user |
| `chat-p` | True if object is a chat |
| `message-p` | True if object is a message |
| `update-p` | True if object is an update |
