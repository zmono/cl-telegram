;;;; message.lisp - Message type definition

(in-package #:tg.types)

;;; ============================================================
;;; Message Type
;;; ============================================================

(defclass message ()
    ((message-id
      :initarg :message-id
      :reader message-id
      :type integer
      :documentation "Unique message identifier within chat")
     (from
      :initarg :from
      :initform nil
      :reader message-from
      :type (or user null)
      :documentation "Sender (may be nil for channel posts)")
     (chat
      :initarg :chat
      :reader message-chat
      :type chat
      :documentation "Chat the message belongs to")
     (date
      :initarg :date
      :reader message-date
      :type integer
      :documentation "Unix timestamp when sent")
     (text
      :initarg :text
      :initform nil
      :reader message-text
      :type (or string null)
      :documentation "Message text (for text messages)")
     (reply-to-message
      :initarg :reply-to-message
      :initform nil
      :reader message-reply-to-message
      :type (or message null)
      :documentation "Message being replied to")
     (document
      :initarg :document
      :initform nil
      :reader message-document
      :type (or document null)
      :documentation "Document object")
     (photo
      :initarg :photo
      :initform nil
      :reader message-photo
      :type list
      :documentation "List of PhotoSize objects"))
  (:documentation "Represents a Telegram message."))

(defmethod print-object ((msg message) stream)
  (print-unreadable-object (msg stream :type t)
    (format stream "~d~@[ from ~a~]~@[: ~a~]"
      (message-id msg)
      (when (message-from msg)
            (user-first-name (message-from msg)))
      (when (message-text msg)
            (if (> (length (message-text msg)) 30)
                (format nil "~a..." (subseq (message-text msg) 0 30))
                (message-text msg))))))

(defun message-p (object)
  "Return T if OBJECT is a MESSAGE."
  (typep object 'message))

(defun make-message (&key message-id from chat date text document photo reply-to-message)
  "Create a MESSAGE instance."
  (make-instance 'message
    :message-id message-id
  :from from
    :chat chat
    :date date
    :text text
    :document document
    :photo photo
    :reply-to-message reply-to-message))

(defmethod from-json ((type (eql 'message)) data context)
  (make-message
   :message-id (getj data "message_id")
 :from (let ((from-data (getj data "from")))
         (when from-data
               (from-json 'user from-data context)))
   :chat (from-json 'chat (getj data "chat") context)
   :date (getj data "date")
   :text (getj data "text")
   :document (when (getj data "document")
                   (from-json 'document (getj data "document") context))
   :photo (when (getj data "photo")
                (mapcar (lambda (p) (from-json 'photo-size p context))
                    (getj data "photo")))
   :reply-to-message (let ((reply-data (getj data "reply_to_message")))
                       (when reply-data
                             (from-json 'message reply-data context)))))

(defmethod to-json ((msg message) context)
  (let ((result (list (cons "message_id" (message-id msg))
                      (cons "chat" (to-json (message-chat msg) context))
                      (cons "date" (message-date msg)))))
    (when (message-from msg)
          (push (cons "from" (to-json (message-from msg) context)) result))
    (when (message-text msg)
          (push (cons "text" (message-text msg)) result))
    (nreverse result)))
