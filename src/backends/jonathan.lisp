;;;; jonathan.lisp - Jonathan JSON backend implementation

(in-package #:tg.backends)

;;; ============================================================
;;; Jonathan Backend
;;; ============================================================

(defclass jonathan-backend ()
  ()
  (:documentation "JSON backend using Jonathan (fast JSON library)."))

(defun make-json-backend ()
  "Create a Jonathan JSON backend."
  (make-instance 'jonathan-backend))

(defmethod json-encode ((backend jonathan-backend) object &key stream)
  "Encode OBJECT to JSON using Jonathan."
  (let ((json (jonathan:to-json 
               (convert-to-jonathan-format object))))
    (if stream
        (progn (write-string json stream) nil)
        json)))

(defun alist-p (object)
  "Check if OBJECT is an alist (list of cons cells with string keys)."
  (and (listp object)
       (consp object)
       (consp (car object))
       (stringp (caar object))))

(defun convert-to-jonathan-format (object)
  "Convert Lisp object to format Jonathan expects.
   Alists with string keys become hash tables (JSON objects).
   Lists become arrays. Strings pass through unchanged."
  (cond
    ((null object) :null)
    ((eq object t) t)
    ((eq object :false) :false)
    ((stringp object) object)
    ((numberp object) object)
    ((keywordp object) (string-downcase (symbol-name object)))
    ((symbolp object) (string-downcase (symbol-name object)))
    ((hash-table-p object)
     ;; Convert hash table values recursively
     (let ((new-ht (make-hash-table :test 'equal)))
       (maphash (lambda (k v)
                  (setf (gethash (if (stringp k) k (string-downcase (princ-to-string k))) new-ht)
                        (convert-to-jonathan-format v)))
                object)
       new-ht))
    ((alist-p object)
     ;; Convert alist to hash table for Jonathan
     (let ((ht (make-hash-table :test 'equal)))
       (dolist (pair object)
         (setf (gethash (car pair) ht)
               (convert-to-jonathan-format (cdr pair))))
       ht))
    ((listp object)
     ;; Regular list -> JSON array
     (mapcar #'convert-to-jonathan-format object))
    ((vectorp object)
     ;; Vector -> JSON array (convert to list)
     (map 'list #'convert-to-jonathan-format object))
    (t object)))

(defmethod json-decode ((backend jonathan-backend) source &key key-fn)
  "Decode JSON using Jonathan."
  (let* ((json-string (etypecase source
                        (string source)
                        (stream (with-output-to-string (out)
                                  (loop for line = (read-line source nil)
                                        while line
                                        do (write-line line out))))))
         (result (jonathan:parse json-string :as :alist)))
    (if key-fn
        (convert-keys result key-fn)
        result)))

(defun convert-keys (object key-fn)
  "Recursively convert keys in parsed JSON using KEY-FN."
  (typecase object
    (cons
     (if (and (consp (car object))
              (stringp (caar object)))
         ;; Alist
         (loop for (key . value) in object
               collect (cons (funcall key-fn key)
                            (convert-keys value key-fn)))
         ;; List/array
         (mapcar (lambda (x) (convert-keys x key-fn)) object)))
    (otherwise object)))
