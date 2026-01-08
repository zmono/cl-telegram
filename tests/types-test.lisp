;;;; types-test.lisp - Tests for type parsing

(in-package #:tg/tests)

(in-suite tg-tests)

;;; ============================================================
;;; User Tests
;;; ============================================================

(test user-from-json
  "Test parsing User from JSON"
  (let* ((json-data '(("id" . 123)
                      ("is_bot" . t)
                      ("first_name" . "TestBot")
                      ("username" . "test_bot")
                      ("language_code" . "en")))
         (user (tg.types:from-json 'tg.types:user json-data nil)))
    (is (= 123 (tg.types:user-id user)))
    (is (tg.types:user-bot-p user))
    (is (string= "TestBot" (tg.types:user-first-name user)))
    (is (string= "test_bot" (tg.types:user-username user)))
    (is (string= "en" (tg.types:user-language-code user)))))

(test user-optional-fields
  "Test User with missing optional fields"
  (let* ((json-data '(("id" . 456)
                      ("is_bot" . nil)
                      ("first_name" . "Alice")))
         (user (tg.types:from-json 'tg.types:user json-data nil)))
    (is (= 456 (tg.types:user-id user)))
    (is (not (tg.types:user-bot-p user)))
    (is (null (tg.types:user-username user)))
    (is (null (tg.types:user-last-name user)))))

(test user-predicate
  "Test user-p predicate"
  (let ((user (tg.types:make-user :id 1 :is-bot nil :first-name "Test")))
    (is (tg.types:user-p user))
    (is (not (tg.types:user-p "not a user")))
    (is (not (tg.types:user-p nil)))))

;;; ============================================================
;;; Chat Tests
;;; ============================================================

(test chat-from-json
  "Test parsing Chat from JSON"
  (let* ((json-data '(("id" . 789)
                      ("type" . "supergroup")
                      ("title" . "Test Group")
                      ("username" . "testgroup")))
         (chat (tg.types:from-json 'tg.types:chat json-data nil)))
    (is (= 789 (tg.types:chat-id chat)))
    (is (eq :supergroup (tg.types:chat-type chat)))
    (is (string= "Test Group" (tg.types:chat-title chat)))
    (is (string= "testgroup" (tg.types:chat-username chat)))))

(test chat-type-predicates
  "Test chat type predicates"
  (let ((private (tg.types:make-chat :id 1 :type :private))
        (group (tg.types:make-chat :id 2 :type :group))
        (super (tg.types:make-chat :id 3 :type :supergroup))
        (chan (tg.types:make-chat :id 4 :type :channel)))
    (is (tg.types:chat-private-p private))
    (is (not (tg.types:chat-private-p group)))
    (is (tg.types:chat-group-p group))
    (is (tg.types:chat-supergroup-p super))
    (is (tg.types:chat-channel-p chan))))

;;; ============================================================
;;; Message Tests
;;; ============================================================

(test message-from-json
  "Test parsing Message from JSON"
  (let* ((json-data '(("message_id" . 42)
                      ("from" . (("id" . 123)
                                 ("is_bot" . nil)
                                 ("first_name" . "Alice")))
                      ("chat" . (("id" . 456)
                                 ("type" . "private")))
                      ("date" . 1234567890)
                      ("text" . "Hello, world!")))
         (msg (tg.types:from-json 'tg.types:message json-data nil)))
    (is (= 42 (tg.types:message-id msg)))
    (is (tg.types:user-p (tg.types:message-from msg)))
    (is (string= "Alice" (tg.types:user-first-name (tg.types:message-from msg))))
    (is (tg.types:chat-p (tg.types:message-chat msg)))
    (is (= 1234567890 (tg.types:message-date msg)))
    (is (string= "Hello, world!" (tg.types:message-text msg)))))

;;; ============================================================
;;; Update Tests
;;; ============================================================

(test update-from-json
  "Test parsing Update from JSON"
  (let* ((json-data '(("update_id" . 999)
                      ("message" . (("message_id" . 1)
                                    ("chat" . (("id" . 123)
                                               ("type" . "private")))
                                    ("date" . 1234567890)
                                    ("text" . "Test")))))
         (update (tg.types:from-json 'tg.types:update json-data nil)))
    (is (= 999 (tg.types:update-id update)))
    (is (tg.types:message-p (tg.types:update-message update)))
    (is (null (tg.types:update-edited-message update)))))
