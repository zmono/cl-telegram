;;;; api-test.lisp - Tests for API layer

(in-package #:tg/tests)

(in-suite tg-tests)

;;; ============================================================
;;; Context Tests
;;; ============================================================

(test context-creation
  "Test context creation with defaults"
  (let ((ctx (telegram:make-context :token "TEST_TOKEN")))
    (is (string= "TEST_TOKEN" (tg.api:context-token ctx)))
    (is (string= "https://api.telegram.org" (tg.api:context-api-url ctx)))
    (is (not (null (tg.api:context-http ctx))))
    (is (not (null (tg.api:context-json ctx))))))

(test context-requires-token
  "Test that context creation requires token"
  (signals error
    (telegram:make-context)))

;;; ============================================================
;;; API Request Tests
;;; ============================================================

(test get-me-request
  "Test getMe API call"
  (with-mock-telegram (ctx (200 *test-user-json*))
    (let ((user (telegram:get-me ctx)))
      (is (tg.types:user-p user))
      (is (= 123 (tg.types:user-id user)))
      (is (string= "TestBot" (tg.types:user-first-name user)))
      (is (string= "test_bot" (tg.types:user-username user))))))

(test send-message-request
  "Test sendMessage API call"
  (with-mock-telegram (ctx (200 *test-message-json*))
    (let ((msg (tg.api:send-message ctx 456 "Test message")))
      (is (tg.types:message-p msg))
      (is (= 1 (tg.types:message-id msg))))))

(test get-updates-request
  "Test getUpdates API call"
  (with-mock-telegram (ctx (200 *test-updates-json*))
    (let ((updates (tg.api:get-updates ctx)))
      (is (= 1 (length updates)))
      (is (tg.types:update-p (first updates)))
      (is (= 1 (tg.types:update-id (first updates)))))))

;;; ============================================================
;;; Error Handling Tests
;;; ============================================================

(test api-error-handling
  "Test API error is signaled correctly"
  (let ((error-response "{\"ok\":false,\"error_code\":401,\"description\":\"Unauthorized\"}"))
    (with-mock-telegram (ctx (401 error-response))
      (signals tg.conditions:tg-unauthorized
        (telegram:get-me ctx)))))

(test rate-limit-error
  "Test rate limit error with retry-after"
  (let ((error-response "{\"ok\":false,\"error_code\":429,\"description\":\"Too Many Requests\",\"parameters\":{\"retry_after\":30}}"))
    (with-mock-telegram (ctx (429 error-response))
      (handler-case
          (telegram:get-me ctx)
        (tg.conditions:tg-too-many-requests (e)
          (is (= 30 (tg.conditions:tg-too-many-requests-retry-after e))))))))

;;; ============================================================
;;; Request Recording Tests
;;; ============================================================

(test request-url-format
  "Test API URL is correctly formatted"
  (with-mock-telegram (ctx (200 *test-user-json*))
    (telegram:get-me ctx)
    (let* ((http (tg.api:context-http ctx))
           (last-req (mock-last-request http))
           (url (second last-req)))
      (is (search "bot" url))
      (is (search "TEST_TOKEN" url))
      (is (search "getMe" url)))))

(test send-message-params
  "Test sendMessage sends correct parameters"
  (with-mock-telegram (ctx (200 *test-message-json*))
    (tg.api:send-message ctx 12345 "Hello" :parse-mode :markdown)
    (let* ((http (tg.api:context-http ctx))
           (last-req (mock-last-request http))
           (body (fourth last-req)))
      (is (search "chat_id" body))
      (is (search "12345" body))
      (is (search "Hello" body))
      (is (search "parse_mode" body)))))
