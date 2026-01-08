;;;; mocks.lisp - Mock backends for testing

(in-package #:tg/tests)

;;; ============================================================
;;; Mock HTTP Backend
;;; ============================================================

(defclass mock-http-backend ()
  ((responses
    :initform nil
    :accessor mock-responses
    :documentation "Queue of (status body) responses to return")
   (requests
    :initform nil
    :accessor mock-requests
    :documentation "List of recorded (method url headers body) requests")))

(defun make-mock-http (&rest responses)
  "Create mock HTTP backend with queued responses.
   Each response is (status body-string)."
  (let ((backend (make-instance 'mock-http-backend)))
    (setf (mock-responses backend) (copy-list responses))
    backend))

(defun mock-add-response (backend status body)
  "Add a response to the mock queue."
  (setf (mock-responses backend)
        (append (mock-responses backend) (list (list status body)))))

(defun mock-last-request (backend)
  "Get the most recent request."
  (car (mock-requests backend)))

(defmethod tg.protocols:http-request ((backend mock-http-backend) method url
                                       &key headers body timeout)
  (declare (ignore timeout))
  ;; Record request
  (push (list method url headers body) (mock-requests backend))
  ;; Return queued response
  (let ((response (pop (mock-responses backend))))
    (if response
        (values (second response) (first response) nil)
        (values "{\"ok\":true,\"result\":{}}" 200 nil))))

;;; ============================================================
;;; Mock JSON Backend (uses real Jonathan but records calls)
;;; ============================================================

(defclass mock-json-backend (tg.backends:jonathan-backend)
  ((encode-calls :initform nil :accessor mock-encode-calls)
   (decode-calls :initform nil :accessor mock-decode-calls)))

(defun make-mock-json ()
  (make-instance 'mock-json-backend))

;;; ============================================================
;;; Test Context Helper
;;; ============================================================

(defun make-test-context (&key (responses nil))
  "Create a context with mock backends for testing."
  (let ((http (apply #'make-mock-http responses)))
    (make-instance 'tg.api:tg-context
                   :token "TEST_TOKEN_123456789"
                   :api-url "https://api.telegram.org"
                   :http-backend http
                   :json-backend (tg.backends:make-json-backend)
                   :thread-backend (tg.backends:make-thread-backend)
                   :timeout 30)))

;;; ============================================================
;;; Test Fixtures
;;; ============================================================

(defparameter *test-user-json*
  "{\"ok\":true,\"result\":{\"id\":123,\"is_bot\":true,\"first_name\":\"TestBot\",\"username\":\"test_bot\"}}"
  "Sample getMe response")

(defparameter *test-message-json*
  "{\"ok\":true,\"result\":{\"message_id\":1,\"from\":{\"id\":123,\"is_bot\":false,\"first_name\":\"Alice\"},\"chat\":{\"id\":456,\"type\":\"private\",\"first_name\":\"Alice\"},\"date\":1234567890,\"text\":\"Hello\"}}"
  "Sample sendMessage response")

(defparameter *test-updates-json*
  "{\"ok\":true,\"result\":[{\"update_id\":1,\"message\":{\"message_id\":1,\"from\":{\"id\":123,\"is_bot\":false,\"first_name\":\"Alice\"},\"chat\":{\"id\":456,\"type\":\"private\"},\"date\":1234567890,\"text\":\"Hello\"}}]}"
  "Sample getUpdates response")

;;; ============================================================
;;; with-mock-telegram Macro
;;; ============================================================

(defmacro with-mock-telegram ((ctx-var &rest responses) &body body)
  "Execute BODY with CTX-VAR bound to a mock context.
   RESPONSES are (status body) pairs.
   
   Example:
     (with-mock-telegram (ctx (200 *test-user-json*))
       (get-me ctx))"
  `(let ((,ctx-var (make-test-context :responses (list ,@responses))))
     ,@body))
