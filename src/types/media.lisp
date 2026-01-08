;;;; media.lisp - Media types (Photo, Document, etc.)

(in-package #:tg.types)

;;; ============================================================
;;; File (Base info)
;;; ============================================================

(defclass file ()
    ((file-id
      :initarg :file-id
      :reader file-id
      :type string
      :documentation "Identifier for this file, which can be used to download or reuse the file")
     (file-unique-id
      :initarg :file-unique-id
      :reader file-unique-id
      :type string
      :documentation "Unique identifier for this file, which is supposed to be the same over time and for different bots")
     (file-size
      :initarg :file-size
      :initform nil
      :reader file-size
      :type (or integer null)
      :documentation "File size in bytes")
     (file-path
      :initarg :file-path
      :initform nil
      :reader file-path
      :type (or string null)
      :documentation "File path. Use https://api.telegram.org/file/bot<token>/<file_path> to get the file."))
  (:documentation "Represents a file ready to be downloaded."))

(defmethod from-json ((type (eql 'file)) data context)
  (make-instance 'file
    :file-id (getj data "file_id")
    :file-unique-id (getj data "file_unique_id")
    :file-size (getj data "file_size")
    :file-path (getj data "file_path")))

;;; ============================================================
;;; PhotoSize
;;; ============================================================

(defclass photo-size ()
    ((file-id :initarg :file-id :reader file-id :type string)
     (file-unique-id :initarg :file-unique-id :reader file-unique-id :type string)
     (width :initarg :width :reader photo-width :type integer)
     (height :initarg :height :reader photo-height :type integer)
     (file-size :initarg :file-size :reader file-size :type (or integer null))))

(defmethod from-json ((type (eql 'photo-size)) data context)
  (make-instance 'photo-size
    :file-id (getj data "file_id")
    :file-unique-id (getj data "file_unique_id")
    :width (getj data "width")
    :height (getj data "height")
    :file-size (getj data "file_size")))

;;; ============================================================
;;; Document
;;; ============================================================

(defclass document ()
    ((file-id :initarg :file-id :reader file-id :type string)
     (file-unique-id :initarg :file-unique-id :reader file-unique-id :type string)
     (thumb
      :initarg :thumb
      :initform nil
      :reader document-thumb
      :type (or photo-size null))
     (file-name
      :initarg :file-name
      :initform nil
      :reader document-file-name
      :type (or string null))
     (mime-type
      :initarg :mime-type
      :initform nil
      :reader document-mime-type
      :type (or string null))
     (file-size
      :initarg :file-size
      :initform nil
      :reader file-size
      :type (or integer null))))

(defmethod from-json ((type (eql 'document)) data context)
  (make-instance 'document
    :file-id (getj data "file_id")
    :file-unique-id (getj data "file_unique_id")
    :thumb (when (getj data "thumb")
                 (from-json 'photo-size (getj data "thumb") context))
    :file-name (getj data "file_name")
    :mime-type (getj data "mime_type")
    :file-size (getj data "file_size")))
