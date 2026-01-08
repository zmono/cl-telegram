;;;; stickers.lisp - Sticker API methods

(in-package #:tg.api)

;;; ============================================================
;;; Get Sticker Set
;;; ============================================================

(defun get-sticker-set (context name)
  "Get a sticker set by name.

NAME: Name of the sticker set."
  (api-request context "getStickerSet"
               :params `(("name" . ,name))))

(defun get-custom-emoji-stickers (context custom-emoji-ids)
  "Get information about custom emoji stickers by their identifiers.

CUSTOM-EMOJI-IDS: List of custom emoji identifiers (up to 200)."
  (api-request context "getCustomEmojiStickers"
               :params `(("custom_emoji_ids" . ,custom-emoji-ids))))

;;; ============================================================
;;; Upload Sticker File
;;; ============================================================

(defun upload-sticker-file (context user-id sticker sticker-format)
  "Upload a sticker file for later use in sticker sets.

USER-ID: Owner of the sticker set.
STICKER: PNG or WEBP file (up to 512KB).
STICKER-FORMAT: 'static', 'animated', or 'video'."
  (api-request context "uploadStickerFile"
               :params `(("user_id" . ,user-id)
                         ("sticker" . ,(if (pathnamep sticker)
                                           (namestring sticker)
                                           sticker))
                         ("sticker_format" . ,sticker-format))))

;;; ============================================================
;;; Create Sticker Set
;;; ============================================================

(defun make-input-sticker (sticker emoji-list &key mask-position keywords)
  "Create an InputSticker object for createNewStickerSet.

STICKER: File ID, URL, or pathname.
EMOJI-LIST: List of 1-20 emoji associated with the sticker."
  (let ((input `(("sticker" . ,(if (pathnamep sticker)
                                   (namestring sticker)
                                   sticker))
                 ("emoji_list" . ,emoji-list))))
    (when mask-position (push (cons "mask_position" mask-position) input))
    (when keywords (push (cons "keywords" keywords) input))
    (nreverse input)))

(defun create-new-sticker-set (context user-id name title stickers sticker-format
                                       &key sticker-type needs-repainting)
  "Create a new sticker set.

USER-ID: Owner of the sticker set.
NAME: Short name (1-64 chars, a-z, 0-9, _). Must end with '_by_<bot_username>'.
TITLE: Sticker set title (1-64 chars).
STICKERS: List of InputSticker objects from MAKE-INPUT-STICKER.
STICKER-FORMAT: 'static', 'animated', or 'video'.
STICKER-TYPE: 'regular', 'mask', or 'custom_emoji'."
  (let ((params `(("user_id" . ,user-id)
                  ("name" . ,name)
                  ("title" . ,title)
                  ("stickers" . ,stickers)
                  ("sticker_format" . ,sticker-format))))
    (when sticker-type (push (cons "sticker_type" sticker-type) params))
    (when needs-repainting (push (cons "needs_repainting" t) params))
    (api-request context "createNewStickerSet" :params (nreverse params))))

;;; ============================================================
;;; Modify Sticker Set
;;; ============================================================

(defun add-sticker-to-set (context user-id name sticker)
  "Add a new sticker to an existing set.

STICKER: InputSticker object from MAKE-INPUT-STICKER."
  (api-request context "addStickerToSet"
               :params `(("user_id" . ,user-id)
                         ("name" . ,name)
                         ("sticker" . ,sticker))))

(defun set-sticker-position-in-set (context sticker position)
  "Move a sticker in a set.

STICKER: File identifier of the sticker.
POSITION: New 0-based position."
  (api-request context "setStickerPositionInSet"
               :params `(("sticker" . ,sticker)
                         ("position" . ,position))))

(defun delete-sticker-from-set (context sticker)
  "Delete a sticker from a set.

STICKER: File identifier of the sticker."
  (api-request context "deleteStickerFromSet"
               :params `(("sticker" . ,sticker))))

(defun set-sticker-emoji-list (context sticker emoji-list)
  "Set the emoji list for a sticker.

EMOJI-LIST: List of 1-20 emoji."
  (api-request context "setStickerEmojiList"
               :params `(("sticker" . ,sticker)
                         ("emoji_list" . ,emoji-list))))

(defun set-sticker-keywords (context sticker &key keywords)
  "Set sticker keywords for search.

KEYWORDS: List of 0-20 keywords."
  (api-request context "setStickerKeywords"
               :params `(("sticker" . ,sticker)
                         ("keywords" . ,(or keywords #())))))

(defun set-sticker-mask-position (context sticker &key mask-position)
  "Set the mask position for a mask sticker."
  (let ((params `(("sticker" . ,sticker))))
    (when mask-position (push (cons "mask_position" mask-position) params))
    (api-request context "setStickerMaskPosition" :params (nreverse params))))

;;; ============================================================
;;; Sticker Set Properties
;;; ============================================================

(defun set-sticker-set-title (context name title)
  "Set the title of a sticker set."
  (api-request context "setStickerSetTitle"
               :params `(("name" . ,name)
                         ("title" . ,title))))

(defun set-sticker-set-thumbnail (context name user-id &key thumbnail)
  "Set the thumbnail of a sticker set.

THUMBNAIL: File ID, URL, or pathname. Pass nil to delete."
  (let ((params `(("name" . ,name)
                  ("user_id" . ,user-id))))
    (when thumbnail
          (push (cons "thumbnail" (if (pathnamep thumbnail)
                                      (namestring thumbnail)
                                      thumbnail))
                params))
    (api-request context "setStickerSetThumbnail" :params (nreverse params))))

(defun set-custom-emoji-sticker-set-thumbnail (context name &key custom-emoji-id)
  "Set custom emoji as sticker set thumbnail."
  (let ((params `(("name" . ,name))))
    (when custom-emoji-id (push (cons "custom_emoji_id" custom-emoji-id) params))
    (api-request context "setCustomEmojiStickerSetThumbnail" :params (nreverse params))))

(defun delete-sticker-set (context name)
  "Delete a sticker set created by the bot."
  (api-request context "deleteStickerSet"
               :params `(("name" . ,name))))
