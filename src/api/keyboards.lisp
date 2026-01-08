;;;; keyboards.lisp - Inline keyboard builder utilities

(in-package #:tg.api)

;;; ============================================================
;;; Inline Keyboard Builders
;;; ============================================================

(defun make-inline-button (text &key url callback-data
                                     switch-inline-query
                                     switch-inline-query-current-chat)
  "Create an inline keyboard button.

TEXT: Button label
URL: HTTP/HTTPS URL to open
CALLBACK-DATA: Data for callback query (1-64 bytes)
SWITCH-INLINE-QUERY: Switch to inline mode in any chat
SWITCH-INLINE-QUERY-CURRENT-CHAT: Switch inline in current chat

Only one of URL, CALLBACK-DATA, or SWITCH-* can be used."
  (let ((button `(("text" . ,text))))
    (cond
      (url (push (cons "url" url) button))
      (callback-data (push (cons "callback_data" callback-data) button))
      (switch-inline-query (push (cons "switch_inline_query" switch-inline-query) button))
      (switch-inline-query-current-chat 
       (push (cons "switch_inline_query_current_chat" 
                   switch-inline-query-current-chat) button)))
    (nreverse button)))

(defun make-inline-keyboard (&rest rows)
  "Create an inline keyboard markup.

ROWS: Each row is a list of buttons from MAKE-INLINE-BUTTON.

Example:
  (make-inline-keyboard
    (list (make-inline-button \"Yes\" :callback-data \"yes\")
          (make-inline-button \"No\" :callback-data \"no\"))
    (list (make-inline-button \"Cancel\" :callback-data \"cancel\")))"
  `(("inline_keyboard" . ,rows)))

(defun make-url-button (text url)
  "Shorthand for URL button."
  (make-inline-button text :url url))

(defun make-callback-button (text data)
  "Shorthand for callback button."
  (make-inline-button text :callback-data data))

;;; ============================================================
;;; Reply Keyboard Builders
;;; ============================================================

(defun make-reply-button (text &key request-contact request-location)
  "Create a reply keyboard button."
  (let ((button `(("text" . ,text))))
    (when request-contact (push (cons "request_contact" t) button))
    (when request-location (push (cons "request_location" t) button))
    (nreverse button)))

(defun make-reply-keyboard (rows &key resize one-time selective placeholder)
  "Create a reply keyboard markup.

ROWS: List of lists of buttons from MAKE-REPLY-BUTTON
RESIZE: Shrink keyboard vertically
ONE-TIME: Hide after use
SELECTIVE: Show only to specific users
PLACEHOLDER: Input field placeholder"
  (let ((keyboard `(("keyboard" . ,rows))))
    (when resize (push (cons "resize_keyboard" t) keyboard))
    (when one-time (push (cons "one_time_keyboard" t) keyboard))
    (when selective (push (cons "selective" t) keyboard))
    (when placeholder (push (cons "input_field_placeholder" placeholder) keyboard))
    (nreverse keyboard)))

(defun remove-keyboard (&key selective)
  "Create a remove-keyboard markup to hide the reply keyboard."
  (let ((markup `(("remove_keyboard" . t))))
    (when selective (push (cons "selective" t) markup))
    (nreverse markup)))

(defun force-reply (&key selective placeholder)
  "Create a force-reply markup to force user to reply."
  (let ((markup `(("force_reply" . t))))
    (when selective (push (cons "selective" t) markup))
    (when placeholder (push (cons "input_field_placeholder" placeholder) markup))
    (nreverse markup)))

;;; ============================================================
;;; Callback Query Handling
;;; ============================================================

(defun answer-callback-query (context callback-query-id &key text show-alert url
                                                             cache-time)
  "Answer a callback query from an inline keyboard button.

CALLBACK-QUERY-ID: ID from the callback query
TEXT: Notification text (0-200 characters)
SHOW-ALERT: Show as alert instead of notification
URL: URL to open (for games)
CACHE-TIME: How long to cache result (default 0)"
  (let ((params `(("callback_query_id" . ,callback-query-id))))
    (when text (push (cons "text" text) params))
    (when show-alert (push (cons "show_alert" t) params))
    (when url (push (cons "url" url) params))
    (when cache-time (push (cons "cache_time" cache-time) params))
    (api-request context "answerCallbackQuery" :params (nreverse params))))

;;; ============================================================
;;; Callback Data Utilities
;;; ============================================================

(defun parse-callback-data (data &key (separator ":"))
  "Parse callback data into a list of components.

By convention, callback data is often formatted as 'action:arg1:arg2'.
This function splits the data by SEPARATOR.

Example:
  (parse-callback-data \"vote:yes:123\")
  ;; => (\"vote\" \"yes\" \"123\")"
  (let ((parts nil)
        (start 0)
        (sep-len (length separator)))
    (loop for pos = (search separator data :start2 start)
          while pos
          do (push (subseq data start pos) parts)
             (setf start (+ pos sep-len))
          finally (push (subseq data start) parts))
    (nreverse parts)))

(defun make-callback-data (&rest parts)
  "Create callback data string from parts using ':' separator.

Example:
  (make-callback-data \"vote\" \"yes\" 123)
  ;; => \"vote:yes:123\""
  (format nil "~{~a~^:~}" parts))
