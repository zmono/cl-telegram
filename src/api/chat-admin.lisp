;;;; chat-admin.lisp - Extended chat administration methods

(in-package #:tg.api)

;;; ============================================================
;;; Chat Photo
;;; ============================================================

(defun set-chat-photo (context chat-id photo)
  "Set a new chat photo.

PHOTO: New photo as file path or file ID."
  (api-request context "setChatPhoto"
               :params `(("chat_id" . ,chat-id)
                         ("photo" . ,(if (pathnamep photo)
                                         (namestring photo)
                                         photo)))))

(defun delete-chat-photo (context chat-id)
  "Delete a chat photo."
  (api-request context "deleteChatPhoto"
               :params `(("chat_id" . ,chat-id))))

;;; ============================================================
;;; Chat Permissions
;;; ============================================================

(defun make-chat-permissions (&key can-send-messages
                                   can-send-audios
                                   can-send-documents
                                   can-send-photos
                                   can-send-videos
                                   can-send-video-notes
                                   can-send-voice-notes
                                   can-send-polls
                                   can-send-other-messages
                                   can-add-web-page-previews
                                   can-change-info
                                   can-invite-users
                                   can-pin-messages
                                   can-manage-topics)
  "Create a ChatPermissions object."
  (let ((perms nil))
    (when can-send-messages (push (cons "can_send_messages" t) perms))
    (when can-send-audios (push (cons "can_send_audios" t) perms))
    (when can-send-documents (push (cons "can_send_documents" t) perms))
    (when can-send-photos (push (cons "can_send_photos" t) perms))
    (when can-send-videos (push (cons "can_send_videos" t) perms))
    (when can-send-video-notes (push (cons "can_send_video_notes" t) perms))
    (when can-send-voice-notes (push (cons "can_send_voice_notes" t) perms))
    (when can-send-polls (push (cons "can_send_polls" t) perms))
    (when can-send-other-messages (push (cons "can_send_other_messages" t) perms))
    (when can-add-web-page-previews (push (cons "can_add_web_page_previews" t) perms))
    (when can-change-info (push (cons "can_change_info" t) perms))
    (when can-invite-users (push (cons "can_invite_users" t) perms))
    (when can-pin-messages (push (cons "can_pin_messages" t) perms))
    (when can-manage-topics (push (cons "can_manage_topics" t) perms))
    (nreverse perms)))

(defun set-chat-permissions (context chat-id permissions
                                     &key use-independent-chat-permissions)
  "Set default chat permissions for all members.

PERMISSIONS: ChatPermissions object from MAKE-CHAT-PERMISSIONS."
  (let ((params `(("chat_id" . ,chat-id)
                  ("permissions" . ,permissions))))
    (when use-independent-chat-permissions
          (push (cons "use_independent_chat_permissions" t) params))
    (api-request context "setChatPermissions" :params (nreverse params))))

;;; ============================================================
;;; Administrator Titles
;;; ============================================================

(defun set-chat-administrator-custom-title (context chat-id user-id custom-title)
  "Set a custom title for an administrator.

CUSTOM-TITLE: 0-16 characters, emoji not allowed."
  (api-request context "setChatAdministratorCustomTitle"
               :params `(("chat_id" . ,chat-id)
                         ("user_id" . ,user-id)
                         ("custom_title" . ,custom-title))))

;;; ============================================================
;;; Invite Links
;;; ============================================================

(defun export-chat-invite-link (context chat-id)
  "Generate a new primary invite link.

Revokes any previous primary link."
  (api-request context "exportChatInviteLink"
               :params `(("chat_id" . ,chat-id))))

(defun create-chat-invite-link (context chat-id
                                        &key name expire-date member-limit
                                        creates-join-request)
  "Create an additional invite link.

NAME: Link name (0-32 characters).
EXPIRE-DATE: Unix timestamp when link expires.
MEMBER-LIMIT: Max number of users (1-99999).
CREATES-JOIN-REQUEST: If true, users must be approved."
  (let ((params `(("chat_id" . ,chat-id))))
    (when name (push (cons "name" name) params))
    (when expire-date (push (cons "expire_date" expire-date) params))
    (when member-limit (push (cons "member_limit" member-limit) params))
    (when creates-join-request (push (cons "creates_join_request" t) params))
    (api-request context "createChatInviteLink" :params (nreverse params))))

(defun edit-chat-invite-link (context chat-id invite-link
                                      &key name expire-date member-limit
                                      creates-join-request)
  "Edit a non-primary invite link."
  (let ((params `(("chat_id" . ,chat-id)
                  ("invite_link" . ,invite-link))))
    (when name (push (cons "name" name) params))
    (when expire-date (push (cons "expire_date" expire-date) params))
    (when member-limit (push (cons "member_limit" member-limit) params))
    (when creates-join-request (push (cons "creates_join_request" t) params))
    (api-request context "editChatInviteLink" :params (nreverse params))))

(defun revoke-chat-invite-link (context chat-id invite-link)
  "Revoke an invite link."
  (api-request context "revokeChatInviteLink"
               :params `(("chat_id" . ,chat-id)
                         ("invite_link" . ,invite-link))))

;;; ============================================================
;;; Join Requests
;;; ============================================================

(defun approve-chat-join-request (context chat-id user-id)
  "Approve a chat join request."
  (api-request context "approveChatJoinRequest"
               :params `(("chat_id" . ,chat-id)
                         ("user_id" . ,user-id))))

(defun decline-chat-join-request (context chat-id user-id)
  "Decline a chat join request."
  (api-request context "declineChatJoinRequest"
               :params `(("chat_id" . ,chat-id)
                         ("user_id" . ,user-id))))

;;; ============================================================
;;; Chat Settings
;;; ============================================================

(defun set-chat-sticker-set (context chat-id sticker-set-name)
  "Set the sticker set for a supergroup."
  (api-request context "setChatStickerSet"
               :params `(("chat_id" . ,chat-id)
                         ("sticker_set_name" . ,sticker-set-name))))

(defun delete-chat-sticker-set (context chat-id)
  "Delete the sticker set from a supergroup."
  (api-request context "deleteChatStickerSet"
               :params `(("chat_id" . ,chat-id))))

(defun set-chat-menu-button (context &key chat-id menu-button)
  "Set the bot's menu button for a chat or default."
  (let ((params nil))
    (when chat-id (push (cons "chat_id" chat-id) params))
    (when menu-button (push (cons "menu_button" menu-button) params))
    (api-request context "setChatMenuButton" :params (nreverse params))))

(defun get-chat-menu-button (context &key chat-id)
  "Get the bot's menu button for a chat or default."
  (let ((params nil))
    (when chat-id (push (cons "chat_id" chat-id) params))
    (api-request context "getChatMenuButton" :params (nreverse params))))

(defun set-my-default-administrator-rights (context &key rights for-channels)
  "Set the default administrator rights for the bot."
  (let ((params nil))
    (when rights (push (cons "rights" rights) params))
    (when for-channels (push (cons "for_channels" t) params))
    (api-request context "setMyDefaultAdministratorRights" :params (nreverse params))))

(defun get-my-default-administrator-rights (context &key for-channels)
  "Get the default administrator rights for the bot."
  (let ((params nil))
    (when for-channels (push (cons "for_channels" t) params))
    (api-request context "getMyDefaultAdministratorRights" :params (nreverse params))))

;;; ============================================================
;;; Chat Administrators
;;; ============================================================

(defun get-chat-administrators (context chat-id)
  "Get a list of administrators in a chat."
  (api-request context "getChatAdministrators"
               :params `(("chat_id" . ,chat-id))))
