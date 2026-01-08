;;;; cl-rate-limit.asd - Token bucket rate limiter for Common Lisp
;;;; Author: TG Project
;;;; License: MIT

(asdf:defsystem #:cl-rate-limit
  :version "1.0.0"
  :description "Token bucket rate limiter with per-key limits for Common Lisp"
  :author "TG Project"
  :license "MIT"
  :depends-on (#:bordeaux-threads #:local-time)
  :serial t
  :pathname "src"
  :components ((:file "package")
               (:file "limiter")
               (:file "keyed-limiter"))
  :in-order-to ((test-op (test-op #:cl-rate-limit/tests))))

(asdf:defsystem #:cl-rate-limit/tests
  :depends-on (#:cl-rate-limit #:fiveam)
  :pathname "tests"
  :components ((:file "tests"))
  :perform (test-op (o c)
             (uiop:symbol-call :fiveam :run! 
                               (uiop:find-symbol* :cl-rate-limit-tests :cl-rate-limit/tests))))
