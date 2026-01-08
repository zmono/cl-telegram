;;;; json.lisp - JSON protocol definitions

(in-package #:tg.protocols)

;;; ============================================================
;;; JSON Protocol
;;; ============================================================

(defgeneric json-encode (backend object &key stream)
  (:documentation "Encode OBJECT to JSON.

BACKEND: JSON backend instance
OBJECT: Lisp object to encode
  - NIL -> null
  - T -> true
  - :false -> false
  - Numbers -> numbers
  - Strings -> strings
  - Lists (plists with keyword keys) -> objects
  - Vectors -> arrays
  - Hash tables -> objects
STREAM: If provided, write to stream and return nil
        Otherwise, return JSON string"))

(defgeneric json-decode (backend source &key key-fn)
  (:documentation "Decode JSON from SOURCE.

BACKEND: JSON backend instance
SOURCE: String or stream containing JSON
KEY-FN: Function to transform object keys (default: identity)
        Common choices:
        - #'identity (strings as-is)
        - #'alexandria:make-keyword (to keywords)
        - (lambda (k) (intern (string-upcase k) :keyword))

Returns Lisp object:
  - null -> NIL
  - true -> T
  - false -> NIL (use :false-value in some backends)
  - numbers -> numbers
  - strings -> strings
  - objects -> hash tables or plists (backend-dependent)
  - arrays -> vectors or lists (backend-dependent)"))
