;;;; chat.lisp - Chat type definition

(in-package #:tg.types)

;;; ============================================================
;;; Chat Type
;;; ============================================================

(defclass chat ()
  ((id
    :initarg :id
    :reader chat-id
    :type integer
    :documentation "Unique identifier for this chat")
   (type
    :initarg :type
    :reader chat-type
    :type keyword
    :documentation "Type: :private, :group, :supergroup, or :channel")
   (title
    :initarg :title
    :initform nil
    :reader chat-title
    :type (or string null)
    :documentation "Title for groups, supergroups, channels")
   (username
    :initarg :username
    :initform nil
    :reader chat-username
    :type (or string null)
    :documentation "Username for private chats, supergroups, channels")
   (first-name
    :initarg :first-name
    :initform nil
    :reader chat-first-name
    :type (or string null)
    :documentation "First name for private chats")
   (last-name
    :initarg :last-name
    :initform nil
    :reader chat-last-name
    :type (or string null)
    :documentation "Last name for private chats"))
  (:documentation "Represents a Telegram chat."))

(defmethod print-object ((chat chat) stream)
  (print-unreadable-object (chat stream :type t)
    (format stream "~a ~a~@[ @~a~]"
            (chat-type chat)
            (or (chat-title chat) (chat-first-name chat) (chat-id chat))
            (chat-username chat))))

(defun chat-p (object)
  "Return T if OBJECT is a CHAT."
  (typep object 'chat))

(defun chat-private-p (chat)
  "Return T if CHAT is a private chat."
  (eq (chat-type chat) :private))

(defun chat-group-p (chat)
  "Return T if CHAT is a group."
  (eq (chat-type chat) :group))

(defun chat-supergroup-p (chat)
  "Return T if CHAT is a supergroup."
  (eq (chat-type chat) :supergroup))

(defun chat-channel-p (chat)
  "Return T if CHAT is a channel."
  (eq (chat-type chat) :channel))

(defun make-chat (&key id type title username first-name last-name)
  "Create a CHAT instance."
  (make-instance 'chat
                 :id id
                 :type type
                 :title title
                 :username username
                 :first-name first-name
                 :last-name last-name))

(defun %parse-chat-type (type-string)
  "Convert chat type string to keyword."
  (cond
    ((string= type-string "private") :private)
    ((string= type-string "group") :group)
    ((string= type-string "supergroup") :supergroup)
    ((string= type-string "channel") :channel)
    (t (intern (string-upcase type-string) :keyword))))

(defmethod from-json ((type (eql 'chat)) data context)
  (declare (ignore context))
  (make-chat :id (getj data "id")
             :type (%parse-chat-type (getj data "type"))
             :title (getj data "title")
             :username (getj data "username")
             :first-name (getj data "first_name")
             :last-name (getj data "last_name")))

(defmethod to-json ((chat chat) context)
  (declare (ignore context))
  (let ((result (list (cons "id" (chat-id chat))
                      (cons "type" (string-downcase (symbol-name (chat-type chat)))))))
    (when (chat-title chat)
      (push (cons "title" (chat-title chat)) result))
    (when (chat-username chat)
      (push (cons "username" (chat-username chat)) result))
    (nreverse result)))
