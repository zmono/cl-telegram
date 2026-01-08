;;;; bt.lisp - Bordeaux-threads backend implementation

(in-package #:tg.backends)

;;; ============================================================
;;; Bordeaux-Threads Backend
;;; ============================================================

(defclass bt-backend ()
  ()
  (:documentation "Threading backend using Bordeaux-Threads."))

(defun make-thread-backend ()
  "Create a Bordeaux-Threads backend."
  (make-instance 'bt-backend))

(defmethod make-thread ((backend bt-backend) function &key name)
  "Create thread using Bordeaux-Threads."
  (bt:make-thread function :name (or name "tg-thread")))

(defmethod make-lock ((backend bt-backend) &key name)
  "Create lock using Bordeaux-Threads."
  (bt:make-lock (or name "tg-lock")))

(defmethod with-lock-held ((backend bt-backend) lock thunk)
  "Execute thunk with lock held."
  (bt:with-lock-held (lock)
    (funcall thunk)))

(defmethod make-condition-variable ((backend bt-backend) &key name)
  "Create condition variable using Bordeaux-Threads."
  (bt:make-condition-variable :name (or name "tg-cv")))

(defmethod condition-wait ((backend bt-backend) cv lock &key timeout)
  "Wait on condition variable."
  (bt:condition-wait cv lock :timeout timeout))

(defmethod condition-notify ((backend bt-backend) cv)
  "Notify one waiter."
  (bt:condition-notify cv))
