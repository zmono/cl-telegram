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

;;; ============================================================
;;; Additional Inline Query Result Types
;;; ============================================================

(defun make-inline-result-gif (id gif-url thumbnail-url
                                  &key gif-width gif-height gif-duration
                                       title caption parse-mode input-message-content)
  "Create an InlineQueryResultGif."
  (let ((result `(("type" . "gif") ("id" . ,id)
                  ("gif_url" . ,gif-url) ("thumbnail_url" . ,thumbnail-url))))
    (when gif-width (push (cons "gif_width" gif-width) result))
    (when gif-height (push (cons "gif_height" gif-height) result))
    (when gif-duration (push (cons "gif_duration" gif-duration) result))
    (when title (push (cons "title" title) result))
    (when caption (push (cons "caption" caption) result))
    (when parse-mode (push (cons "parse_mode" (string parse-mode)) result))
    (when input-message-content (push (cons "input_message_content" input-message-content) result))
    (nreverse result)))

(defun make-inline-result-mpeg4-gif (id mpeg4-url thumbnail-url
                                        &key mpeg4-width mpeg4-height mpeg4-duration
                                             title caption parse-mode input-message-content)
  "Create an InlineQueryResultMpeg4Gif."
  (let ((result `(("type" . "mpeg4_gif") ("id" . ,id)
                  ("mpeg4_url" . ,mpeg4-url) ("thumbnail_url" . ,thumbnail-url))))
    (when mpeg4-width (push (cons "mpeg4_width" mpeg4-width) result))
    (when mpeg4-height (push (cons "mpeg4_height" mpeg4-height) result))
    (when mpeg4-duration (push (cons "mpeg4_duration" mpeg4-duration) result))
    (when title (push (cons "title" title) result))
    (when caption (push (cons "caption" caption) result))
    (when parse-mode (push (cons "parse_mode" (string parse-mode)) result))
    (when input-message-content (push (cons "input_message_content" input-message-content) result))
    (nreverse result)))

(defun make-inline-result-video (id video-url mime-type thumbnail-url title
                                    &key caption parse-mode video-width video-height
                                         video-duration description input-message-content)
  "Create an InlineQueryResultVideo."
  (let ((result `(("type" . "video") ("id" . ,id)
                  ("video_url" . ,video-url) ("mime_type" . ,mime-type)
                  ("thumbnail_url" . ,thumbnail-url) ("title" . ,title))))
    (when caption (push (cons "caption" caption) result))
    (when parse-mode (push (cons "parse_mode" (string parse-mode)) result))
    (when video-width (push (cons "video_width" video-width) result))
    (when video-height (push (cons "video_height" video-height) result))
    (when video-duration (push (cons "video_duration" video-duration) result))
    (when description (push (cons "description" description) result))
    (when input-message-content (push (cons "input_message_content" input-message-content) result))
    (nreverse result)))

(defun make-inline-result-audio (id audio-url title
                                    &key caption parse-mode performer audio-duration
                                         input-message-content)
  "Create an InlineQueryResultAudio."
  (let ((result `(("type" . "audio") ("id" . ,id) ("audio_url" . ,audio-url) ("title" . ,title))))
    (when caption (push (cons "caption" caption) result))
    (when parse-mode (push (cons "parse_mode" (string parse-mode)) result))
    (when performer (push (cons "performer" performer) result))
    (when audio-duration (push (cons "audio_duration" audio-duration) result))
    (when input-message-content (push (cons "input_message_content" input-message-content) result))
    (nreverse result)))

(defun make-inline-result-voice (id voice-url title
                                    &key caption parse-mode voice-duration input-message-content)
  "Create an InlineQueryResultVoice."
  (let ((result `(("type" . "voice") ("id" . ,id) ("voice_url" . ,voice-url) ("title" . ,title))))
    (when caption (push (cons "caption" caption) result))
    (when parse-mode (push (cons "parse_mode" (string parse-mode)) result))
    (when voice-duration (push (cons "voice_duration" voice-duration) result))
    (when input-message-content (push (cons "input_message_content" input-message-content) result))
    (nreverse result)))

(defun make-inline-result-document (id title document-url mime-type
                                       &key caption parse-mode description
                                            thumbnail-url thumbnail-width thumbnail-height
                                            input-message-content)
  "Create an InlineQueryResultDocument."
  (let ((result `(("type" . "document") ("id" . ,id) ("title" . ,title)
                  ("document_url" . ,document-url) ("mime_type" . ,mime-type))))
    (when caption (push (cons "caption" caption) result))
    (when parse-mode (push (cons "parse_mode" (string parse-mode)) result))
    (when description (push (cons "description" description) result))
    (when thumbnail-url (push (cons "thumbnail_url" thumbnail-url) result))
    (when thumbnail-width (push (cons "thumbnail_width" thumbnail-width) result))
    (when thumbnail-height (push (cons "thumbnail_height" thumbnail-height) result))
    (when input-message-content (push (cons "input_message_content" input-message-content) result))
    (nreverse result)))

(defun make-inline-result-location (id latitude longitude title
                                       &key horizontal-accuracy live-period
                                            thumbnail-url thumbnail-width thumbnail-height
                                            input-message-content)
  "Create an InlineQueryResultLocation."
  (let ((result `(("type" . "location") ("id" . ,id)
                  ("latitude" . ,latitude) ("longitude" . ,longitude) ("title" . ,title))))
    (when horizontal-accuracy (push (cons "horizontal_accuracy" horizontal-accuracy) result))
    (when live-period (push (cons "live_period" live-period) result))
    (when thumbnail-url (push (cons "thumbnail_url" thumbnail-url) result))
    (when thumbnail-width (push (cons "thumbnail_width" thumbnail-width) result))
    (when thumbnail-height (push (cons "thumbnail_height" thumbnail-height) result))
    (when input-message-content (push (cons "input_message_content" input-message-content) result))
    (nreverse result)))

(defun make-inline-result-venue (id latitude longitude title address
                                    &key foursquare-id foursquare-type google-place-id google-place-type
                                         thumbnail-url thumbnail-width thumbnail-height
                                         input-message-content)
  "Create an InlineQueryResultVenue."
  (let ((result `(("type" . "venue") ("id" . ,id)
                  ("latitude" . ,latitude) ("longitude" . ,longitude)
                  ("title" . ,title) ("address" . ,address))))
    (when foursquare-id (push (cons "foursquare_id" foursquare-id) result))
    (when foursquare-type (push (cons "foursquare_type" foursquare-type) result))
    (when google-place-id (push (cons "google_place_id" google-place-id) result))
    (when google-place-type (push (cons "google_place_type" google-place-type) result))
    (when thumbnail-url (push (cons "thumbnail_url" thumbnail-url) result))
    (when thumbnail-width (push (cons "thumbnail_width" thumbnail-width) result))
    (when thumbnail-height (push (cons "thumbnail_height" thumbnail-height) result))
    (when input-message-content (push (cons "input_message_content" input-message-content) result))
    (nreverse result)))

(defun make-inline-result-contact (id phone-number first-name
                                      &key last-name vcard
                                           thumbnail-url thumbnail-width thumbnail-height
                                           input-message-content)
  "Create an InlineQueryResultContact."
  (let ((result `(("type" . "contact") ("id" . ,id)
                  ("phone_number" . ,phone-number) ("first_name" . ,first-name))))
    (when last-name (push (cons "last_name" last-name) result))
    (when vcard (push (cons "vcard" vcard) result))
    (when thumbnail-url (push (cons "thumbnail_url" thumbnail-url) result))
    (when thumbnail-width (push (cons "thumbnail_width" thumbnail-width) result))
    (when thumbnail-height (push (cons "thumbnail_height" thumbnail-height) result))
    (when input-message-content (push (cons "input_message_content" input-message-content) result))
    (nreverse result)))
