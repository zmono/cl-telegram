;;;; generate-types.lisp - Telegram API type code generator
;;;; 
;;;; Generates CLOS type definitions from a simplified type specification.
;;;; This allows maintaining 100+ types with minimal manual effort.
;;;;
;;;; Usage:
;;;;   (load "tools/generate-types.lisp")
;;;;   (tg.generator:generate-all)

(defpackage #:tg.generator
  (:use #:cl)
  (:export #:generate-all
           #:generate-type
           #:*type-specs*
           #:*output-directory*))

(in-package #:tg.generator)

;;; ============================================================
;;; Configuration
;;; ============================================================

(defvar *output-directory* 
  (merge-pathnames "src/types/generated/" 
                   (asdf:system-source-directory :tg))
  "Directory for generated type files.")

;;; ============================================================
;;; Type Specification Format
;;; ============================================================

;; Each type spec is:
;; (type-name
;;   :doc "Documentation string"
;;   :fields ((field-name type &key json-name optional doc) ...))
;;
;; Types:
;;   :integer, :string, :boolean
;;   (:optional T) - nullable type
;;   (:list T) - array of T
;;   (:or T1 T2 ...) - union type
;;   type-name - reference to another type

(defvar *type-specs* '()
  "List of type specifications to generate.")

;;; ============================================================
;;; Core Telegram Types (Subset for Initial Implementation)
;;; ============================================================

(setf *type-specs*
  '(
    ;; ============== Basic Types ==============
    
    (photo-size
     :doc "Represents one size of a photo or file thumbnail."
     :fields ((file-id :string :doc "Identifier for this file")
              (file-unique-id :string :doc "Unique identifier for this file")
              (width :integer :doc "Photo width")
              (height :integer :doc "Photo height")
              (file-size (:optional :integer) :doc "File size in bytes")))
    
    (audio
     :doc "Represents an audio file."
     :fields ((file-id :string)
              (file-unique-id :string)
              (duration :integer :doc "Duration in seconds")
              (performer (:optional :string))
              (title (:optional :string))
              (file-name (:optional :string))
              (mime-type (:optional :string))
              (file-size (:optional :integer))
              (thumbnail (:optional photo-size))))
    
    (document
     :doc "Represents a general file."
     :fields ((file-id :string)
              (file-unique-id :string)
              (thumbnail (:optional photo-size))
              (file-name (:optional :string))
              (mime-type (:optional :string))
              (file-size (:optional :integer))))
    
    (video
     :doc "Represents a video file."
     :fields ((file-id :string)
              (file-unique-id :string)
              (width :integer)
              (height :integer)
              (duration :integer)
              (thumbnail (:optional photo-size))
              (file-name (:optional :string))
              (mime-type (:optional :string))
              (file-size (:optional :integer))))
    
    (animation
     :doc "Represents an animation file (GIF or video without sound)."
     :fields ((file-id :string)
              (file-unique-id :string)
              (width :integer)
              (height :integer)
              (duration :integer)
              (thumbnail (:optional photo-size))
              (file-name (:optional :string))
              (mime-type (:optional :string))
              (file-size (:optional :integer))))
    
    (voice
     :doc "Represents a voice note."
     :fields ((file-id :string)
              (file-unique-id :string)
              (duration :integer)
              (mime-type (:optional :string))
              (file-size (:optional :integer))))
    
    (video-note
     :doc "Represents a video message."
     :fields ((file-id :string)
              (file-unique-id :string)
              (length :integer :doc "Video width and height")
              (duration :integer)
              (thumbnail (:optional photo-size))
              (file-size (:optional :integer))))
    
    (contact
     :doc "Represents a phone contact."
     :fields ((phone-number :string)
              (first-name :string)
              (last-name (:optional :string))
              (user-id (:optional :integer))
              (vcard (:optional :string))))
    
    (location
     :doc "Represents a point on the map."
     :fields ((longitude :float :doc "Longitude")
              (latitude :float :doc "Latitude")
              (horizontal-accuracy (:optional :float))
              (live-period (:optional :integer))
              (heading (:optional :integer))
              (proximity-alert-radius (:optional :integer))))
    
    (venue
     :doc "Represents a venue."
     :fields ((location location)
              (title :string)
              (address :string)
              (foursquare-id (:optional :string))
              (foursquare-type (:optional :string))
              (google-place-id (:optional :string))
              (google-place-type (:optional :string))))
    
    (poll-option
     :doc "Contains information about one answer option in a poll."
     :fields ((text :string)
              (voter-count :integer)))
    
    (poll
     :doc "Contains information about a poll."
     :fields ((id :string)
              (question :string)
              (options (:list poll-option))
              (total-voter-count :integer)
              (is-closed :boolean)
              (is-anonymous :boolean)
              (type :string :doc "poll or quiz")
              (allows-multiple-answers :boolean)
              (correct-option-id (:optional :integer))
              (explanation (:optional :string))
              (open-period (:optional :integer))
              (close-date (:optional :integer))))
    
    (dice
     :doc "Represents an animated emoji that displays a random value."
     :fields ((emoji :string)
              (value :integer)))
    
    ;; ============== Stickers ==============
    
    (sticker
     :doc "Represents a sticker."
     :fields ((file-id :string)
              (file-unique-id :string)
              (type :string :doc "regular, mask, or custom_emoji")
              (width :integer)
              (height :integer)
              (is-animated :boolean)
              (is-video :boolean)
              (thumbnail (:optional photo-size))
              (emoji (:optional :string))
              (set-name (:optional :string))
              (file-size (:optional :integer))))
    
    ;; ============== Inline Keyboard ==============
    
    (inline-keyboard-button
     :doc "Represents one button of an inline keyboard."
     :fields ((text :string)
              (url (:optional :string))
              (callback-data (:optional :string))
              (switch-inline-query (:optional :string))
              (switch-inline-query-current-chat (:optional :string))))
    
    (inline-keyboard-markup
     :doc "Represents an inline keyboard."
     :fields ((inline-keyboard (:list (:list inline-keyboard-button)))))
    
    (reply-keyboard-button
     :doc "Represents one button of the reply keyboard."
     :fields ((text :string)
              (request-contact (:optional :boolean))
              (request-location (:optional :boolean))))
    
    (reply-keyboard-markup
     :doc "Represents a custom keyboard with reply options."
     :fields ((keyboard (:list (:list reply-keyboard-button)))
              (is-persistent (:optional :boolean))
              (resize-keyboard (:optional :boolean))
              (one-time-keyboard (:optional :boolean))
              (input-field-placeholder (:optional :string))
              (selective (:optional :boolean))))
    
    (reply-keyboard-remove
     :doc "Requests removal of the reply keyboard."
     :fields ((remove-keyboard :boolean :json-name "remove_keyboard")
              (selective (:optional :boolean))))
    
    (force-reply
     :doc "Forces a reply from the user."
     :fields ((force-reply :boolean :json-name "force_reply")
              (input-field-placeholder (:optional :string))
              (selective (:optional :boolean))))
    
    ;; ============== Callback Query ==============
    
    (callback-query
     :doc "Represents an incoming callback query from an inline keyboard."
     :fields ((id :string)
              (from user)
              (message (:optional message))
              (inline-message-id (:optional :string))
              (chat-instance :string)
              (data (:optional :string))
              (game-short-name (:optional :string))))
    
    ;; ============== Chat Member ==============
    
    (chat-member-owner
     :doc "Represents a chat member that owns the chat."
     :fields ((status :string)
              (user user)
              (is-anonymous :boolean)
              (custom-title (:optional :string))))
    
    (chat-member-administrator
     :doc "Represents a chat administrator."
     :fields ((status :string)
              (user user)
              (can-be-edited :boolean)
              (is-anonymous :boolean)
              (can-manage-chat :boolean)
              (can-delete-messages :boolean)
              (can-manage-video-chats :boolean)
              (can-restrict-members :boolean)
              (can-promote-members :boolean)
              (can-change-info :boolean)
              (can-invite-users :boolean)
              (can-post-messages (:optional :boolean))
              (can-edit-messages (:optional :boolean))
              (can-pin-messages (:optional :boolean))
              (custom-title (:optional :string))))
    
    (chat-member-member
     :doc "Represents a regular chat member."
     :fields ((status :string)
              (user user)))
    
    (chat-member-restricted
     :doc "Represents a restricted chat member."
     :fields ((status :string)
              (user user)
              (is-member :boolean)
              (can-send-messages :boolean)
              (can-send-audios :boolean)
              (can-send-documents :boolean)
              (can-send-photos :boolean)
              (can-send-videos :boolean)
              (can-send-video-notes :boolean)
              (can-send-voice-notes :boolean)
              (can-send-polls :boolean)
              (can-send-other-messages :boolean)
              (can-add-web-page-previews :boolean)
              (can-change-info :boolean)
              (can-invite-users :boolean)
              (can-pin-messages :boolean)
              (until-date :integer)))
    
    (chat-member-left
     :doc "Represents a user that is not a member of the chat."
     :fields ((status :string)
              (user user)))
    
    (chat-member-banned
     :doc "Represents a banned chat member."
     :fields ((status :string)
              (user user)
              (until-date :integer)))
    
    ;; ============== Bot Commands ==============
    
    (bot-command
     :doc "Represents a bot command."
     :fields ((command :string :doc "Command text without /")
              (description :string :doc "Description of the command")))
    
    (bot-command-scope-default
     :doc "Default scope for commands."
     :fields ((type :string)))
    
    (bot-command-scope-all-private-chats
     :doc "Scope for all private chats."
     :fields ((type :string)))
    
    (bot-command-scope-all-group-chats
     :doc "Scope for all group chats."
     :fields ((type :string)))
    
    (bot-command-scope-chat
     :doc "Scope for a specific chat."
     :fields ((type :string)
              (chat-id :integer)))
    
    ;; ============== File ==============
    
    (file
     :doc "Represents a file ready to be downloaded."
     :fields ((file-id :string)
              (file-unique-id :string)
              (file-size (:optional :integer))
              (file-path (:optional :string) :doc "Use to download the file")))
    ))

;;; ============================================================
;;; Code Generation Utilities
;;; ============================================================

(defun lisp-name-to-json-name (lisp-name)
  "Convert Lisp name (keyword or symbol) to JSON snake_case string."
  (substitute #\_ #\- (string-downcase (string lisp-name))))

(defun format-lisp-type (type-spec)
  "Convert type spec to Lisp type declaration."
  (cond
    ((eq type-spec :string) 'string)
    ((eq type-spec :integer) 'integer)
    ((eq type-spec :float) 'double-float)
    ((eq type-spec :boolean) 'boolean)
    ((and (listp type-spec) (eq (car type-spec) :optional))
     `(or ,(format-lisp-type (cadr type-spec)) null))
    ((and (listp type-spec) (eq (car type-spec) :list))
     'list)
    ((symbolp type-spec) type-spec)
    (t t)))

(defun optional-type-p (type-spec)
  "Return T if type-spec is optional."
  (and (listp type-spec) (eq (car type-spec) :optional)))

(defun inner-type (type-spec)
  "Get the inner type of an optional or list type."
  (if (and (listp type-spec) (member (car type-spec) '(:optional :list)))
      (cadr type-spec)
      type-spec))

;;; ============================================================
;;; DEFCLASS Generator
;;; ============================================================

(defun generate-slot-def (field-spec)
  "Generate a slot definition from field spec."
  (destructuring-bind (name type &key json-name doc) field-spec
    (let ((slot-name name)
          (accessor-name name)
          (initarg (intern (string name) :keyword))
          (lisp-type (format-lisp-type type))
          (optional-p (optional-type-p type)))
      `(,slot-name
        :initarg ,initarg
        :reader ,accessor-name
        ,@(when optional-p '(:initform nil))
        :type ,lisp-type
        ,@(when doc `(:documentation ,doc))))))

(defun generate-defclass (type-spec)
  "Generate DEFCLASS form from type spec."
  (destructuring-bind (name &key doc fields) type-spec
    `(defclass ,name ()
       ,(mapcar #'generate-slot-def fields)
       ,@(when doc `((:documentation ,doc))))))

;;; ============================================================
;;; Constructor Generator
;;; ============================================================

(defun generate-constructor (type-spec)
  "Generate MAKE-xxx constructor function."
  (destructuring-bind (name &key doc fields) type-spec
    (declare (ignore doc))
    (let ((constructor-name (intern (format nil "MAKE-~a" name)))
          (params (mapcar (lambda (f) 
                           (let ((fname (car f))
                                 (optional-p (optional-type-p (cadr f))))
                             (if optional-p
                                 `(,fname nil)
                                 fname)))
                          fields)))
      `(defun ,constructor-name (&key ,@params)
         (make-instance ',name
                        ,@(loop for f in fields
                                for fname = (car f)
                                for kw = (intern (string fname) :keyword)
                                collect kw collect fname))))))

;;; ============================================================
;;; Predicate Generator
;;; ============================================================

(defun generate-predicate (type-spec)
  "Generate TYPE-P predicate function."
  (let* ((name (car type-spec))
         (pred-name (intern (format nil "~a-P" name))))
    `(defun ,pred-name (object)
       ,(format nil "Return T if OBJECT is a ~a." name)
       (typep object ',name))))

;;; ============================================================
;;; PRINT-OBJECT Generator
;;; ============================================================

(defun generate-print-object (type-spec)
  "Generate PRINT-OBJECT method."
  (destructuring-bind (name &key doc fields) type-spec
    (declare (ignore doc))
    (let ((first-field (caar fields)))
      `(defmethod print-object ((obj ,name) stream)
         (print-unreadable-object (obj stream :type t)
           (format stream "~a" (,first-field obj)))))))

;;; ============================================================
;;; FROM-JSON Generator
;;; ============================================================

(defun generate-from-json-field (field-spec)
  "Generate code to parse one field from JSON."
  (destructuring-bind (name type &key json-name doc) field-spec
    (declare (ignore doc))
    (let ((json-key (or json-name (lisp-name-to-json-name name)))
          (inner (inner-type type)))
      (cond
        ;; Primitive types
        ((member inner '(:string :integer :float :boolean))
         `(getj data ,json-key))
        ;; List of primitives
        ((and (listp type) (eq (car type) :list)
              (member (cadr type) '(:string :integer :float :boolean)))
         `(getj data ,json-key))
        ;; List of objects
        ((and (listp type) (eq (car type) :list)
              (listp (cadr type)) (eq (caadr type) :list))
         ;; List of lists (e.g., keyboard layouts)
         `(let ((rows (getj data ,json-key)))
            (when rows
              (mapcar (lambda (row)
                        (mapcar (lambda (item)
                                  (from-json ',(cadr (cadr type)) item context))
                                row))
                      rows))))
        ((and (listp type) (eq (car type) :list))
         `(let ((items (getj data ,json-key)))
            (when items
              (mapcar (lambda (item)
                        (from-json ',inner item context))
                      items))))
        ;; Nested object
        ((symbolp inner)
         (if (optional-type-p type)
             `(let ((nested (getj data ,json-key)))
                (when nested
                  (from-json ',inner nested context)))
             `(from-json ',inner (getj data ,json-key) context)))
        (t `(getj data ,json-key))))))

(defun generate-from-json (type-spec)
  "Generate FROM-JSON method."
  (destructuring-bind (name &key doc fields) type-spec
    (declare (ignore doc))
    (let ((constructor (intern (format nil "MAKE-~a" name))))
      `(defmethod from-json ((type (eql ',name)) data context)
         (,constructor
          ,@(loop for f in fields
                  for fname = (car f)
                  for kw = (intern (string fname) :keyword)
                  collect kw
                  collect (generate-from-json-field f)))))))

;;; ============================================================
;;; TO-JSON Generator
;;; ============================================================

(defun generate-to-json (type-spec)
  "Generate TO-JSON method."
  (destructuring-bind (name &key doc fields) type-spec
    (declare (ignore doc))
    `(defmethod to-json ((obj ,name) context)
       (let ((result nil))
         ,@(loop for f in fields
                 for fname = (car f)
                 for type = (cadr f)
                 for json-key = (or (getf (cddr f) :json-name)
                                    (lisp-name-to-json-name fname))
                 for optional-p = (optional-type-p type)
                 collect (if optional-p
                             `(when (,fname obj)
                                (push (cons ,json-key 
                                           ,(if (symbolp (inner-type type))
                                                `(to-json (,fname obj) context)
                                                `(,fname obj)))
                                      result))
                             `(push (cons ,json-key
                                         ,(if (symbolp (inner-type type))
                                              `(to-json (,fname obj) context)
                                              `(,fname obj)))
                                    result)))
         (nreverse result)))))

;;; ============================================================
;;; Full Type File Generator
;;; ============================================================

(defun generate-type-file (type-spec)
  "Generate complete file content for a type."
  (let ((name (car type-spec)))
    (with-output-to-string (s)
      (format s ";;;; ~a.lisp - Generated type definition~%" 
              (string-downcase name))
      (format s ";;;; AUTO-GENERATED - DO NOT EDIT~%~%")
      (format s "(in-package #:tg.types)~%~%")
      
      ;; DEFCLASS
      (format s "~s~%~%" (generate-defclass type-spec))
      
      ;; PRINT-OBJECT
      (format s "~s~%~%" (generate-print-object type-spec))
      
      ;; Constructor
      (format s "~s~%~%" (generate-constructor type-spec))
      
      ;; Predicate
      (format s "~s~%~%" (generate-predicate type-spec))
      
      ;; FROM-JSON
      (format s "~s~%~%" (generate-from-json type-spec))
      
      ;; TO-JSON
      (format s "~s~%" (generate-to-json type-spec)))))

;;; ============================================================
;;; File Writing
;;; ============================================================

(defun write-type-file (type-spec)
  "Write generated code to file."
  (let* ((name (car type-spec))
         (filename (format nil "~a.lisp" (string-downcase name)))
         (path (merge-pathnames filename *output-directory*)))
    (ensure-directories-exist path)
    (with-open-file (out path :direction :output :if-exists :supersede)
      (write-string (generate-type-file type-spec) out))
    (format t "Generated: ~a~%" path)
    path))

(defun generate-all ()
  "Generate all type definitions."
  (format t "~%Generating ~d types...~%" (length *type-specs*))
  (let ((files (mapcar #'write-type-file *type-specs*)))
    (format t "~%Done! Generated ~d files.~%" (length files))
    files))

(defun generate-type (name)
  "Generate a single type by name."
  (let ((spec (find name *type-specs* :key #'car)))
    (if spec
        (write-type-file spec)
        (error "Type ~a not found in *type-specs*" name))))
