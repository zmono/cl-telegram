;;;; conversations.lisp - Conversation state management

(in-package #:tg.api)

;;; ============================================================
;;; Conversation State
;;; ============================================================

(defclass conversation ()
    ((chat-id :initarg :chat-id :reader conversation-chat-id :type integer)
     (user-id :initarg :user-id :initform nil :reader conversation-user-id)
     (state :initarg :state :initform :initial :accessor conversation-state)
     (data :initarg :data :initform (make-hash-table :test 'equal) :accessor conversation-data)
     (last-activity :initform (get-universal-time) :accessor conversation-last-activity)
     (timeout :initarg :timeout :initform 3600 :reader conversation-timeout))
  (:documentation "Represents a stateful conversation with a user."))

(defmethod print-object ((conv conversation) stream)
  (print-unreadable-object (conv stream :type t)
    (format stream "chat=~a state=~a" (conversation-chat-id conv) (conversation-state conv))))

;;; ============================================================
;;; Conversation Manager
;;; ============================================================

(defclass conversation-manager ()
    ((conversations :initform (make-hash-table :test 'equal) :accessor manager-conversations)
     (handlers :initform (make-hash-table :test 'eq) :accessor manager-handlers)
     (default-timeout :initarg :timeout :initform 3600 :reader manager-timeout)
     (lock :initform (bt:make-lock "conversation-manager") :reader manager-lock))
  (:documentation "Manages multiple concurrent conversations."))

(defun make-conversation-manager (&key (timeout 3600))
  "Create a new conversation manager."
  (make-instance 'conversation-manager :timeout timeout))

;;; ============================================================
;;; Conversation Access
;;; ============================================================

(defun conversation-key (chat-id &optional user-id)
  (cons chat-id user-id))

(defun get-conversation (manager chat-id &key user-id create)
  "Get or create a conversation."
  (bt:with-lock-held ((manager-lock manager))
    (let* ((key (conversation-key chat-id user-id))
           (conv (gethash key (manager-conversations manager))))
      (cond
       (conv
         (setf (conversation-last-activity conv) (get-universal-time))
         conv)
       (create
         (let ((new-conv (make-instance 'conversation
                           :chat-id chat-id :user-id user-id
                           :timeout (manager-timeout manager))))
           (setf (gethash key (manager-conversations manager)) new-conv)
           new-conv))
       (t nil)))))

(defun end-conversation (manager chat-id &key user-id)
  "End and remove a conversation."
  (bt:with-lock-held ((manager-lock manager))
    (remhash (conversation-key chat-id user-id) (manager-conversations manager))))

;;; ============================================================
;;; State Handlers
;;; ============================================================

(defun register-state-handler (manager state handler)
  "Register a handler for a conversation state."
  (setf (gethash state (manager-handlers manager)) handler)
  manager)

(defmacro defstate (manager state (&rest lambda-list) &body body)
  "Define a state handler. BODY should return the next state or NIL to end."
  `(register-state-handler ,manager ,state (lambda ,lambda-list ,@body)))

;;; ============================================================
;;; Message Handling
;;; ============================================================

(defun handle-conversation-message (manager context message)
  "Handle a message in the conversation system. Returns T if handled."
  (let* ((chat-id (tg.types:chat-id (tg.types:message-chat message)))
         (user-id (let ((from (tg.types:message-from message)))
                    (when from (tg.types:user-id from))))
         (conv (get-conversation manager chat-id :user-id user-id)))
    (when conv
          (let ((handler (gethash (conversation-state conv) (manager-handlers manager))))
            (when handler
                  (let ((next-state (funcall handler context conv message)))
                    (if next-state
                        (setf (conversation-state conv) next-state)
                        (end-conversation manager chat-id :user-id user-id)))
                  t)))))

(defun start-conversation (manager context message initial-state)
  "Start a new conversation for a message."
  (let* ((chat-id (tg.types:chat-id (tg.types:message-chat message)))
         (user-id (let ((from (tg.types:message-from message)))
                    (when from (tg.types:user-id from))))
         (conv (get-conversation manager chat-id :user-id user-id :create t)))
    (setf (conversation-state conv) initial-state)
    (handle-conversation-message manager context message)
    conv))

;;; ============================================================
;;; Conversation Data Helpers
;;; ============================================================

(defun conv-get (conversation key &optional default)
  "Get a value from conversation data."
  (gethash key (conversation-data conversation) default))

(defun (setf conv-get) (value conversation key)
  "Set a value in conversation data."
  (setf (gethash key (conversation-data conversation)) value))

(defun conv-clear (conversation)
  "Clear all conversation data."
  (clrhash (conversation-data conversation)))

;;; ============================================================
;;; Cleanup
;;; ============================================================

(defun cleanup-stale-conversations (manager)
  "Remove conversations that have exceeded their timeout."
  (let ((now (get-universal-time))
        (removed 0))
    (bt:with-lock-held ((manager-lock manager))
      (maphash (lambda (key conv)
                 (when (> (- now (conversation-last-activity conv))
                          (conversation-timeout conv))
                       (remhash key (manager-conversations manager))
                       (incf removed)))
               (manager-conversations manager)))
    removed))
