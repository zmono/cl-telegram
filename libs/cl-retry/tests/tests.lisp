;;;; tests.lisp - Tests for cl-retry

(defpackage #:cl-retry/tests
  (:use #:cl #:cl-retry #:fiveam)
  (:export #:cl-retry-tests))

(in-package #:cl-retry/tests)

(def-suite cl-retry-tests
  :description "Test suite for cl-retry library")

(in-suite cl-retry-tests)

;;; ============================================================
;;; Policy Tests
;;; ============================================================

(test policy-creation
  "Test basic policy creation"
  (let ((policy (make-policy :max-attempts 5
                             :base-delay 2.0
                             :max-delay 30.0
                             :exponential-base 3.0
                             :jitter 0.2)))
    (is (= 5 (policy-max-attempts policy)))
    (is (= 2.0d0 (policy-base-delay policy)))
    (is (= 30.0d0 (policy-max-delay policy)))
    (is (= 3.0d0 (policy-exponential-base policy)))
    (is (= 0.2d0 (policy-jitter policy)))))

(test policy-defaults
  "Test default policy values"
  (let ((policy (make-policy)))
    (is (= 3 (policy-max-attempts policy)))
    (is (= 1.0d0 (policy-base-delay policy)))
    (is (= 60.0d0 (policy-max-delay policy)))
    (is (= 2.0d0 (policy-exponential-base policy)))
    (is (= 0.1d0 (policy-jitter policy)))))

(test policy-copy
  "Test copying policy with overrides"
  (let* ((original (make-policy :max-attempts 3))
         (copy (copy-policy original :max-attempts 10)))
    (is (= 3 (policy-max-attempts original)))
    (is (= 10 (policy-max-attempts copy)))
    ;; Other values should be preserved
    (is (= (policy-base-delay original) (policy-base-delay copy)))))

(test pre-built-policies
  "Test pre-built policies exist and have expected values"
  (is (= 3 (policy-max-attempts *default-policy*)))
  (is (= 10 (policy-max-attempts *aggressive-policy*)))
  (is (= 5 (policy-max-attempts *patient-policy*)))
  (is (= 1 (policy-max-attempts *no-retry-policy*))))

;;; ============================================================
;;; Delay Calculation Tests
;;; ============================================================

(test delay-exponential-growth
  "Test that delay grows exponentially"
  (let ((policy (make-policy :base-delay 1.0 
                             :exponential-base 2.0 
                             :jitter 0.0
                             :max-delay 1000.0)))
    ;; With zero jitter, delays should be exact
    (is (= 1.0d0 (calculate-delay policy 0)))   ; 1 * 2^0 = 1
    (is (= 2.0d0 (calculate-delay policy 1)))   ; 1 * 2^1 = 2
    (is (= 4.0d0 (calculate-delay policy 2)))   ; 1 * 2^2 = 4
    (is (= 8.0d0 (calculate-delay policy 3))))) ; 1 * 2^3 = 8

(test delay-max-cap
  "Test that delay is capped at max-delay"
  (let ((policy (make-policy :base-delay 10.0
                             :exponential-base 2.0
                             :jitter 0.0
                             :max-delay 50.0)))
    (is (= 10.0d0 (calculate-delay policy 0)))  ; 10
    (is (= 20.0d0 (calculate-delay policy 1)))  ; 20
    (is (= 40.0d0 (calculate-delay policy 2)))  ; 40
    (is (= 50.0d0 (calculate-delay policy 3)))  ; 80 -> capped to 50
    (is (= 50.0d0 (calculate-delay policy 4))))) ; 160 -> capped to 50

(test delay-constant
  "Test constant delay with exponential-base 1.0"
  (let ((policy (make-policy :base-delay 5.0
                             :exponential-base 1.0
                             :jitter 0.0)))
    (is (= 5.0d0 (calculate-delay policy 0)))
    (is (= 5.0d0 (calculate-delay policy 1)))
    (is (= 5.0d0 (calculate-delay policy 5)))))

(test delay-jitter-range
  "Test that jitter stays within expected range"
  (let ((policy (make-policy :base-delay 10.0
                             :exponential-base 1.0
                             :jitter 0.2
                             :max-delay 100.0)))
    ;; With 20% jitter, delay should be 10 ± 2 (8 to 12)
    (loop repeat 100
          for delay = (calculate-delay policy 0)
          do (is (<= 8.0d0 delay 12.0d0)
                 "Delay ~,2f should be between 8 and 12" delay))))

;;; ============================================================
;;; Retry Logic Tests
;;; ============================================================

(test retry-success-first-try
  "Test that successful first try returns immediately"
  (let ((call-count 0))
    (is (equal "success"
               (with-retry ()
                 (incf call-count)
                 "success")))
    (is (= 1 call-count))))

(test retry-success-after-failures
  "Test retry succeeds after transient failures"
  (let ((attempts 0))
    (is (equal "success"
               (with-retry (:policy (make-policy :max-attempts 5
                                                  :base-delay 0.01
                                                  :jitter 0.0))
                 (incf attempts)
                 (when (< attempts 3)
                   (error "Transient failure"))
                 "success")))
    (is (= 3 attempts))))

(test retry-exhausted-condition
  "Test that retry-exhausted is signaled when max attempts reached"
  (let ((attempts 0))
    (handler-case
        (with-retry (:policy (make-policy :max-attempts 3
                                           :base-delay 0.01
                                           :jitter 0.0))
          (incf attempts)
          (error "Always fails"))
      (retry-exhausted (e)
        (is (= 3 attempts))
        (is (= 3 (retry-exhausted-attempts e)))
        (is (typep (retry-exhausted-last-error e) 'simple-error))))))

(test retry-non-retryable-error
  "Test that non-retryable errors are not retried"
  (let ((attempts 0))
    (handler-case
        (with-retry (:policy (make-policy :max-attempts 5
                                           :base-delay 0.01
                                           :retryable-p (lambda (e)
                                                          (declare (ignore e))
                                                          nil)))
          (incf attempts)
          (error "Non-retryable"))
      (retry-exhausted (e)
        (declare (ignore e))
        (is (= 1 attempts))))))  ; Should fail immediately

(test retry-callbacks
  "Test on-retry and on-success callbacks"
  (let ((retry-calls nil)
        (success-result nil)
        (attempts 0))
    (with-retry (:policy (make-policy :max-attempts 5
                                       :base-delay 0.01
                                       :jitter 0.0)
                 :on-retry (lambda (attempt delay condition)
                             (declare (ignore condition))
                             (push (list attempt delay) retry-calls))
                 :on-success (lambda (result attempts)
                               (setf success-result (list result attempts))))
      (incf attempts)
      (when (< attempts 3)
        (error "Transient"))
      "done")
    ;; Should have 2 retries before success on 3rd attempt
    (is (= 2 (length retry-calls)))
    (is (equal '(1 0.01d0) (second retry-calls)))  ; First retry
    (is (equal '(2 0.02d0) (first retry-calls)))   ; Second retry
    (is (equal '("done" 3) success-result))))

(test retry-no-retry-policy
  "Test *no-retry-policy* doesn't retry"
  (let ((attempts 0))
    (handler-case
        (with-retry (:policy *no-retry-policy*)
          (incf attempts)
          (error "Fails"))
      (retry-exhausted ()
        (is (= 1 attempts))))))

;;; ============================================================
;;; Run Tests
;;; ============================================================

(defun run-tests ()
  "Run all cl-retry tests."
  (run! 'cl-retry-tests))
