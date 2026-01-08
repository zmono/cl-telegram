;;;; dexador.lisp - Dexador HTTP backend implementation

(in-package #:tg.backends)

;;; ============================================================
;;; Dexador Backend
;;; ============================================================

(defclass dexador-backend ()
  ((read-timeout
    :initarg :read-timeout
    :initform 30
    :accessor backend-read-timeout)
   (connect-timeout
    :initarg :connect-timeout
    :initform 10
    :accessor backend-connect-timeout))
  (:documentation "HTTP backend using Dexador."))

(defun make-http-backend (&key (read-timeout 30) (connect-timeout 10))
  "Create a Dexador HTTP backend."
  (make-instance 'dexador-backend
                 :read-timeout read-timeout
                 :connect-timeout connect-timeout))

(defmethod http-request ((backend dexador-backend) method url 
                         &key headers body timeout)
  "Perform HTTP request using Dexador."
  (multiple-value-bind (response-body status response-headers)
      (dex:request url
                   :method method
                   :headers headers
                   :content body
                   :read-timeout (or timeout (backend-read-timeout backend))
                   :connect-timeout (backend-connect-timeout backend))
    (values (if (typep response-body '(vector (unsigned-byte 8)))
                (babel:octets-to-string response-body :encoding :utf-8)
                response-body)
            status
            response-headers)))

(defmethod http-request-async ((backend dexador-backend) method url callback
                               &key headers body timeout)
  "Async request (runs in thread for Dexador which doesn't have native async)."
  (bt:make-thread
   (lambda ()
     (handler-case
         (multiple-value-bind (body status headers)
             (http-request backend method url
                          :headers headers :body body :timeout timeout)
           (funcall callback body status headers nil))
       (error (e)
         (funcall callback nil nil nil e))))
   :name "dex-async-request"))

(defmethod http-download ((backend dexador-backend) url destination
                          &key headers progress-callback)
  "Download file using Dexador."
  (declare (ignore progress-callback)) ; Dexador doesn't support progress
  (let ((body (dex:get url 
                       :headers headers
                       :force-binary t)))
    (etypecase destination
      (pathname
       (with-open-file (out destination 
                            :direction :output 
                            :if-exists :supersede
                            :element-type '(unsigned-byte 8))
         (write-sequence body out))
       destination)
      (stream
       (write-sequence body destination)
       t))))

(defmethod http-upload ((backend dexador-backend) url source
                        &key headers filename content-type)
  "Upload file using Dexador multipart."
  (let ((actual-filename (or filename
                             (when (pathnamep source)
                               (file-namestring source))))
        (actual-content-type (or content-type "application/octet-stream")))
    (multiple-value-bind (body status headers)
        (dex:post url
                  :headers headers
                  :content `(("file" . ,(if (pathnamep source)
                                            source
                                            ;; For streams, read into octets
                                            (let ((seq (make-array 
                                                        (file-length source)
                                                        :element-type '(unsigned-byte 8))))
                                              (read-sequence seq source)
                                              seq))))
                  :force-binary nil)
      (values body status headers))))
