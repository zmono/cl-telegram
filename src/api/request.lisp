;;;; request.lisp - API request layer

(in-package #:tg.api)

;;; ============================================================
;;; API Request
;;; ============================================================

(defun api-request (context method &key params)
  "Make a Bot API request.

CONTEXT: TG context
METHOD: API method name (string, e.g. \"sendMessage\")
PARAMS: Alist of parameters

Returns the 'result' field from the response.
Signals TG-API-ERROR on API errors."
  (let* ((url (build-api-url context method))
         (body (when params
                 (tg.protocols:json-encode (context-json context) params)))
         (headers (when params
                    '(("Content-Type" . "application/json")))))
    (multiple-value-bind (response-body status)
        (tg.protocols:http-request (context-http context)
                                   :post
                                   url
                                   :headers headers
                                   :body body
                                   :timeout (context-timeout context))
      (parse-response context response-body status))))

(defun build-api-url (context method)
  "Build full API URL for METHOD."
  (format nil "~a/bot~a/~a"
          (context-api-url context)
          (context-token context)
          method))

(defun parse-response (context response-body status)
  "Parse API response and handle errors."
  (let* ((json (tg.protocols:json-decode (context-json context) response-body))
         (ok (tg.types:getj json "ok"))
         (result (tg.types:getj json "result"))
         (description (tg.types:getj json "description"))
         (error-code (tg.types:getj json "error_code"))
         (retry-after (let ((params (tg.types:getj json "parameters")))
                        (when params
                          (tg.types:getj params "retry_after")))))
    (if ok
        result
        ;; API error
        (let ((code (or error-code status)))
          (error (tg.conditions:make-api-error 
                  code
                  (or description "Unknown error")
                  :retry-after retry-after))))))
