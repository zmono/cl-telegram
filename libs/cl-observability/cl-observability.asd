;;;; cl-observability.asd - Metrics and logging protocols for Common Lisp
;;;; Author: TG Project
;;;; License: MIT

(asdf:defsystem #:cl-observability
  :version "1.0.0"
  :description "Protocol-based metrics and logging with null and simple implementations"
  :author "TG Project"
  :license "MIT"
  :depends-on (#:bordeaux-threads)
  :serial t
  :pathname "src"
  :components ((:file "package")
               (:file "metrics")
               (:file "logging")
               (:file "implementations"))
  :in-order-to ((test-op (test-op #:cl-observability/tests))))

(asdf:defsystem #:cl-observability/tests
  :depends-on (#:cl-observability #:fiveam)
  :pathname "tests"
  :components ((:file "tests"))
  :perform (test-op (o c)
             (uiop:symbol-call :fiveam :run! 
                               (uiop:find-symbol* :observability-tests :cl-observability/tests))))
