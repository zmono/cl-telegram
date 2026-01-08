;;;; logging.lisp - Logging protocol definitions

(in-package #:cl-observability)

;;; ============================================================
;;; Log Levels
;;; ============================================================

(defparameter *log-levels*
  '(:debug 0 :info 1 :warn 2 :error 3)
  "Log levels with their numeric priorities.")

(defun log-level-priority (level)
  "Get numeric priority for LOG level."
  (getf *log-levels* level 1))

;;; ============================================================
;;; Logging Protocol
;;; ============================================================

(defgeneric log-message (backend level message &rest args)
  (:documentation "Log a message at LEVEL.

LEVEL: One of :debug, :info, :warn, :error
MESSAGE: Format string
ARGS: Format arguments

The MESSAGE and ARGS work like FORMAT: (format nil message args...)"))

;;; ============================================================
;;; Convenience Macros
;;; ============================================================

(defmacro log-debug (backend message &rest args)
  "Log at DEBUG level."
  `(log-message ,backend :debug ,message ,@args))

(defmacro log-info (backend message &rest args)
  "Log at INFO level."
  `(log-message ,backend :info ,message ,@args))

(defmacro log-warn (backend message &rest args)
  "Log at WARN level."
  `(log-message ,backend :warn ,message ,@args))

(defmacro log-error (backend message &rest args)
  "Log at ERROR level."
  `(log-message ,backend :error ,message ,@args))
