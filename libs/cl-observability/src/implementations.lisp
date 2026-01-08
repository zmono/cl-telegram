;;;; implementations.lisp - Built-in metric and logging implementations

(in-package #:cl-observability)

;;; ============================================================
;;; Null Metrics (Zero Overhead)
;;; ============================================================

(defclass null-metrics ()
  ()
  (:documentation "No-op metrics backend. Zero runtime overhead."))

(defmethod metrics-counter ((backend null-metrics) name &key tags delta)
  (declare (ignore name tags delta))
  nil)

(defmethod metrics-gauge ((backend null-metrics) name value &key tags)
  (declare (ignore name value tags))
  nil)

(defmethod metrics-histogram ((backend null-metrics) name value &key tags)
  (declare (ignore name value tags))
  nil)

(defmethod metrics-timing ((backend null-metrics) name duration-ms &key tags)
  (declare (ignore name duration-ms tags))
  nil)

;;; ============================================================
;;; Simple In-Memory Metrics (for testing)
;;; ============================================================

(defclass simple-metrics ()
  ((counters
    :initform (make-hash-table :test 'equal)
    :reader %metrics-counters)
   (gauges
    :initform (make-hash-table :test 'equal)
    :reader %metrics-gauges)
   (histograms
    :initform (make-hash-table :test 'equal)
    :reader %metrics-histograms)
   (lock
    :initform (bt:make-lock "simple-metrics")
    :reader %metrics-lock))
  (:documentation "In-memory metrics for testing and debugging."))

(defun %metric-key (name tags)
  "Create a unique key for metric name + tags."
  (if tags
      (format nil "~a{~{~a=~a~^,~}}" name tags)
      (format nil "~a" name)))

(defmethod metrics-counter ((backend simple-metrics) name &key tags (delta 1))
  (bt:with-lock-held ((%metrics-lock backend))
    (let ((key (%metric-key name tags)))
      (incf (gethash key (%metrics-counters backend) 0) delta))))

(defmethod metrics-gauge ((backend simple-metrics) name value &key tags)
  (bt:with-lock-held ((%metrics-lock backend))
    (let ((key (%metric-key name tags)))
      (setf (gethash key (%metrics-gauges backend)) value))))

(defmethod metrics-histogram ((backend simple-metrics) name value &key tags)
  (bt:with-lock-held ((%metrics-lock backend))
    (let ((key (%metric-key name tags)))
      (push value (gethash key (%metrics-histograms backend) nil)))))

(defmethod metrics-timing ((backend simple-metrics) name duration-ms &key tags)
  ;; Timing is just a histogram of durations
  (metrics-histogram backend name duration-ms :tags tags))

;;; Simple Metrics Accessors

(defun metrics-get-counter (backend name &key tags)
  "Get current counter value."
  (bt:with-lock-held ((%metrics-lock backend))
    (gethash (%metric-key name tags) (%metrics-counters backend) 0)))

(defun metrics-get-gauge (backend name &key tags)
  "Get current gauge value."
  (bt:with-lock-held ((%metrics-lock backend))
    (gethash (%metric-key name tags) (%metrics-gauges backend))))

(defun metrics-get-all (backend)
  "Get all metrics as a plist."
  (bt:with-lock-held ((%metrics-lock backend))
    (list :counters (alexandria:hash-table-alist (%metrics-counters backend))
          :gauges (alexandria:hash-table-alist (%metrics-gauges backend))
          :histograms (alexandria:hash-table-alist (%metrics-histograms backend)))))

(defun metrics-reset (backend)
  "Reset all metrics to zero."
  (bt:with-lock-held ((%metrics-lock backend))
    (clrhash (%metrics-counters backend))
    (clrhash (%metrics-gauges backend))
    (clrhash (%metrics-histograms backend))))

;;; ============================================================
;;; Null Logger (Zero Overhead)
;;; ============================================================

(defclass null-logger ()
  ()
  (:documentation "No-op logger backend. Zero runtime overhead."))

(defmethod log-message ((backend null-logger) level message &rest args)
  (declare (ignore level message args))
  nil)

;;; ============================================================
;;; Standard Output Logger
;;; ============================================================

(defclass stdout-logger ()
  ((min-level
    :initarg :min-level
    :initform :info
    :accessor logger-min-level
    :documentation "Minimum level to log (:debug, :info, :warn, :error)")
   (stream
    :initarg :stream
    :initform *standard-output*
    :accessor logger-stream
    :documentation "Output stream")
   (format
    :initarg :format
    :initform :text
    :accessor logger-format
    :documentation "Output format: :text or :json")
   (lock
    :initform (bt:make-lock "stdout-logger")
    :reader %logger-lock))
  (:documentation "Simple stdout/stderr logger."))

(defun %format-timestamp ()
  "Format current time as ISO 8601."
  (multiple-value-bind (sec min hour day month year)
      (decode-universal-time (get-universal-time))
    (format nil "~4d-~2,'0d-~2,'0dT~2,'0d:~2,'0d:~2,'0d"
            year month day hour min sec)))

(defmethod log-message ((backend stdout-logger) level message &rest args)
  (when (>= (log-level-priority level)
            (log-level-priority (logger-min-level backend)))
    (let ((formatted-message (if args
                                 (apply #'format nil message args)
                                 message)))
      (bt:with-lock-held ((%logger-lock backend))
        (case (logger-format backend)
          (:json
           (format (logger-stream backend)
                   "{\"timestamp\":\"~a\",\"level\":\"~a\",\"message\":\"~a\"}~%"
                   (%format-timestamp)
                   level
                   ;; Escape quotes in message for JSON
                   (with-output-to-string (s)
                     (loop for c across formatted-message
                           do (case c
                                (#\" (write-string "\\\"" s))
                                (#\\ (write-string "\\\\" s))
                                (#\Newline (write-string "\\n" s))
                                (otherwise (write-char c s)))))))
          (otherwise  ; :text
           (format (logger-stream backend)
                   "~a [~5a] ~a~%"
                   (%format-timestamp)
                   level
                   formatted-message)))
        (force-output (logger-stream backend))))))
