;;;; cl-graceful.asd - Graceful shutdown coordination for Common Lisp
;;;; Author: TG Project
;;;; License: MIT

(asdf:defsystem #:cl-graceful
  :version "1.0.0"
  :description "Graceful shutdown coordination with signal handling"
  :author "TG Project"
  :license "MIT"
  :depends-on (#:bordeaux-threads)
  :serial t
  :pathname "src"
  :components ((:file "package")
               (:file "coordinator")
               (:file "signals"))
  :in-order-to ((test-op (test-op #:cl-graceful/tests))))

(asdf:defsystem #:cl-graceful/tests
  :depends-on (#:cl-graceful #:fiveam)
  :pathname "tests"
  :components ((:file "tests"))
  :perform (test-op (o c)
             (uiop:symbol-call :fiveam :run! 
                               (uiop:find-symbol* :graceful-tests :cl-graceful/tests))))
