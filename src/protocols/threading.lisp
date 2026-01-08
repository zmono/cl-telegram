;;;; threading.lisp - Threading protocol definitions

(in-package #:tg.protocols)

;;; ============================================================
;;; Threading Protocol
;;; ============================================================

(defgeneric make-thread (backend function &key name)
  (:documentation "Create and start a new thread running FUNCTION.

BACKEND: Threading backend instance
FUNCTION: Zero-argument function to run in new thread
NAME: Optional thread name for debugging

Returns a thread object."))

(defgeneric make-lock (backend &key name)
  (:documentation "Create a mutual exclusion lock.

BACKEND: Threading backend instance
NAME: Optional lock name for debugging

Returns a lock object."))

(defgeneric with-lock-held (backend lock thunk)
  (:documentation "Execute THUNK with LOCK held.

BACKEND: Threading backend instance
LOCK: Lock object from MAKE-LOCK
THUNK: Zero-argument function

Returns the result of THUNK."))

(defgeneric make-condition-variable (backend &key name)
  (:documentation "Create a condition variable for thread signaling.

Returns a condition variable object."))

(defgeneric condition-wait (backend cv lock &key timeout)
  (:documentation "Wait on condition variable CV, releasing LOCK.

CV: Condition variable
LOCK: Lock to release while waiting
TIMEOUT: Optional timeout in seconds

Returns T if signaled, NIL if timeout."))

(defgeneric condition-notify (backend cv)
  (:documentation "Wake one thread waiting on CV."))
