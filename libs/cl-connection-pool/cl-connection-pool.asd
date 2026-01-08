;;;; cl-connection-pool.asd - Generic resource pooling for Common Lisp
;;;; Author: TG Project
;;;; License: MIT

(asdf:defsystem #:cl-connection-pool
  :version "1.0.0"
  :description "Generic resource pool with health checks, idle timeout, and metrics"
  :author "TG Project"
  :license "MIT"
  :depends-on (#:bordeaux-threads)
  :serial t
  :pathname "src"
  :components ((:file "package")
               (:file "pool"))
  :in-order-to ((test-op (test-op #:cl-connection-pool/tests))))

(asdf:defsystem #:cl-connection-pool/tests
  :depends-on (#:cl-connection-pool #:fiveam)
  :pathname "tests"
  :components ((:file "tests"))
  :perform (test-op (o c)
             (uiop:symbol-call :fiveam :run! 
                               (uiop:find-symbol* :pool-tests :cl-connection-pool/tests))))
