;;;; package.lisp - Test package definition

(defpackage #:tg/tests
  (:use #:cl #:tg #:fiveam)
  (:export #:tg-tests
           #:run-tests))

(in-package #:tg/tests)

(def-suite tg-tests
  :description "Test suite for TG library")

(defun run-tests ()
  "Run all TG tests."
  (run! 'tg-tests))
