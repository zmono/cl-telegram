;;;; chat.lisp - Chat management API methods

(in-package #:tg.api)

;;; ============================================================
;;; Chat Info
;;; ============================================================

(defun get-chat (context chat-id)
  "Get up-to-date information about a chat.

Returns a CHAT object with full details."
  (let ((result (api-request context "getChat"
                             :params `(("chat_id" . ,chat-id)))))
    (tg.types:from-json 'tg.types:chat result context)))

(defun get-chat-member-count (context chat-id)
  "Get the number of members in a chat.

Returns an integer."
  (api-request context "getChatMemberCount"
               :params `(("chat_id" . ,chat-id))))

(defun get-chat-member (context chat-id user-id)
  "Get information about a member of a chat.

Returns a ChatMember object."
  (api-request context "getChatMember"
               :params `(("chat_id" . ,chat-id)
                        ("user_id" . ,user-id))))

;;; ============================================================
;;; Chat Actions
;;; ============================================================

(defun send-chat-action (context chat-id action)
  "Send a chat action (typing indicator, etc).

ACTION: One of:
  :typing, :upload-photo, :record-video, :upload-video,
  :record-voice, :upload-voice, :upload-document,
  :find-location, :record-video-note, :upload-video-note

Returns T on success."
  (let ((action-string (string-downcase 
                        (substitute #\_ #\- (string action)))))
    (api-request context "sendChatAction"
                 :params `(("chat_id" . ,chat-id)
                          ("action" . ,action-string)))))

(defmacro with-typing ((context chat-id) &body body)
  "Execute BODY while showing 'typing...' indicator.
  
Example:
  (with-typing (ctx chat-id)
    (heavy-computation)
    (send-message ctx chat-id result))"
  (let ((ctx (gensym "CTX"))
        (cid (gensym "CHAT-ID")))
    `(let ((,ctx ,context)
           (,cid ,chat-id))
       (send-chat-action ,ctx ,cid :typing)
       ,@body)))

;;; ============================================================
;;; Chat Administration
;;; ============================================================

(defun ban-chat-member (context chat-id user-id &key until-date revoke-messages)
  "Ban a user from a group/supergroup/channel.

UNTIL-DATE: Unix timestamp when ban will be lifted (0 = forever)
REVOKE-MESSAGES: Delete all messages from the user

Returns T on success."
  (let ((params `(("chat_id" . ,chat-id)
                  ("user_id" . ,user-id))))
    (when until-date (push (cons "until_date" until-date) params))
    (when revoke-messages (push (cons "revoke_messages" t) params))
    (api-request context "banChatMember" :params (nreverse params))))

(defun unban-chat-member (context chat-id user-id &key only-if-banned)
  "Unban a previously banned user.

ONLY-IF-BANNED: Only unban if currently banned (safer)

Returns T on success."
  (let ((params `(("chat_id" . ,chat-id)
                  ("user_id" . ,user-id))))
    (when only-if-banned (push (cons "only_if_banned" t) params))
    (api-request context "unbanChatMember" :params (nreverse params))))

(defun restrict-chat-member (context chat-id user-id permissions &key until-date)
  "Restrict a user in a supergroup.

PERMISSIONS: Alist of permissions (can_send_messages, etc.)
UNTIL-DATE: Restriction end date (0 = forever)

Returns T on success."
  (let ((params `(("chat_id" . ,chat-id)
                  ("user_id" . ,user-id)
                  ("permissions" . ,permissions))))
    (when until-date (push (cons "until_date" until-date) params))
    (api-request context "restrictChatMember" :params (nreverse params))))

(defun promote-chat-member (context chat-id user-id &key can-manage-chat
                                                         can-post-messages
                                                         can-edit-messages
                                                         can-delete-messages
                                                         can-manage-video-chats
                                                         can-restrict-members
                                                         can-promote-members
                                                         can-change-info
                                                         can-invite-users
                                                         can-pin-messages)
  "Promote or demote a user in a supergroup/channel.

All parameters are booleans for permissions.
Returns T on success."
  (let ((params `(("chat_id" . ,chat-id)
                  ("user_id" . ,user-id))))
    (when can-manage-chat (push (cons "can_manage_chat" t) params))
    (when can-post-messages (push (cons "can_post_messages" t) params))
    (when can-edit-messages (push (cons "can_edit_messages" t) params))
    (when can-delete-messages (push (cons "can_delete_messages" t) params))
    (when can-manage-video-chats (push (cons "can_manage_video_chats" t) params))
    (when can-restrict-members (push (cons "can_restrict_members" t) params))
    (when can-promote-members (push (cons "can_promote_members" t) params))
    (when can-change-info (push (cons "can_change_info" t) params))
    (when can-invite-users (push (cons "can_invite_users" t) params))
    (when can-pin-messages (push (cons "can_pin_messages" t) params))
    (api-request context "promoteChatMember" :params (nreverse params))))

(defun set-chat-title (context chat-id title)
  "Change the title of a chat.

TITLE: New title (1-128 characters)

Returns T on success."
  (api-request context "setChatTitle"
               :params `(("chat_id" . ,chat-id)
                        ("title" . ,title))))

(defun set-chat-description (context chat-id description)
  "Change the description of a group/supergroup/channel.

DESCRIPTION: New description (0-255 characters)

Returns T on success."
  (api-request context "setChatDescription"
               :params `(("chat_id" . ,chat-id)
                        ("description" . ,description))))

(defun pin-chat-message (context chat-id message-id &key disable-notification)
  "Pin a message in a chat.

Returns T on success."
  (let ((params `(("chat_id" . ,chat-id)
                  ("message_id" . ,message-id))))
    (when disable-notification (push (cons "disable_notification" t) params))
    (api-request context "pinChatMessage" :params (nreverse params))))

(defun unpin-chat-message (context chat-id &key message-id)
  "Unpin a message in a chat.

MESSAGE-ID: If omitted, unpins the most recent pinned message.

Returns T on success."
  (let ((params `(("chat_id" . ,chat-id))))
    (when message-id (push (cons "message_id" message-id) params))
    (api-request context "unpinChatMessage" :params (nreverse params))))

(defun unpin-all-chat-messages (context chat-id)
  "Unpin all messages in a chat.

Returns T on success."
  (api-request context "unpinAllChatMessages"
               :params `(("chat_id" . ,chat-id))))

(defun leave-chat (context chat-id)
  "Leave a group, supergroup, or channel.

Returns T on success."
  (api-request context "leaveChat"
               :params `(("chat_id" . ,chat-id))))
