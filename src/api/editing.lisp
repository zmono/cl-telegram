;;;; editing.lisp - Message editing API methods

(in-package #:tg.api)

;;; ============================================================
;;; editMessageText
;;; ============================================================

(defun edit-message-text (context text &key chat-id message-id inline-message-id
                                            parse-mode disable-web-page-preview
                                            reply-markup)
  "Edit text of a message.

Must provide either (CHAT-ID + MESSAGE-ID) or INLINE-MESSAGE-ID.

Returns the edited MESSAGE or T for inline messages."
  (let ((params `(("text" . ,text))))
    (when chat-id (push (cons "chat_id" chat-id) params))
    (when message-id (push (cons "message_id" message-id) params))
    (when inline-message-id (push (cons "inline_message_id" inline-message-id) params))
    (when parse-mode (push (cons "parse_mode" (string parse-mode)) params))
    (when disable-web-page-preview (push (cons "disable_web_page_preview" t) params))
    (when reply-markup
      (push (cons "reply_markup" 
                  (tg.protocols:json-encode (context-json context) reply-markup))
            params))
    (let ((result (api-request context "editMessageText" :params (nreverse params))))
      (if (eq result t)
          t
          (tg.types:from-json 'tg.types:message result context)))))

;;; ============================================================
;;; editMessageCaption
;;; ============================================================

(defun edit-message-caption (context &key chat-id message-id inline-message-id
                                          caption parse-mode reply-markup)
  "Edit caption of a message with media."
  (let ((params nil))
    (when chat-id (push (cons "chat_id" chat-id) params))
    (when message-id (push (cons "message_id" message-id) params))
    (when inline-message-id (push (cons "inline_message_id" inline-message-id) params))
    (when caption (push (cons "caption" caption) params))
    (when parse-mode (push (cons "parse_mode" (string parse-mode)) params))
    (when reply-markup
      (push (cons "reply_markup"
                  (tg.protocols:json-encode (context-json context) reply-markup))
            params))
    (let ((result (api-request context "editMessageCaption" :params (nreverse params))))
      (if (eq result t)
          t
          (tg.types:from-json 'tg.types:message result context)))))

;;; ============================================================
;;; editMessageReplyMarkup
;;; ============================================================

(defun edit-message-reply-markup (context &key chat-id message-id inline-message-id
                                               reply-markup)
  "Edit only the reply markup (inline keyboard) of a message."
  (let ((params nil))
    (when chat-id (push (cons "chat_id" chat-id) params))
    (when message-id (push (cons "message_id" message-id) params))
    (when inline-message-id (push (cons "inline_message_id" inline-message-id) params))
    (when reply-markup
      (push (cons "reply_markup"
                  (tg.protocols:json-encode (context-json context) reply-markup))
            params))
    (let ((result (api-request context "editMessageReplyMarkup" :params (nreverse params))))
      (if (eq result t)
          t
          (tg.types:from-json 'tg.types:message result context)))))

;;; ============================================================
;;; deleteMessage
;;; ============================================================

(defun delete-message (context chat-id message-id)
  "Delete a message.

Bot must have appropriate permissions.
Messages older than 48 hours cannot be deleted.

Returns T on success."
  (api-request context "deleteMessage"
               :params `(("chat_id" . ,chat-id)
                        ("message_id" . ,message-id))))

;;; ============================================================
;;; forwardMessage
;;; ============================================================

(defun forward-message (context chat-id from-chat-id message-id 
                        &key disable-notification)
  "Forward a message.

CHAT-ID: Target chat
FROM-CHAT-ID: Source chat
MESSAGE-ID: Message to forward

Returns the forwarded MESSAGE."
  (let ((params `(("chat_id" . ,chat-id)
                  ("from_chat_id" . ,from-chat-id)
                  ("message_id" . ,message-id))))
    (when disable-notification (push (cons "disable_notification" t) params))
    (let ((result (api-request context "forwardMessage" :params (nreverse params))))
      (tg.types:from-json 'tg.types:message result context))))

;;; ============================================================
;;; copyMessage
;;; ============================================================

(defun copy-message (context chat-id from-chat-id message-id
                     &key caption parse-mode disable-notification reply-to-message-id)
  "Copy a message (without \"Forwarded from\" tag).

Returns MESSAGE-ID of the new message."
  (let ((params `(("chat_id" . ,chat-id)
                  ("from_chat_id" . ,from-chat-id)
                  ("message_id" . ,message-id))))
    (when caption (push (cons "caption" caption) params))
    (when parse-mode (push (cons "parse_mode" (string parse-mode)) params))
    (when disable-notification (push (cons "disable_notification" t) params))
    (when reply-to-message-id (push (cons "reply_to_message_id" reply-to-message-id) params))
    (let ((result (api-request context "copyMessage" :params (nreverse params))))
      (tg.types:getj result "message_id"))))

;;; ============================================================
;;; editMessageMedia
;;; ============================================================

(defun edit-message-media (context media &key chat-id message-id inline-message-id
                                              reply-markup)
  "Edit media content of a message.

MEDIA: An InputMedia object (from make-input-media-*).

Must provide either (CHAT-ID + MESSAGE-ID) or INLINE-MESSAGE-ID."
  (let ((params `(("media" . ,media))))
    (when chat-id (push (cons "chat_id" chat-id) params))
    (when message-id (push (cons "message_id" message-id) params))
    (when inline-message-id (push (cons "inline_message_id" inline-message-id) params))
    (when reply-markup
      (push (cons "reply_markup"
                  (tg.protocols:json-encode (context-json context) reply-markup))
            params))
    (let ((result (api-request context "editMessageMedia" :params (nreverse params))))
      (if (eq result t)
          t
          (tg.types:from-json 'tg.types:message result context)))))
