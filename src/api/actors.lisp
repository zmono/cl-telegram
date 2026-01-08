;;;; actors.lisp - Actor model for bot state management

(in-package #:tg.api)

;;; ============================================================
;;; Mailbox (message queue)
;;; ============================================================

(defclass mailbox ()
    ((queue :initform nil :accessor mailbox-queue)
     (lock :initform (bt:make-lock "mailbox") :reader mailbox-lock)
     (condition :initform (bt:make-condition-variable) :reader mailbox-condition))
  (:documentation "Thread-safe message queue for actors."))

(defun make-mailbox ()
  "Create a new mailbox."
  (make-instance 'mailbox))

(defun mailbox-send (mailbox message)
  "Send a message to the mailbox (non-blocking)."
  (bt:with-lock-held ((mailbox-lock mailbox))
    (setf (mailbox-queue mailbox)
      (nconc (mailbox-queue mailbox) (list message)))
    (bt:condition-notify (mailbox-condition mailbox))))

(defun mailbox-receive (mailbox &key timeout)
  "Receive a message from the mailbox (blocking)."
  (bt:with-lock-held ((mailbox-lock mailbox))
    (loop while (null (mailbox-queue mailbox))
          do (bt:condition-wait (mailbox-condition mailbox)
                                (mailbox-lock mailbox)))
    (pop (mailbox-queue mailbox))))

(defun mailbox-try-receive (mailbox)
  "Try to receive a message without blocking. Returns NIL if empty."
  (bt:with-lock-held ((mailbox-lock mailbox))
    (pop (mailbox-queue mailbox))))

;;; ============================================================
;;; Bot Actor
;;; ============================================================

(defclass bot-actor ()
    ((context :initarg :context :reader actor-context)
     (state :initarg :initial-state :initform nil :accessor actor-state)
     (mailbox :initform (make-mailbox) :reader actor-mailbox)
     (handlers :initarg :handlers :initform (make-hash-table :test 'eq) :accessor actor-handlers)
     (running-p :initform nil :accessor actor-running-p)
     (thread :initform nil :accessor actor-thread))
  (:documentation "Actor that processes messages with state."))

(defmethod print-object ((actor bot-actor) stream)
  (print-unreadable-object (actor stream :type t)
    (format stream "state=~a running=~a" (actor-state actor) (actor-running-p actor))))

;;; ============================================================
;;; Actor Lifecycle
;;; ============================================================

(defun actor-send (actor message)
  "Send a message to the actor."
  (mailbox-send (actor-mailbox actor) message))

(defun actor-start (actor)
  "Start the actor's message processing loop in a new thread."
  (when (actor-running-p actor)
        (error "Actor is already running"))
  (setf (actor-running-p actor) t)
  (setf (actor-thread actor)
    (bt:make-thread
      (lambda ()
        (unwind-protect
            (actor-loop actor)
          (setf (actor-running-p actor) nil)))
      :name "bot-actor")))

(defun actor-stop (actor)
  "Stop the actor gracefully."
  (setf (actor-running-p actor) nil)
  (actor-send actor :stop))

(defun actor-loop (actor)
  "Main processing loop for the actor."
  (loop while (actor-running-p actor)
        do (let ((msg (mailbox-receive (actor-mailbox actor))))
             (unless (eq msg :stop)
               (handle-actor-message actor msg)))))

(defun handle-actor-message (actor message)
  "Dispatch a message to the appropriate handler based on current state."
  (let ((state (actor-state actor)))
    (let ((handler (gethash state (actor-handlers actor))))
      (when handler
            (handler-case
                (let ((result (funcall handler (actor-context actor) actor message)))
                  (when result
                        (setf (actor-state actor) result)))
              (error (e)
                (format *error-output* "~&Actor error in state ~a: ~a~%" state e)))))))

;;; ============================================================
;;; Actor Definition Macro
;;; ============================================================

(defmacro define-bot-actor (name (&rest slots) &body handlers)
  "Define a bot actor class with state handlers.

SLOTS: Additional slots for the actor
HANDLERS: State handler definitions

Example:
  (define-bot-actor order-bot ((order-items nil))
    (:start (ctx actor msg)
      (reply ctx msg \"What would you like to order?\")
      :awaiting-item)
    (:awaiting-item (ctx actor msg)
      (push (message-text msg) (order-bot-order-items actor))
      (reply ctx msg \"Added! Anything else? (type 'done' to finish)\")
      (if (string= (message-text msg) \"done\")
          nil  ; End
          :awaiting-item)))"
  (let ((class-name name)
        (handler-forms nil))
    ;; Parse handlers into hash table setup
    (dolist (handler handlers)
      (let ((state (first handler))
            (lambda-list (second handler))
            (body (cddr handler)))
        (push `(setf (gethash ,state table) (lambda ,lambda-list ,@body))
              handler-forms)))
    `(progn
      (defclass ,class-name (bot-actor)
        ,(mapcar (lambda (slot)
                   (if (listp slot)
                       `(,(first slot) :initform ,(second slot) :accessor ,(intern (format nil "~a-~a" name (first slot))))
                       `(,slot :initform nil :accessor ,(intern (format nil "~a-~a" name slot)))))
             slots))
      (defun ,(intern (format nil "MAKE-~a" name)) (context &key (initial-state :start))
        (let ((table (make-hash-table :test 'eq)))
          ,@(nreverse handler-forms)
          (make-instance ',class-name
            :context context
            :initial-state initial-state
            :handlers table))))))

;;; ============================================================
;;; Actor Integration with Updates
;;; ============================================================

(defun run-actor-bot (actor &key (timeout 30))
  "Run an actor-based bot, forwarding updates to the actor."
  (actor-start actor)
  (unwind-protect
      (poll-updates (actor-context actor)
                    (lambda (ctx update)
                      (let ((msg (tg.types:update-message update)))
                        (when msg (actor-send actor msg))))
                    :timeout timeout)
    (actor-stop actor)))
