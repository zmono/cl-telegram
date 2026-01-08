;;;; user.lisp - User type definition

(in-package #:tg.types)

;;; ============================================================
;;; User Type
;;; ============================================================

(defclass user ()
  ((id
    :initarg :id
    :reader user-id
    :type integer
    :documentation "Unique identifier for this user")
   (is-bot
    :initarg :is-bot
    :reader user-bot-p
    :type boolean
    :documentation "True if this user is a bot")
   (first-name
    :initarg :first-name
    :reader user-first-name
    :type string
    :documentation "User's first name")
   (last-name
    :initarg :last-name
    :initform nil
    :reader user-last-name
    :type (or string null)
    :documentation "User's last name (optional)")
   (username
    :initarg :username
    :initform nil
    :reader user-username
    :type (or string null)
    :documentation "User's username (optional)")
   (language-code
    :initarg :language-code
    :initform nil
    :reader user-language-code
    :type (or string null)
    :documentation "IETF language tag (optional)"))
  (:documentation "Represents a Telegram user or bot."))

(defmethod print-object ((user user) stream)
  (print-unreadable-object (user stream :type t)
    (format stream "~a~@[ @~a~]~:[~; (bot)~]"
            (user-first-name user)
            (user-username user)
            (user-bot-p user))))

(defun user-p (object)
  "Return T if OBJECT is a USER."
  (typep object 'user))

(defun make-user (&key id is-bot first-name last-name username language-code)
  "Create a USER instance."
  (make-instance 'user
                 :id id
                 :is-bot is-bot
                 :first-name first-name
                 :last-name last-name
                 :username username
                 :language-code language-code))

(defmethod from-json ((type (eql 'user)) data context)
  (declare (ignore context))
  (make-user :id (getj data "id")
             :is-bot (getj data "is_bot")
             :first-name (getj data "first_name")
             :last-name (getj data "last_name")
             :username (getj data "username")
             :language-code (getj data "language_code")))

(defmethod to-json ((user user) context)
  (declare (ignore context))
  (let ((result (list (cons "id" (user-id user))
                      (cons "is_bot" (user-bot-p user))
                      (cons "first_name" (user-first-name user)))))
    (when (user-last-name user)
      (push (cons "last_name" (user-last-name user)) result))
    (when (user-username user)
      (push (cons "username" (user-username user)) result))
    (when (user-language-code user)
      (push (cons "language_code" (user-language-code user)) result))
    (nreverse result)))
