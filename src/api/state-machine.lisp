;;;; state-machine.lisp - State machine DSL for bot conversations

(in-package #:tg.api)

;;; ============================================================
;;; State Machine Definition
;;; ============================================================

(defclass state-machine ()
    ((name :initarg :name :reader sm-name)
     (current-state :initarg :initial :accessor sm-current-state)
     (states :initarg :states :reader sm-states)
     (data :initform (make-hash-table :test 'equal) :accessor sm-data)
     (on-error :initarg :on-error :initform nil :reader sm-on-error))
  (:documentation "A state machine for managing conversation flow."))

(defmethod print-object ((sm state-machine) stream)
  (print-unreadable-object (sm stream :type t)
    (format stream "~a state=~a" (sm-name sm) (sm-current-state sm))))

;;; ============================================================
;;; State Definition
;;; ============================================================

(defclass machine-state ()
    ((name :initarg :name :reader state-name)
     (on-enter :initarg :on-enter :initform nil :reader state-on-enter)
     (on-message :initarg :on-message :reader state-on-message)
     (on-exit :initarg :on-exit :initform nil :reader state-on-exit))
  (:documentation "A single state in the state machine."))

;;; ============================================================
;;; State Machine DSL
;;; ============================================================

(defmacro define-state-machine (name (&rest options) &body state-defs)
  "Define a state machine for conversation flow.

OPTIONS:
  :initial STATE - Initial state (default: first state)

STATE-DEFS: List of state definitions
  (STATE-NAME
    (on-message (msg) BODY...)
    (on-enter () BODY...)  ; optional
    (on-exit () BODY...))  ; optional

BODY should use (transition STATE) to change states, or return NIL to end.
Use (sm-get KEY) and (sm-set KEY VALUE) for persistent data.

Example:
  (define-state-machine order-flow ()
    (:start
      (on-message (ctx msg)
        (reply ctx msg \"What would you like to order?\")
        (transition :awaiting-item)))
    (:awaiting-item
      (on-message (ctx msg)
        (sm-set \"item\" (message-text msg))
        (reply ctx msg (format nil \"How many ~a?\" (sm-get \"item\")))
        (transition :awaiting-quantity)))
    (:awaiting-quantity
      (on-message (ctx msg)
        (sm-set \"quantity\" (message-text msg))
        (reply ctx msg (format nil \"Order: ~a x ~a. Confirm? (yes/no)\"
                               (sm-get \"quantity\") (sm-get \"item\")))
        (transition :confirming))))"
  (let* ((initial-state (or (getf options :initial) (caar state-defs)))
         (state-forms nil))
    (dolist (state-def state-defs)
      (let ((state-name (first state-def))
            (handlers (rest state-def)))
        (let ((on-enter nil) (on-message nil) (on-exit nil))
          (dolist (h handlers)
            (case (first h)
              (on-enter (setf on-enter `(lambda ,(second h) ,@(cddr h))))
              (on-message (setf on-message `(lambda ,(second h) ,@(cddr h))))
              (on-exit (setf on-exit `(lambda ,(second h) ,@(cddr h))))))
          (push `(,state-name . (make-instance 'machine-state
                                  :name ,state-name
                                  :on-enter ,on-enter
                                  :on-message ,(or on-message '(lambda (ctx msg) nil))
                                  :on-exit ,on-exit))
                state-forms))))
    `(defun ,name ()
       (let ((states (make-hash-table :test 'eq)))
         ,@(mapcar (lambda (sf)
                     `(setf (gethash ,(car sf) states) ,(cdr sf)))
               (nreverse state-forms))
         (make-instance 'state-machine
           :name ',name
           :initial ,initial-state
           :states states)))))

;;; ============================================================
;;; State Machine Execution
;;; ============================================================

;; Dynamic variables for use in state handlers
(defvar *current-sm* nil "Current state machine during handler execution")
(defvar *next-state* nil "Next state to transition to")

(defun transition (state)
  "Transition to a new state. Use within state handlers."
  (setf *next-state* state))

(defun sm-get (key &optional default)
  "Get a value from the state machine's data store."
  (gethash key (sm-data *current-sm*) default))

(defun sm-set (key value)
  "Set a value in the state machine's data store."
  (setf (gethash key (sm-data *current-sm*)) value))

(defun sm-clear ()
  "Clear all data from the state machine."
  (clrhash (sm-data *current-sm*)))

(defun sm-process-message (sm context message)
  "Process a message through the state machine. Returns T if handled."
  (let* ((state-obj (gethash (sm-current-state sm) (sm-states sm))))
    (when state-obj
          (let ((*current-sm* sm)
                (*next-state* nil))
            (handler-case
                (progn
                 (funcall (state-on-message state-obj) context message)
                 (when *next-state*
                       ;; Exit current state
                       (when (state-on-exit state-obj)
                             (funcall (state-on-exit state-obj)))
                       ;; Enter new state
                       (setf (sm-current-state sm) *next-state*)
                       (let ((new-state-obj (gethash *next-state* (sm-states sm))))
                         (when (and new-state-obj (state-on-enter new-state-obj))
                               (funcall (state-on-enter new-state-obj)))))
                 t)
              (error (e)
                (if (sm-on-error sm)
                    (funcall (sm-on-error sm) e)
                    (format *error-output* "~&State machine error: ~a~%" e))
                nil))))))

;;; ============================================================
;;; State Machine Manager
;;; ============================================================

(defclass sm-manager ()
    ((machines :initform (make-hash-table :test 'equal) :accessor manager-machines)
     (factory :initarg :factory :reader manager-factory)
     (lock :initform (bt:make-lock "sm-manager") :reader manager-lock))
  (:documentation "Manages state machines per chat/user."))

(defun make-sm-manager (factory-fn)
  "Create a state machine manager. FACTORY-FN is called to create new machines."
  (make-instance 'sm-manager :factory factory-fn))

(defun sm-manager-get (manager chat-id &key user-id create)
  "Get or create a state machine for a chat/user."
  (let ((key (cons chat-id user-id)))
    (bt:with-lock-held ((manager-lock manager))
      (or (gethash key (manager-machines manager))
          (when create
                (let ((sm (funcall (manager-factory manager))))
                  (setf (gethash key (manager-machines manager)) sm)
                  sm))))))

(defun sm-manager-remove (manager chat-id &key user-id)
  "Remove a state machine."
  (bt:with-lock-held ((manager-lock manager))
    (remhash (cons chat-id user-id) (manager-machines manager))))

(defun sm-manager-handle (manager context message &key create)
  "Handle a message, routing to the appropriate state machine."
  (let* ((chat-id (tg.types:chat-id (tg.types:message-chat message)))
         (user-id (let ((from (tg.types:message-from message)))
                    (when from (tg.types:user-id from))))
         (sm (sm-manager-get manager chat-id :user-id user-id :create create)))
    (when sm
          (sm-process-message sm context message))))
