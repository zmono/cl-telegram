;;;; update.lisp - Update type definition

(in-package #:tg.types)

;;; ============================================================
;;; Update Type
;;; ============================================================

(defclass update ()
  ((update-id
    :initarg :update-id
    :reader update-id
    :type integer
    :documentation "Unique update identifier")
   (message
    :initarg :message
    :initform nil
    :reader update-message
    :type (or message null)
    :documentation "New incoming message")
   (edited-message
    :initarg :edited-message
    :initform nil
    :reader update-edited-message
    :type (or message null)
    :documentation "Edited message")
   (callback-query
    :initarg :callback-query
    :initform nil
    :reader update-callback-query
    :documentation "Callback query from inline keyboard"))
  (:documentation "Represents an incoming update from Telegram."))

(defmethod print-object ((update update) stream)
  (print-unreadable-object (update stream :type t)
    (format stream "~d ~a"
            (update-id update)
            (cond
              ((update-message update) 
               (format nil "[message from ~a]"
                       (when (message-from (update-message update))
                         (user-first-name (message-from (update-message update))))))
              ((update-edited-message update) "[edited]")
              ((update-callback-query update) "[callback]")
              (t "[unknown]")))))

(defun update-p (object)
  "Return T if OBJECT is an UPDATE."
  (typep object 'update))

(defun make-update (&key update-id message edited-message callback-query)
  "Create an UPDATE instance."
  (make-instance 'update
                 :update-id update-id
                 :message message
                 :edited-message edited-message
                 :callback-query callback-query))

(defmethod from-json ((type (eql 'update)) data context)
  (make-update
   :update-id (getj data "update_id")
   :message (let ((msg-data (getj data "message")))
              (when msg-data
                (from-json 'message msg-data context)))
   :edited-message (let ((msg-data (getj data "edited_message")))
                     (when msg-data
                       (from-json 'message msg-data context)))
   :callback-query (getj data "callback_query"))) ; TODO: parse callback query type

(defmethod to-json ((update update) context)
  (let ((result (list (cons "update_id" (update-id update)))))
    (when (update-message update)
      (push (cons "message" (to-json (update-message update) context)) result))
    (when (update-edited-message update)
      (push (cons "edited_message" (to-json (update-edited-message update) context)) result))
    (nreverse result)))
