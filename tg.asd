;;;; tg.asd - Telegram Bot API library for Common Lisp

(asdf:defsystem #:tg
  :version "0.1.0"
  :description "Modern Telegram Bot API library for Common Lisp"
  :author "TG Project"
  :license "MIT"
  :depends-on (#:bordeaux-threads
               #:dexador
               #:jonathan
               ;; Foundation libraries (Phase 0)
               #:cl-retry
               #:cl-rate-limit
               #:cl-observability
               #:cl-graceful)
  :serial t
  :pathname "src"
  :components
  ((:file "packages")
   (:module "protocols"
            :components ((:file "http")
                         (:file "json")
                         (:file "threading")))
   (:module "backends"
            :depends-on ("protocols")
            :components ((:file "dexador")
                         (:file "jonathan")
                         (:file "bt")))
   (:module "conditions"
            :components ((:file "errors")))
   (:module "types"
            :depends-on ("protocols")
            :components ((:file "base")
                         (:file "user")
                         (:file "chat")
                         (:file "media")
                         (:file "message")
                         (:file "update")))
   (:module "api"
            :depends-on ("types" "conditions" "backends")
            :components ((:file "context")
                         (:file "request")
                         (:file "methods")
                         (:file "updates")
                         (:file "files")
                         (:file "editing")
                         (:file "keyboards")
                         (:file "chat")
                         (:file "commands")
                         (:file "conversations")
                         (:file "inline")
                         (:file "middleware")
                         (:file "webhooks")
                         (:file "actors")
                         (:file "state-machine")
                         ;; Extended API
                         (:file "stickers")
                         (:file "forum")
                         (:file "chat-admin")
                         (:file "reactions")
                         ;; Phase 4: Production
                         (:file "production")
                         (:file "health")
                         (:file "shutdown")))))
