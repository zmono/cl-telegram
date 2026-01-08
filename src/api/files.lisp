;;;; files.lisp - File handling API methods

(in-package #:tg.api)

;;; ============================================================
;;; getFile
;;; ============================================================

(defun get-file (context file-id)
  "Get file info for downloading.

FILE-ID: File identifier from a message

Returns a FILE object with FILE-PATH for downloading.

Example:
  (let ((file (get-file ctx (photo-size-file-id photo))))
    (download-file ctx file \"photo.jpg\"))"
  (let ((result (api-request context "getFile"
                             :params `(("file_id" . ,file-id)))))
    ;; Return raw alist for now (FILE type will be generated)
    result))

(defun file-download-url (context file-path)
  "Build full URL for downloading a file.

FILE-PATH: The file_path from getFile response"
  (format nil "~a/file/bot~a/~a"
          (context-api-url context)
          (context-token context)
          file-path))

(defun download-file (context file-info destination)
  "Download a file to DESTINATION.

FILE-INFO: Result from GET-FILE (alist with file_path)
DESTINATION: Pathname to save to

Returns the pathname on success."
  (let* ((file-path (tg.types:getj file-info "file_path"))
         (url (file-download-url context file-path)))
    (tg.protocols:http-download (context-http context) url destination)))

;;; ============================================================
;;; sendPhoto
;;; ============================================================

(defun send-photo (context chat-id photo &key caption parse-mode
                                              disable-notification
                                              reply-to-message-id
                                              reply-markup)
  "Send a photo.

PHOTO: File ID, URL, or pathname
CAPTION: Photo caption (0-1024 characters)
REPLY-MARKUP: InlineKeyboardMarkup, ReplyKeyboardMarkup, etc.

Returns the sent MESSAGE."
  (let ((params `(("chat_id" . ,chat-id))))
    ;; Handle photo source
    (etypecase photo
      (string (push (cons "photo" photo) params))
      (pathname 
       ;; For file upload, would need multipart - simplified here
       (push (cons "photo" (namestring photo)) params)))
    (when caption
      (push (cons "caption" caption) params))
    (when parse-mode
      (push (cons "parse_mode" (string parse-mode)) params))
    (when disable-notification
      (push (cons "disable_notification" t) params))
    (when reply-to-message-id
      (push (cons "reply_to_message_id" reply-to-message-id) params))
    (when reply-markup
      (push (cons "reply_markup" 
                  (tg.protocols:json-encode (context-json context) reply-markup))
            params))
    (let ((result (api-request context "sendPhoto" :params (nreverse params))))
      (tg.types:from-json 'tg.types:message result context))))

;;; ============================================================
;;; sendDocument
;;; ============================================================

(defun send-document (context chat-id document &key caption parse-mode
                                                    disable-notification
                                                    reply-to-message-id)
  "Send a general file (document).

DOCUMENT: File ID, URL, or pathname

Returns the sent MESSAGE."
  (let ((params `(("chat_id" . ,chat-id)
                  ("document" . ,(if (pathnamep document)
                                     (namestring document)
                                     document)))))
    (when caption
      (push (cons "caption" caption) params))
    (when parse-mode
      (push (cons "parse_mode" (string parse-mode)) params))
    (when disable-notification
      (push (cons "disable_notification" t) params))
    (when reply-to-message-id
      (push (cons "reply_to_message_id" reply-to-message-id) params))
    (let ((result (api-request context "sendDocument" :params (nreverse params))))
      (tg.types:from-json 'tg.types:message result context))))

;;; ============================================================
;;; sendAudio / sendVideo / sendVoice
;;; ============================================================

(defun send-audio (context chat-id audio &key caption performer title
                                              duration disable-notification
                                              reply-to-message-id)
  "Send an audio file."
  (let ((params `(("chat_id" . ,chat-id)
                  ("audio" . ,(if (pathnamep audio) (namestring audio) audio)))))
    (when caption (push (cons "caption" caption) params))
    (when performer (push (cons "performer" performer) params))
    (when title (push (cons "title" title) params))
    (when duration (push (cons "duration" duration) params))
    (when disable-notification (push (cons "disable_notification" t) params))
    (when reply-to-message-id (push (cons "reply_to_message_id" reply-to-message-id) params))
    (let ((result (api-request context "sendAudio" :params (nreverse params))))
      (tg.types:from-json 'tg.types:message result context))))

(defun send-video (context chat-id video &key caption duration width height
                                              disable-notification reply-to-message-id)
  "Send a video file."
  (let ((params `(("chat_id" . ,chat-id)
                  ("video" . ,(if (pathnamep video) (namestring video) video)))))
    (when caption (push (cons "caption" caption) params))
    (when duration (push (cons "duration" duration) params))
    (when width (push (cons "width" width) params))
    (when height (push (cons "height" height) params))
    (when disable-notification (push (cons "disable_notification" t) params))
    (when reply-to-message-id (push (cons "reply_to_message_id" reply-to-message-id) params))
    (let ((result (api-request context "sendVideo" :params (nreverse params))))
      (tg.types:from-json 'tg.types:message result context))))

(defun send-voice (context chat-id voice &key caption duration
                                              disable-notification reply-to-message-id)
  "Send a voice message (.ogg encoded with OPUS)."
  (let ((params `(("chat_id" . ,chat-id)
                  ("voice" . ,(if (pathnamep voice) (namestring voice) voice)))))
    (when caption (push (cons "caption" caption) params))
    (when duration (push (cons "duration" duration) params))
    (when disable-notification (push (cons "disable_notification" t) params))
    (when reply-to-message-id (push (cons "reply_to_message_id" reply-to-message-id) params))
    (let ((result (api-request context "sendVoice" :params (nreverse params))))
      (tg.types:from-json 'tg.types:message result context))))

;;; ============================================================
;;; sendLocation / sendVenue / sendContact
;;; ============================================================

(defun send-location (context chat-id latitude longitude &key live-period
                                                              disable-notification
                                                              reply-to-message-id)
  "Send a location point on the map."
  (let ((params `(("chat_id" . ,chat-id)
                  ("latitude" . ,latitude)
                  ("longitude" . ,longitude))))
    (when live-period (push (cons "live_period" live-period) params))
    (when disable-notification (push (cons "disable_notification" t) params))
    (when reply-to-message-id (push (cons "reply_to_message_id" reply-to-message-id) params))
    (let ((result (api-request context "sendLocation" :params (nreverse params))))
      (tg.types:from-json 'tg.types:message result context))))

(defun send-venue (context chat-id latitude longitude title address 
                   &key foursquare-id foursquare-type disable-notification reply-to-message-id)
  "Send a venue."
  (let ((params `(("chat_id" . ,chat-id)
                  ("latitude" . ,latitude)
                  ("longitude" . ,longitude)
                  ("title" . ,title)
                  ("address" . ,address))))
    (when foursquare-id (push (cons "foursquare_id" foursquare-id) params))
    (when foursquare-type (push (cons "foursquare_type" foursquare-type) params))
    (when disable-notification (push (cons "disable_notification" t) params))
    (when reply-to-message-id (push (cons "reply_to_message_id" reply-to-message-id) params))
    (let ((result (api-request context "sendVenue" :params (nreverse params))))
      (tg.types:from-json 'tg.types:message result context))))

(defun send-contact (context chat-id phone-number first-name &key last-name vcard
                                                                  disable-notification
                                                                  reply-to-message-id)
  "Send a phone contact."
  (let ((params `(("chat_id" . ,chat-id)
                  ("phone_number" . ,phone-number)
                  ("first_name" . ,first-name))))
    (when last-name (push (cons "last_name" last-name) params))
    (when vcard (push (cons "vcard" vcard) params))
    (when disable-notification (push (cons "disable_notification" t) params))
    (when reply-to-message-id (push (cons "reply_to_message_id" reply-to-message-id) params))
    (let ((result (api-request context "sendContact" :params (nreverse params))))
      (tg.types:from-json 'tg.types:message result context))))

;;; ============================================================
;;; sendPoll / sendDice
;;; ============================================================

(defun send-poll (context chat-id question options &key is-anonymous type
                                                        allows-multiple-answers
                                                        correct-option-id
                                                        explanation
                                                        open-period close-date
                                                        disable-notification
                                                        reply-to-message-id)
  "Send a poll.

QUESTION: Poll question (1-300 characters)
OPTIONS: List of answer options (2-10 strings)
TYPE: \"regular\" or \"quiz\"
CORRECT-OPTION-ID: 0-based index of correct answer (for quiz)"
  (let ((params `(("chat_id" . ,chat-id)
                  ("question" . ,question)
                  ("options" . ,options))))
    (when is-anonymous (push (cons "is_anonymous" is-anonymous) params))
    (when type (push (cons "type" type) params))
    (when allows-multiple-answers (push (cons "allows_multiple_answers" t) params))
    (when correct-option-id (push (cons "correct_option_id" correct-option-id) params))
    (when explanation (push (cons "explanation" explanation) params))
    (when open-period (push (cons "open_period" open-period) params))
    (when close-date (push (cons "close_date" close-date) params))
    (when disable-notification (push (cons "disable_notification" t) params))
    (when reply-to-message-id (push (cons "reply_to_message_id" reply-to-message-id) params))
    (let ((result (api-request context "sendPoll" :params (nreverse params))))
      (tg.types:from-json 'tg.types:message result context))))

(defun send-dice (context chat-id &key emoji disable-notification reply-to-message-id)
  "Send an animated dice emoji.

EMOJI: One of \"🎲\", \"🎯\", \"🏀\", \"⚽\", \"🎳\", \"🎰\""
  (let ((params `(("chat_id" . ,chat-id))))
    (when emoji (push (cons "emoji" emoji) params))
    (when disable-notification (push (cons "disable_notification" t) params))
    (when reply-to-message-id (push (cons "reply_to_message_id" reply-to-message-id) params))
    (let ((result (api-request context "sendDice" :params (nreverse params))))
      (tg.types:from-json 'tg.types:message result context))))
