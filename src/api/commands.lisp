;;;; commands.lisp - Command routing and dispatching

(in-package #:tg.api)

;;; ============================================================
;;; Command Definition
;;; ============================================================

(defclass command-handler ()
    ((name
      :initarg :name
      :reader command-name
      :type string
      :documentation "Command name without slash")
     (handler
      :initarg :handler
      :reader command-handler-fn
      :type function
      :documentation "Function (context message args) to handle command")
     (description
      :initarg :description
      :initform ""
      :reader command-description
      :type string))
  (:documentation "Represents a registered command handler."))

(defmethod print-object ((cmd command-handler) stream)
  (print-unreadable-object (cmd stream :type t)
    (format stream "/~a" (command-name cmd))))

;;; ============================================================
;;; Command Router
;;; ============================================================

(defclass command-router ()
    ((commands
      :initform (make-hash-table :test 'equal)
      :accessor router-commands)
     (default-handler
      :initarg :default
      :initform nil
      :accessor router-default)
     (unknown-command-handler
      :initarg :unknown
      :initform nil
      :accessor router-unknown))
  (:documentation "Routes messages to appropriate command handlers."))

(defun make-router (&key default unknown)
  "Create a new command router."
  (make-instance 'command-router :default default :unknown unknown))

;;; ============================================================
;;; Command Registration
;;; ============================================================

(defun register-command (router name handler &key description)
  "Register a command handler."
  (setf (gethash name (router-commands router))
    (make-instance 'command-handler
      :name name
      :handler handler
      :description (or description "")))
  router)

(defmacro defcommand (router name (&rest lambda-list) &body body)
  "Define a command handler with convenient syntax."
  `(register-command ,router ,name
                     (lambda ,lambda-list ,@body)))

;;; ============================================================
;;; Command Parsing
;;; ============================================================

(defun parse-command (text)
  "Parse command from message text. Returns (VALUES command args)."
  (when (and text (> (length text) 0) (char= (char text 0) #\/))
        (let* ((parts (split-string text #\Space))
               (cmd-part (first parts))
               (args (rest parts))
               (cmd-without-slash (subseq cmd-part 1))
               (at-pos (position #\@ cmd-without-slash)))
          (values (if at-pos
                      (subseq cmd-without-slash 0 at-pos)
                      cmd-without-slash)
            args))))

(defun split-string (string delimiter)
  "Split STRING by DELIMITER character."
  (loop for start = 0 then (1+ end)
        for end = (position delimiter string :start start)
        collect (subseq string start (or end (length string)))
        while end))

;;; ============================================================
;;; Routing
;;; ============================================================

(defun route-message (router context message)
  "Route a message to the appropriate handler."
  (let ((text (tg.types:message-text message)))
    (multiple-value-bind (command args) (parse-command text)
      (cond
       (command
         (let ((handler (gethash command (router-commands router))))
           (if handler
               (funcall (command-handler-fn handler) context message args)
               (when (router-unknown router)
                     (funcall (router-unknown router) context message command args)))))
       (t
         (when (router-default router)
               (funcall (router-default router) context message)))))))

;;; ============================================================
;;; Bot Commands API
;;; ============================================================

(defun set-my-commands (context commands &key scope language-code)
  "Set the bot's command list for BotFather menu."
  (let ((cmd-list (mapcar (lambda (cmd)
                            (etypecase cmd
                              (cons `(("command" . ,(car cmd))
                                      ("description" . ,(cdr cmd))))
                              (command-handler
                               `(("command" . ,(command-name cmd))
                                 ("description" . ,(command-description cmd))))))
                      commands)))
    (let ((params `(("commands" . ,cmd-list))))
      (when scope (push (cons "scope" scope) params))
      (when language-code (push (cons "language_code" language-code) params))
      (api-request context "setMyCommands" :params (nreverse params)))))

(defun get-my-commands (context &key scope language-code)
  "Get the current list of bot commands."
  (let ((params nil))
    (when scope (push (cons "scope" scope) params))
    (when language-code (push (cons "language_code" language-code) params))
    (api-request context "getMyCommands" :params (when params (nreverse params)))))

(defun delete-my-commands (context &key scope language-code)
  "Delete the bot's command list."
  (let ((params nil))
    (when scope (push (cons "scope" scope) params))
    (when language-code (push (cons "language_code" language-code) params))
    (api-request context "deleteMyCommands" :params (when params (nreverse params)))))

;;; ============================================================
;;; Convenience: Router-based Polling
;;; ============================================================

(defun run-bot (context router &key (timeout 30))
  "Run the bot with command routing."
  (poll-updates context
                (lambda (ctx update)
                  (let ((msg (tg.types:update-message update)))
                    (when msg (route-message router ctx msg))))
                :timeout timeout))
