;;;; wc-bot.lisp - Word Count Bot Example
;;; A simple bot that emulates the unix 'wc' command for text and files.

(ql:quickload :tg)

(defpackage #:wc-bot
  (:use #:cl #:tg.api)
  (:export #:main))

(in-package #:wc-bot)

(defvar *ctx* nil)
(defvar *router* (make-router :default 'handle-text))

;;; ============================================================
;;; Core Logic
;;; ============================================================

(defun count-stats (text)
  "Calculate newline, word, and byte counts for TEXT."
  (let ((lines (count #\Newline text))
        (words 0)
        (bytes (length (sb-ext:string-to-octets text :external-format :utf-8)))
        (in-word nil))
    (loop for char across text do
            (if (member char '(#\Space #\Tab #\Newline #\Return))
                (setf in-word nil)
                (unless in-word
                  (incf words)
                  (setf in-word t))))
    (list :lines lines :words words :bytes bytes)))

(defun format-stats (stats &optional filename)
  "Format stats like unix wc."
  (format nil "~8d ~8d ~8d ~a"
    (getf stats :lines)
    (getf stats :words)
    (getf stats :bytes)
    (or filename "")))

;;; ============================================================
;;; Commands
;;; ============================================================

(defcommand *router* "start" (ctx msg args)
            (declare (ignore args))
            (reply ctx msg
                   (format nil "📝 *Word Count Bot*~%~%Send me text or files to get counts:~%~%`lines words bytes`~%~%/wc <text> - Count text~%/help - Show usage")
                   :parse-mode :markdown))

(defcommand *router* "wc" (ctx msg args)
            (if args
                (let* ((text (format nil "~{~a~^ ~}" args))
                       (stats (count-stats text)))
                  (reply ctx msg (format nil "`~a`" (format-stats stats))
                         :parse-mode :markdown))
                (reply ctx msg "Usage: /wc <text>")))

(defcommand *router* "help" (ctx msg args)
            (declare (ignore args))
            (reply ctx msg "Send any text message or file to count stats."))

;;; ============================================================
;;; Message Handlers
;;; ============================================================

(defun handle-text (ctx msg)
  "Handle direct text messages."
  (let ((text (tg.types:message-text msg)))
    (when text
          (let ((stats (count-stats text)))
            (reply ctx msg (format nil "`~a`" (format-stats stats))
                   :parse-mode :markdown)))))

(defun handle-document (ctx msg)
  "Handle file uploads."
  (let ((doc (tg.types:message-document msg)))
    (when doc
          ;; Send "Processing..." status
          (send-chat-action ctx (tg.types:chat-id (tg.types:message-chat msg)) "typing")

          ;; Get file info
          (let* ((file-id (tg.types:file-id doc))
                 (file-name (tg.types:document-file-name doc))
                 (file-info (get-file ctx file-id))
                 (temp-path (merge-pathnames (format nil "wc-bot-~a" file-id)
                                             (uiop:temporary-directory))))

            ;; Download and process
            (download-file ctx file-info temp-path)
            (unwind-protect
                (let ((content (uiop:read-file-string temp-path)))
                  (let ((stats (count-stats content)))
                    (reply ctx msg (format nil "`~a`" (format-stats stats file-name))
                           :parse-mode :markdown)))
              ;; Cleanup
              (delete-file temp-path))))))

;;; ============================================================
;;; Main Loop
;;; ============================================================

(defun update-handler (ctx update)
  (handler-case
      (let ((msg (tg.types:update-message update)))
        (cond
         ;; Documents
         ((and msg (tg.types:message-document msg))
           (handle-document ctx msg))

         ;; Commands & Text
         ((and msg (tg.types:message-text msg))
           (route-message *router* ctx msg))))

    ;; Error handling
    (tg.conditions:tg-api-error (e)
                                (format *error-output* "API Error: ~a~%" e))
    (error (e)
      (format *error-output* "Error: ~a~%" e))))

(defun main ()
  (let ((token (uiop:getenv "TELEGRAM_BOT_TOKEN")))
    (unless token
      (error "TELEGRAM_BOT_TOKEN not set"))

    (setf *ctx* (make-production-context
                 :token token
                 :rate-limit 30
                 :retry-attempts 3))

    (format t "Starting wc-bot as ~a...~%" (tg.types:user-username (get-me *ctx*)))
    (run-production-bot *ctx* #'update-handler)))

;; (main)
