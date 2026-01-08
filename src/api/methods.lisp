;;;; methods.lisp - Basic Bot API methods

(in-package #:tg.api)

;;; ============================================================
;;; getMe
;;; ============================================================

(defun get-me (context)
  "Get basic information about the bot.

Returns a USER object representing the bot itself.

Example:
  (get-me ctx)
  ;; => #<USER MyBot @my_bot (bot)>"
  (let ((result (api-request context "getMe")))
    (tg.types:from-json 'tg.types:user result context)))

;;; ============================================================
;;; sendMessage
;;; ============================================================

(defun send-message (context chat-id text &key parse-mode
                                               disable-notification
                                               reply-to-message-id)
  "Send a text message.

CONTEXT: TG context
CHAT-ID: Target chat ID (integer or @username)
TEXT: Message text (1-4096 characters)
PARSE-MODE: :markdown, :markdown-v2, :html, or NIL
DISABLE-NOTIFICATION: If T, send silently
REPLY-TO-MESSAGE-ID: Message ID to reply to

Returns the sent MESSAGE object.

Example:
  (send-message ctx 12345 \"Hello, world!\")
  (send-message ctx \"@channel\" \"*Bold*\" :parse-mode :markdown)"
  (let ((params (list (cons "chat_id" chat-id)
                      (cons "text" text))))
    (when parse-mode
      (push (cons "parse_mode" (format nil "~a" parse-mode)) params))
    (when disable-notification
      (push (cons "disable_notification" t) params))
    (when reply-to-message-id
      (push (cons "reply_to_message_id" reply-to-message-id) params))
    (let ((result (api-request context "sendMessage" :params (nreverse params))))
      (tg.types:from-json 'tg.types:message result context))))

;;; ============================================================
;;; reply (convenience)
;;; ============================================================

(defun reply (context message text &key parse-mode disable-notification)
  "Reply to MESSAGE with TEXT.

Convenience wrapper around SEND-MESSAGE that:
1. Uses the chat from MESSAGE
2. Sets reply_to_message_id

Example:
  (reply ctx msg \"Thanks for your message!\")"
  (send-message context
                (tg.types:chat-id (tg.types:message-chat message))
                text
                :parse-mode parse-mode
                :disable-notification disable-notification
                :reply-to-message-id (tg.types:message-id message)))
