;;;; http.lisp - HTTP protocol definitions

(in-package #:tg.protocols)

;;; ============================================================
;;; HTTP Protocol
;;; ============================================================

(defgeneric http-request (backend method url &key headers body timeout)
  (:documentation "Perform an HTTP request.

BACKEND: HTTP backend instance
METHOD: HTTP method (:get, :post, :put, :delete, etc.)
URL: Request URL (string)
HEADERS: Alist of headers ((\"Content-Type\" . \"application/json\"))
BODY: Request body (string, octets, or stream)
TIMEOUT: Request timeout in seconds

Returns (values body status-code response-headers)
  - BODY: Response body as string or octets
  - STATUS-CODE: HTTP status code (integer)
  - RESPONSE-HEADERS: Alist of response headers"))

(defgeneric http-request-async (backend method url callback &key headers body timeout)
  (:documentation "Perform an asynchronous HTTP request.

CALLBACK: Function (body status headers error) called on completion
  - Called with ERROR set on failure, other args nil
  - Called with BODY/STATUS/HEADERS on success, ERROR nil

Returns immediately."))

(defgeneric http-download (backend url destination &key headers progress-callback)
  (:documentation "Download file to DESTINATION.

DESTINATION: Pathname or stream to write to
PROGRESS-CALLBACK: Optional (bytes-received total-bytes) callback

Returns pathname or T on success."))

(defgeneric http-upload (backend url source &key headers filename content-type)
  (:documentation "Upload file from SOURCE.

SOURCE: Pathname or stream to read from
FILENAME: Filename to use in multipart (default: basename of source)
CONTENT-TYPE: MIME type (default: application/octet-stream)

Returns (values body status-code response-headers)."))
