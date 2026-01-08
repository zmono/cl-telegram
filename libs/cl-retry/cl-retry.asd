;;;; cl-retry.asd - Exponential backoff retry library for Common Lisp
;;;; Author: TG Project
;;;; License: MIT

(asdf:defsystem #:cl-retry
  :version "1.0.0"
  :description "Robust retry mechanism with exponential backoff, jitter, and configurable policies"
  :author "TG Project"
  :license "MIT"
  :serial t
  :pathname "src"
  :components ((:file "package")
               (:file "policy")
               (:file "retry"))
  :in-order-to ((test-op (test-op #:cl-retry/tests))))

(asdf:defsystem #:cl-retry/tests
  :depends-on (#:cl-retry #:fiveam)
  :pathname "tests"
  :components ((:file "tests"))
  :perform (test-op (o c)
             (uiop:symbol-call :fiveam :run! 
                               (uiop:find-symbol* :cl-retry-tests :cl-retry/tests))))
