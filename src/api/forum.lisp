;;;; forum.lisp - Forum Topics API methods

(in-package #:tg.api)

;;; ============================================================
;;; Forum Topic Management
;;; ============================================================

(defun get-forum-topic-icon-stickers (context)
  "Get custom emoji stickers that can be used as forum topic icons."
  (api-request context "getForumTopicIconStickers"))

(defun create-forum-topic (context chat-id name
                                   &key icon-color icon-custom-emoji-id)
  "Create a topic in a forum supergroup.

CHAT-ID: Supergroup identifier.
NAME: Topic name (1-128 characters).
ICON-COLOR: Color of the topic icon (RGB integer).
ICON-CUSTOM-EMOJI-ID: Custom emoji for the icon."
  (let ((params `(("chat_id" . ,chat-id)
                  ("name" . ,name))))
    (when icon-color (push (cons "icon_color" icon-color) params))
    (when icon-custom-emoji-id
          (push (cons "icon_custom_emoji_id" icon-custom-emoji-id) params))
    (api-request context "createForumTopic" :params (nreverse params))))

(defun edit-forum-topic (context chat-id message-thread-id
                                 &key name icon-custom-emoji-id)
  "Edit a forum topic.

MESSAGE-THREAD-ID: Topic identifier."
  (let ((params `(("chat_id" . ,chat-id)
                  ("message_thread_id" . ,message-thread-id))))
    (when name (push (cons "name" name) params))
    (when icon-custom-emoji-id
          (push (cons "icon_custom_emoji_id" icon-custom-emoji-id) params))
    (api-request context "editForumTopic" :params (nreverse params))))

(defun close-forum-topic (context chat-id message-thread-id)
  "Close a forum topic."
  (api-request context "closeForumTopic"
               :params `(("chat_id" . ,chat-id)
                         ("message_thread_id" . ,message-thread-id))))

(defun reopen-forum-topic (context chat-id message-thread-id)
  "Reopen a closed forum topic."
  (api-request context "reopenForumTopic"
               :params `(("chat_id" . ,chat-id)
                         ("message_thread_id" . ,message-thread-id))))

(defun delete-forum-topic (context chat-id message-thread-id)
  "Delete a forum topic along with all its messages."
  (api-request context "deleteForumTopic"
               :params `(("chat_id" . ,chat-id)
                         ("message_thread_id" . ,message-thread-id))))

(defun unpin-all-forum-topic-messages (context chat-id message-thread-id)
  "Unpin all messages in a forum topic."
  (api-request context "unpinAllForumTopicMessages"
               :params `(("chat_id" . ,chat-id)
                         ("message_thread_id" . ,message-thread-id))))

;;; ============================================================
;;; General Forum Topics
;;; ============================================================

(defun edit-general-forum-topic (context chat-id name)
  "Edit the name of the 'General' topic."
  (api-request context "editGeneralForumTopic"
               :params `(("chat_id" . ,chat-id)
                         ("name" . ,name))))

(defun close-general-forum-topic (context chat-id)
  "Close the 'General' topic."
  (api-request context "closeGeneralForumTopic"
               :params `(("chat_id" . ,chat-id))))

(defun reopen-general-forum-topic (context chat-id)
  "Reopen the 'General' topic."
  (api-request context "reopenGeneralForumTopic"
               :params `(("chat_id" . ,chat-id))))

(defun hide-general-forum-topic (context chat-id)
  "Hide the 'General' topic."
  (api-request context "hideGeneralForumTopic"
               :params `(("chat_id" . ,chat-id))))

(defun unhide-general-forum-topic (context chat-id)
  "Unhide the 'General' topic."
  (api-request context "unhideGeneralForumTopic"
               :params `(("chat_id" . ,chat-id))))

(defun unpin-all-general-forum-topic-messages (context chat-id)
  "Unpin all messages in the 'General' topic."
  (api-request context "unpinAllGeneralForumTopicMessages"
               :params `(("chat_id" . ,chat-id))))
