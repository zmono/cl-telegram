;;;; packages.lisp - Package definitions for TG library

(defpackage #:tg.protocols
  (:use #:cl)
  (:documentation "Protocol definitions for pluggable backends")
  (:export
   ;; HTTP Protocol
   #:http-request
   #:http-request-async
   #:http-download
   #:http-upload
   ;; JSON Protocol
   #:json-encode
   #:json-decode
   ;; Threading Protocol
   #:make-thread
   #:make-lock
   #:with-lock-held
   #:make-condition-variable
   #:condition-wait
   #:condition-notify))

(defpackage #:tg.backends
  (:use #:cl #:tg.protocols)
  (:documentation "Default backend implementations")
  (:export
   ;; Backend classes
   #:dexador-backend
   #:jonathan-backend
   #:bt-backend
   ;; Constructors
   #:make-http-backend
   #:make-json-backend
   #:make-thread-backend))

(defpackage #:tg.conditions
  (:use #:cl)
  (:documentation "Condition types for Telegram API errors")
  (:export
   ;; Base condition
   #:tg-error
   #:tg-error-message
   ;; API errors
   #:tg-api-error
   #:tg-api-error-code
   #:tg-api-error-description
   ;; Specific errors
   #:tg-bad-request
   #:tg-unauthorized
   #:tg-forbidden
   #:tg-not-found
   #:tg-too-many-requests
   #:tg-too-many-requests-retry-after
   #:tg-server-error
   ;; Network errors
   #:tg-network-error
   #:tg-timeout
   ;; Constructor
   #:make-api-error
   ;; Restarts
   #:retry
   #:use-value
   #:skip))

(defpackage #:tg.types
  (:use #:cl #:tg.protocols)
  (:documentation "CLOS type definitions for Telegram objects")
  (:export
   ;; Utilities
   #:getj
   #:getjk
   ;; Generics
   #:from-json
   #:to-json
   ;; User
   #:user
   #:user-id
   #:user-bot-p
   #:user-first-name
   #:user-last-name
   #:user-username
   #:user-language-code
   #:make-user
   #:user-p
   ;; Chat
   #:chat
   #:chat-id
   #:chat-type
   #:chat-title
   #:chat-username
   #:make-chat
   #:chat-p
   #:chat-private-p
   #:chat-group-p
   #:chat-supergroup-p
   #:chat-channel-p
   ;; Message
   #:message
   #:message-id
   #:message-from
   #:message-chat
   #:message-date
   #:message-text
   #:message-reply-to-message
   #:message-document
   #:message-photo
   ;; Media
   #:file #:file-id #:file-unique-id #:file-size #:file-path
   #:photo-size #:photo-width #:photo-height
   #:document #:document-thumb #:document-file-name #:document-mime-type
   #:make-message
   #:message-p
   ;; Update
   #:update
   #:update-id
   #:update-message
   #:update-edited-message
   #:update-callback-query
   #:make-update
   #:update-p))

(defpackage #:tg.api
  (:use #:cl #:tg.protocols #:tg.types #:tg.conditions)
  (:documentation "Telegram Bot API methods")
  (:export
   ;; Context
   #:tg-context
   #:make-context
   #:context-token
   #:context-api-url
   #:context-http
   #:context-json
   ;; Core API function
   #:api-request
   ;; Basic methods
   #:get-me
   #:send-message
   #:reply
   ;; Updates
   #:get-updates
   #:poll-updates
   ;; Files
   #:get-file #:download-file
   ;; Chat
   #:send-chat-action
   ;; Phase 3: Bot Framework
   #:defcommand #:run-bot #:make-router #:route-message #:register-command
   #:command-router #:router-default #:router-unknown
   #:defstate
   #:define-bot-actor #:run-actor-bot
   #:define-state-machine #:sm-process-message #:sm-manager
   ;; Phase 4: Production
   #:production-context #:make-production-context
   #:health-check #:shutdown-context #:run-production-bot
   #:make-local-context #:log-out-bot #:close-bot
   ;; Stickers
   #:get-sticker-set #:get-custom-emoji-stickers
   #:upload-sticker-file #:make-input-sticker
   #:create-new-sticker-set #:add-sticker-to-set
   #:set-sticker-position-in-set #:delete-sticker-from-set
   #:set-sticker-emoji-list #:set-sticker-keywords #:set-sticker-mask-position
   #:set-sticker-set-title #:set-sticker-set-thumbnail
   #:set-custom-emoji-sticker-set-thumbnail #:delete-sticker-set
   ;; Forum Topics
   #:get-forum-topic-icon-stickers
   #:create-forum-topic #:edit-forum-topic #:close-forum-topic
   #:reopen-forum-topic #:delete-forum-topic #:unpin-all-forum-topic-messages
   #:edit-general-forum-topic #:close-general-forum-topic #:reopen-general-forum-topic
   #:hide-general-forum-topic #:unhide-general-forum-topic
   #:unpin-all-general-forum-topic-messages
   ;; Chat Admin
   #:set-chat-photo #:delete-chat-photo
   #:make-chat-permissions #:set-chat-permissions
   #:set-chat-administrator-custom-title
   #:export-chat-invite-link #:create-chat-invite-link
   #:edit-chat-invite-link #:revoke-chat-invite-link
   #:approve-chat-join-request #:decline-chat-join-request
   #:set-chat-sticker-set #:delete-chat-sticker-set
   #:set-chat-menu-button #:get-chat-menu-button
   #:set-my-default-administrator-rights #:get-my-default-administrator-rights
   #:get-chat-administrators
   ;; Reactions
   #:make-reaction-type-emoji #:make-reaction-type-custom-emoji
   #:set-message-reaction #:react-with-emoji #:remove-reaction
   #:react-thumbs-up #:react-heart #:react-fire #:react-celebration))

(defpackage #:telegram
  (:use #:cl)
  (:nicknames #:tg-bot)
  (:documentation "Main Telegram Bot API package - re-exports all public API")
  (:import-from #:tg.protocols
                #:http-request #:json-encode #:json-decode)
  (:import-from #:tg.backends
                #:dexador-backend #:jonathan-backend #:bt-backend)
  (:import-from #:tg.conditions
                #:tg-error #:tg-api-error #:tg-too-many-requests)
  (:import-from #:tg.types
                #:user #:chat #:message #:update
                #:user-id #:user-username #:user-first-name
                #:chat-id #:chat-type #:chat-title
                #:message-id #:message-text #:message-from #:message-chat
                #:update-id #:update-message)
  (:import-from #:tg.api
                #:tg-context #:make-context
                #:api-request #:get-me #:send-message #:reply
                #:get-updates #:poll-updates)
  (:export
   ;; Context
   #:tg-context
   #:make-context
   #:production-context
   #:make-production-context
   ;; Types
   #:user #:chat #:message #:update
   #:user-id #:user-username #:user-first-name
   #:chat-id #:chat-type #:chat-title
   #:message-id #:message-text #:message-from #:message-chat
   #:update-id #:update-message
   ;; API methods
   #:get-me
   #:send-message
   #:reply
   #:get-updates
   #:poll-updates
   #:api-request-with-features
   #:poll-updates-production
   ;; Bot Framework
   #:defcommand
   #:run-bot
   #:defstate
   #:define-bot-actor
   #:run-actor-bot
   #:define-state-machine
   ;; Production Features
   #:health-check
   #:shutdown-context
   #:run-production-bot
   #:make-local-context
   ;; Conditions
   #:tg-error
   #:tg-api-error
   #:tg-too-many-requests))
