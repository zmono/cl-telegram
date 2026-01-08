;;;; inline.lisp - Inline mode support

(in-package #:tg.api)

;;; ============================================================
;;; Inline Query Results
;;; ============================================================

(defun make-inline-result-article (id title input-message-content
                                      &key url hide-url description
                                      thumbnail-url thumbnail-width thumbnail-height)
  "Create an InlineQueryResultArticle."
  (let ((result `(("type" . "article") ("id" . ,id) ("title" . ,title)
                                       ("input_message_content" . ,input-message-content))))
    (when url (push (cons "url" url) result))
    (when hide-url (push (cons "hide_url" t) result))
    (when description (push (cons "description" description) result))
    (when thumbnail-url (push (cons "thumbnail_url" thumbnail-url) result))
    (when thumbnail-width (push (cons "thumbnail_width" thumbnail-width) result))
    (when thumbnail-height (push (cons "thumbnail_height" thumbnail-height) result))
    (nreverse result)))

(defun make-inline-result-photo (id photo-url thumbnail-url
                                    &key photo-width photo-height title description
                                    caption parse-mode input-message-content)
  "Create an InlineQueryResultPhoto."
  (let ((result `(("type" . "photo") ("id" . ,id)
                                     ("photo_url" . ,photo-url) ("thumbnail_url" . ,thumbnail-url))))
    (when photo-width (push (cons "photo_width" photo-width) result))
    (when photo-height (push (cons "photo_height" photo-height) result))
    (when title (push (cons "title" title) result))
    (when description (push (cons "description" description) result))
    (when caption (push (cons "caption" caption) result))
    (when parse-mode (push (cons "parse_mode" (string parse-mode)) result))
    (when input-message-content (push (cons "input_message_content" input-message-content) result))
    (nreverse result)))

;;; ============================================================
;;; Input Message Content
;;; ============================================================

(defun make-input-text-message-content (message-text &key parse-mode disable-web-page-preview)
  "Create InputTextMessageContent for inline results."
  (let ((content `(("message_text" . ,message-text))))
    (when parse-mode (push (cons "parse_mode" (string parse-mode)) content))
    (when disable-web-page-preview (push (cons "disable_web_page_preview" t) content))
    (nreverse content)))

(defun make-input-location-message-content (latitude longitude &key horizontal-accuracy live-period)
  "Create InputLocationMessageContent for inline results."
  (let ((content `(("latitude" . ,latitude) ("longitude" . ,longitude))))
    (when horizontal-accuracy (push (cons "horizontal_accuracy" horizontal-accuracy) content))
    (when live-period (push (cons "live_period" live-period) content))
    (nreverse content)))

;;; ============================================================
;;; Answer Inline Query
;;; ============================================================

(defun answer-inline-query (context inline-query-id results
                                    &key cache-time is-personal next-offset
                                    switch-pm-text switch-pm-parameter)
  "Answer an inline query."
  (let ((params `(("inline_query_id" . ,inline-query-id) ("results" . ,results))))
    (when cache-time (push (cons "cache_time" cache-time) params))
    (when is-personal (push (cons "is_personal" t) params))
    (when next-offset (push (cons "next_offset" next-offset) params))
    (when switch-pm-text (push (cons "switch_pm_text" switch-pm-text) params))
    (when switch-pm-parameter (push (cons "switch_pm_parameter" switch-pm-parameter) params))
    (api-request context "answerInlineQuery" :params (nreverse params))))

;;; ============================================================
;;; Inline Query Type
;;; ============================================================

(defclass inline-query ()
    ((id :initarg :id :reader inline-query-id)
     (from :initarg :from :reader inline-query-from)
     (query :initarg :query :reader inline-query-text)
     (offset :initarg :offset :reader inline-query-offset)
     (chat-type :initarg :chat-type :initform nil :reader inline-query-chat-type))
  (:documentation "Represents an incoming inline query."))

(defmethod print-object ((iq inline-query) stream)
  (print-unreadable-object (iq stream :type t)
    (format stream "~a: \"~a\"" (inline-query-id iq) (inline-query-text iq))))

(defmethod tg.types:from-json ((type (eql 'inline-query)) data context)
  (make-instance 'inline-query
    :id (tg.types:getj data "id")
  :from (tg.types:from-json 'tg.types:user (tg.types:getj data "from") context)
    :query (tg.types:getj data "query")
    :offset (tg.types:getj data "offset")
    :chat-type (tg.types:getj data "chat_type")))
