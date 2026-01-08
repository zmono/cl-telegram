;;;; reactions.lisp - Message reactions API

(in-package #:tg.api)

;;; ============================================================
;;; Message Reactions
;;; ============================================================

(defun make-reaction-type-emoji (emoji)
  "Create a ReactionTypeEmoji object.

EMOJI: Standard emoji like 👍, ❤️, 🔥, etc."
  `(("type" . "emoji")
    ("emoji" . ,emoji)))

(defun make-reaction-type-custom-emoji (custom-emoji-id)
  "Create a ReactionTypeCustomEmoji object.

CUSTOM-EMOJI-ID: Custom emoji identifier."
  `(("type" . "custom_emoji")
    ("custom_emoji_id" . ,custom-emoji-id)))

(defun set-message-reaction (context chat-id message-id
                                     &key reaction is-big)
  "Change the chosen reactions on a message.

CHAT-ID: Chat where the message is.
MESSAGE-ID: Message to react to.
REACTION: List of ReactionType objects (from MAKE-REACTION-TYPE-*), or nil to remove.
IS-BIG: If true, set the reaction with a big animation."
  (let ((params `(("chat_id" . ,chat-id)
                  ("message_id" . ,message-id))))
    (when reaction (push (cons "reaction" reaction) params))
    (when is-big (push (cons "is_big" t) params))
    (api-request context "setMessageReaction" :params (nreverse params))))

;;; Convenience functions

(defun react-with-emoji (context chat-id message-id emoji &key is-big)
  "React to a message with a standard emoji.

EMOJI: Standard emoji like 👍, ❤️, 🔥, 🎉, etc."
  (set-message-reaction context chat-id message-id
                        :reaction (list (make-reaction-type-emoji emoji))
                        :is-big is-big))

(defun remove-reaction (context chat-id message-id)
  "Remove the bot's reaction from a message."
  (set-message-reaction context chat-id message-id :reaction nil))

;;; Common emoji shortcuts

(defun react-thumbs-up (context chat-id message-id)
  "React with 👍."
  (react-with-emoji context chat-id message-id "👍"))

(defun react-heart (context chat-id message-id)
  "React with ❤️."
  (react-with-emoji context chat-id message-id "❤"))

(defun react-fire (context chat-id message-id)
  "React with 🔥."
  (react-with-emoji context chat-id message-id "🔥"))

(defun react-celebration (context chat-id message-id)
  "React with 🎉."
  (react-with-emoji context chat-id message-id "🎉"))
