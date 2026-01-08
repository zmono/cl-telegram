# Building a Bot

This guide covers building a production-quality Telegram bot with command routing, stateful conversations, and proper error handling.

## Minimal Bot

```lisp
(ql:quickload :tg)

(defvar *ctx* (tg.api:make-context 
                :token (uiop:getenv "TELEGRAM_BOT_TOKEN")))

;; Verify connection
(tg.api:get-me *ctx*)

;; Poll for updates and respond
(tg.api:poll-updates *ctx*
  (lambda (ctx update)
    (let ((msg (tg.types:update-message update)))
      (when (and msg (tg.types:message-text msg))
        (tg.api:reply ctx msg 
          (format nil "You said: ~a" (tg.types:message-text msg)))))))
```

This bot echoes all text messages. Press `Ctrl+C` to stop.

## Command Routing

Most bots respond to `/commands`. Use `defcommand` and a router:

```lisp
(in-package :cl-user)

(defvar *router* (tg.api:command-router))

;; Define commands
(tg.api:defcommand (*router* "start")
  (ctx msg args)
  (tg.api:reply ctx msg
    "Welcome! Commands:
/weather <city> - Get weather
/remind <minutes> <text> - Set reminder
/help - Show this message"))

(tg.api:defcommand (*router* "help")
  (ctx msg args)
  (tg.api:reply ctx msg
    "Available commands:
/weather <city> - Current weather for a city
/remind <mins> <text> - Reminder after N minutes
/stats - Your usage statistics"))

(tg.api:defcommand (*router* "weather")
  (ctx msg args)
  (if args
      (let ((city (first args)))
        ;; In production: call a weather API here
        (tg.api:reply ctx msg
          (format nil "Weather in ~a: 22°C, partly cloudy" city)))
      (tg.api:reply ctx msg "Usage: /weather <city>")))

;; Run the bot
(tg.api:run-bot *ctx* *router*)
```

### Command Arguments

Arguments are passed as a list of strings:

```lisp
;; User sends: /remind 30 Buy groceries
;; args = ("30" "Buy" "groceries")

(tg.api:defcommand (*router* "remind")
  (ctx msg args)
  (if (>= (length args) 2)
      (let ((minutes (parse-integer (first args) :junk-allowed t))
            (text (format nil "~{~a~^ ~}" (rest args))))
        (if minutes
            (progn
              ;; Schedule reminder (simplified - use a proper scheduler)
              (bt:make-thread
                (lambda ()
                  (sleep (* minutes 60))
                  (tg.api:send-message ctx 
                    (tg.types:chat-id (tg.types:message-chat msg))
                    (format nil "⏰ Reminder: ~a" text))))
              (tg.api:reply ctx msg 
                (format nil "Reminder set for ~a minutes." minutes)))
            (tg.api:reply ctx msg "Invalid number of minutes.")))
      (tg.api:reply ctx msg "Usage: /remind <minutes> <text>")))
```

### Default Handler

Handle non-command messages:

```lisp
(setf (tg.api:router-default-handler *router*)
  (lambda (ctx msg)
    (let ((text (tg.types:message-text msg)))
      (cond
        ((search "thank" text :test #'char-equal)
         (tg.api:reply ctx msg "You're welcome!"))
        ((search "help" text :test #'char-equal)
         (tg.api:reply ctx msg "Try /help for available commands."))
        (t nil))))) ;; nil = no response
```

## Stateful Conversations

For multi-step interactions, use the conversation system:

```lisp
(defvar *conv-manager* (tg.api:make-conversation-manager))

;; Define conversation states
(tg.api:defstate (*conv-manager* :collect-name)
  (ctx msg data)
  (let ((name (tg.types:message-text msg)))
    (setf (getf data :name) name)
    (tg.api:reply ctx msg 
      (format nil "Nice to meet you, ~a! Now send your email:" name))
    (values :collect-email data)))

(tg.api:defstate (*conv-manager* :collect-email)
  (ctx msg data)
  (let ((email (tg.types:message-text msg)))
    (if (search "@" email)
        (progn
          (setf (getf data :email) email)
          (tg.api:reply ctx msg
            (format nil "Registration complete!~%Name: ~a~%Email: ~a"
                    (getf data :name) email))
          ;; Return nil to end conversation
          (values nil nil))
        (progn
          (tg.api:reply ctx msg "That doesn't look like an email. Try again:")
          (values :collect-email data)))))

;; Start conversation from a command
(tg.api:defcommand (*router* "register")
  (ctx msg args)
  (tg.api:start-conversation *conv-manager* 
    (tg.types:chat-id (tg.types:message-chat msg))
    :collect-name)
  (tg.api:reply ctx msg "Let's register you. What's your name?"))
```

### Conversation Timeouts

Conversations expire after inactivity:

```lisp
(defvar *conv-manager* 
  (tg.api:make-conversation-manager :timeout 300)) ;; 5 minutes

;; Handle timeout in your polling loop
(tg.api:poll-updates *ctx*
  (lambda (ctx update)
    (let* ((msg (tg.types:update-message update))
           (chat-id (when msg 
                      (tg.types:chat-id (tg.types:message-chat msg)))))
      (cond
        ;; Check for active conversation first
        ((and chat-id (tg.api:conversation-active-p *conv-manager* chat-id))
         (tg.api:process-conversation *conv-manager* ctx msg))
        ;; Otherwise route commands
        (msg
         (tg.api:route-message *router* ctx msg))))))
```

## Inline Keyboards

Add interactive buttons to messages:

```lisp
(tg.api:defcommand (*router* "vote")
  (ctx msg args)
  (tg.api:send-message ctx
    (tg.types:chat-id (tg.types:message-chat msg))
    "Rate this bot:"
    :reply-markup
    (tg.api:make-inline-keyboard
      (list (tg.api:make-callback-button "⭐" "rate:1")
            (tg.api:make-callback-button "⭐⭐" "rate:2")
            (tg.api:make-callback-button "⭐⭐⭐" "rate:3"))
      (list (tg.api:make-callback-button "⭐⭐⭐⭐" "rate:4")
            (tg.api:make-callback-button "⭐⭐⭐⭐⭐" "rate:5")))))

;; Handle button presses
(defun handle-callback (ctx callback-query)
  (let* ((data (tg.types:callback-query-data callback-query))
         (parts (tg.api:parse-callback-data data)))
    (when (string= (first parts) "rate")
      (let ((rating (second parts)))
        (tg.api:answer-callback-query ctx
          (tg.types:callback-query-id callback-query)
          :text (format nil "Thanks for rating ~a stars!" rating))
        ;; Update the message to show the rating
        (tg.api:edit-message-text ctx
          (format nil "You rated: ~a stars. Thank you!" rating)
          :chat-id (tg.types:chat-id 
                     (tg.types:callback-query-message callback-query))
          :message-id (tg.types:message-id
                        (tg.types:callback-query-message callback-query)))))))
```

## Sending Media

```lisp
;; Photo with caption
(tg.api:send-photo ctx chat-id
  "https://example.com/image.jpg"
  :caption "Check out this photo!"
  :parse-mode :html)

;; Document
(tg.api:send-document ctx chat-id
  #p"/path/to/report.pdf"
  :caption "Monthly report attached")

;; Location
(tg.api:send-location ctx chat-id
  40.7128    ;; latitude
  -74.0060)  ;; longitude

;; Poll
(tg.api:send-poll ctx chat-id
  "What's your favorite language?"
  '("Common Lisp" "Clojure" "Scheme" "Racket")
  :is-anonymous nil
  :allows-multiple-answers t)
```

## Error Handling

Wrap handlers to catch and log errors:

```lisp
(defun safe-handler (ctx update)
  (handler-case
      (let ((msg (tg.types:update-message update)))
        (when msg
          (tg.api:route-message *router* ctx msg)))
    (tg.conditions:tg-api-error (e)
      (format *error-output* "API Error: ~a~%" e))
    (error (e)
      (format *error-output* "Handler error: ~a~%" e))))

(tg.api:poll-updates *ctx* #'safe-handler)
```

For production error handling with metrics, see [Production](production.md).

## Complete Example: Feedback Bot

A bot that collects user feedback and stores it:

```lisp
(defpackage :feedback-bot
  (:use :cl))

(in-package :feedback-bot)

(defvar *ctx* nil)
(defvar *router* (tg.api:command-router))
(defvar *feedback-store* (make-hash-table :test 'equal))

(tg.api:defcommand (*router* "start")
  (ctx msg args)
  (tg.api:reply ctx msg
    "Feedback Bot

Use /feedback to submit feedback
Use /status to check your submissions"))

(tg.api:defcommand (*router* "feedback")
  (ctx msg args)
  (if args
      (let* ((user-id (tg.types:user-id (tg.types:message-from msg)))
             (text (format nil "~{~a~^ ~}" args))
             (timestamp (get-universal-time)))
        (push (list :text text :time timestamp)
              (gethash user-id *feedback-store*))
        (tg.api:reply ctx msg "✅ Feedback recorded. Thank you!"))
      (tg.api:reply ctx msg 
        "Usage: /feedback <your message>

Example: /feedback The search feature could be faster")))

(tg.api:defcommand (*router* "status")
  (ctx msg args)
  (let* ((user-id (tg.types:user-id (tg.types:message-from msg)))
         (entries (gethash user-id *feedback-store*)))
    (if entries
        (tg.api:reply ctx msg
          (format nil "Your submissions (~a total):~%~{• ~a~%~}"
                  (length entries)
                  (mapcar (lambda (e) (getf e :text)) 
                          (subseq entries 0 (min 5 (length entries))))))
        (tg.api:reply ctx msg "No feedback submitted yet."))))

(defun main ()
  (setf *ctx* (tg.api:make-context 
                :token (uiop:getenv "TELEGRAM_BOT_TOKEN")))
  (format t "Bot started: ~a~%" (tg.api:get-me *ctx*))
  (tg.api:run-bot *ctx* *router*))

;; (main)
```

## Next Steps

- [Middleware](middleware.md) - Add logging, rate limiting, error handling
- [Webhooks](webhook.md) - Deploy with webhooks instead of polling
- [Production](production.md) - Health checks, graceful shutdown, metrics
