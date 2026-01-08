;;;; base.lisp - Base type utilities

(in-package #:tg.types)

;;; ============================================================
;;; JSON Conversion Protocol
;;; ============================================================

(defgeneric from-json (type data context)
  (:documentation "Convert JSON data to CLOS object of TYPE.

TYPE: Symbol naming the target type (e.g. 'user)
DATA: Alist from JSON parsing
CONTEXT: TG context (for backend access)"))

(defgeneric to-json (object context)
  (:documentation "Convert CLOS object to JSON-serializable form.

Returns alist suitable for JSON encoding."))

;;; ============================================================
;;; Utilities
;;; ============================================================

(defun getj (data key &optional default)
  "Get value from JSON alist by string key."
  (let ((pair (assoc key data :test #'string=)))
    (if pair (cdr pair) default)))

(defun getjk (data key &optional default)
  "Get value from JSON alist by keyword key (for plists from some parsers)."
  (let ((pair (assoc key data)))
    (if pair (cdr pair) default)))
