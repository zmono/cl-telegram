;;;; metrics.lisp - Metrics protocol definitions

(in-package #:cl-observability)

;;; ============================================================
;;; Metrics Protocol
;;; ============================================================

(defgeneric metrics-counter (backend name &key tags delta)
  (:documentation "Increment a counter by DELTA (default 1).

NAME: Metric name (string or keyword)
TAGS: Plist of tags for this metric point
DELTA: Amount to increment (default 1)"))

(defgeneric metrics-gauge (backend name value &key tags)
  (:documentation "Set a gauge to VALUE.

NAME: Metric name (string or keyword)
VALUE: Current value (number)
TAGS: Plist of tags for this metric point"))

(defgeneric metrics-histogram (backend name value &key tags)
  (:documentation "Record a histogram observation.

NAME: Metric name (string or keyword)
VALUE: Observed value (number)
TAGS: Plist of tags for this metric point"))

(defgeneric metrics-timing (backend name duration-ms &key tags)
  (:documentation "Record a timing in milliseconds.

NAME: Metric name (string or keyword)
DURATION-MS: Duration in milliseconds
TAGS: Plist of tags for this metric point"))

;;; ============================================================
;;; Timing Macro
;;; ============================================================

(defmacro with-timing ((backend name &key tags) &body body)
  "Execute BODY and record its duration.

Example:
  (with-timing (metrics \"api.request\" :tags '(:endpoint \"/users\"))
    (make-api-call))"
  (let ((start (gensym "START"))
        (result (gensym "RESULT")))
    `(let ((,start (get-internal-real-time)))
       (let ((,result (progn ,@body)))
         (metrics-timing ,backend ,name
                        (* 1000.0d0 (/ (- (get-internal-real-time) ,start)
                                       internal-time-units-per-second))
                        :tags ,tags)
         ,result))))
