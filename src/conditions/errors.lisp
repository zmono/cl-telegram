;;;; errors.lisp - Condition types for Telegram API errors

(in-package #:tg.conditions)

;;; ============================================================
;;; Base Condition
;;; ============================================================

(define-condition tg-error (error)
  ((message :initarg :message
            :initform nil
            :reader tg-error-message))
  (:report (lambda (c stream)
             (format stream "TG Error: ~a" (tg-error-message c))))
  (:documentation "Base condition for all TG errors."))

;;; ============================================================
;;; API Errors (from Telegram)
;;; ============================================================

(define-condition tg-api-error (tg-error)
  ((code :initarg :code
         :reader tg-api-error-code
         :type integer)
   (description :initarg :description
                :reader tg-api-error-description
                :type string))
  (:report (lambda (c stream)
             (format stream "Telegram API Error ~d: ~a"
                     (tg-api-error-code c)
                     (tg-api-error-description c))))
  (:documentation "Error returned by Telegram API."))

;;; Specific API error types

(define-condition tg-bad-request (tg-api-error)
  ()
  (:documentation "400 Bad Request - invalid parameters."))

(define-condition tg-unauthorized (tg-api-error)
  ()
  (:documentation "401 Unauthorized - invalid bot token."))

(define-condition tg-forbidden (tg-api-error)
  ()
  (:documentation "403 Forbidden - bot doesn't have permission."))

(define-condition tg-not-found (tg-api-error)
  ()
  (:documentation "404 Not Found - resource doesn't exist."))

(define-condition tg-too-many-requests (tg-api-error)
  ((retry-after :initarg :retry-after
                :reader tg-too-many-requests-retry-after
                :type integer
                :documentation "Seconds to wait before retry"))
  (:report (lambda (c stream)
             (format stream "Rate limited. Retry after ~d seconds."
                     (tg-too-many-requests-retry-after c))))
  (:documentation "429 Too Many Requests - rate limited."))

(define-condition tg-server-error (tg-api-error)
  ()
  (:documentation "5xx Server Error - Telegram internal error."))

;;; ============================================================
;;; Network Errors
;;; ============================================================

(define-condition tg-network-error (tg-error)
  ((cause :initarg :cause
          :reader tg-network-error-cause
          :documentation "Underlying network error"))
  (:report (lambda (c stream)
             (format stream "Network error: ~a"
                     (tg-network-error-cause c))))
  (:documentation "Network-level error (connection failed, etc)."))

(define-condition tg-timeout (tg-network-error)
  ((timeout :initarg :timeout
            :reader tg-timeout-value
            :type real))
  (:report (lambda (c stream)
             (format stream "Request timed out after ~,1f seconds"
                     (tg-timeout-value c))))
  (:documentation "Request timed out."))

;;; ============================================================
;;; Restarts
;;; ============================================================

(defun %define-restarts ()
  "Documentation for available restarts.
  
RETRY - Retry the failed operation
USE-VALUE - Use a provided value instead
SKIP - Skip this operation and continue"
  nil)

;;; ============================================================
;;; Error Constructor
;;; ============================================================

(defun make-api-error (code description &key retry-after)
  "Create appropriate API error condition for HTTP status code."
  (let ((base-args (list :code code :description description)))
    (cond
      ((= code 400)
       (apply #'make-condition 'tg-bad-request base-args))
      ((= code 401)
       (apply #'make-condition 'tg-unauthorized base-args))
      ((= code 403)
       (apply #'make-condition 'tg-forbidden base-args))
      ((= code 404)
       (apply #'make-condition 'tg-not-found base-args))
      ((= code 429)
       (make-condition 'tg-too-many-requests
                       :code code
                       :description description
                       :retry-after (or retry-after 1)))
      ((>= code 500)
       (apply #'make-condition 'tg-server-error base-args))
      (t
       (apply #'make-condition 'tg-api-error base-args)))))
