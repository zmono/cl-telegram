;;;; updates.lisp - Update polling

(in-package #:tg.api)

;;; ============================================================
;;; getUpdates
;;; ============================================================

(defun get-updates (context &key offset limit timeout allowed-updates)
  "Get pending updates using long polling.

OFFSET: Identifier of first update to return
LIMIT: Maximum number of updates (1-100, default 100)
TIMEOUT: Long polling timeout in seconds (default 30)
ALLOWED-UPDATES: List of update types to receive

Returns a list of UPDATE objects.

Example:
  (get-updates ctx :timeout 30)"
  (let ((params nil))
    (when offset
      (push (cons "offset" offset) params))
    (when limit
      (push (cons "limit" limit) params))
    (when timeout
      (push (cons "timeout" timeout) params))
    (when allowed-updates
      (push (cons "allowed_updates" allowed-updates) params))
    (let ((result (api-request context "getUpdates" 
                               :params (when params (nreverse params)))))
      (mapcar (lambda (update-data)
                (tg.types:from-json 'tg.types:update update-data context))
              result))))

;;; ============================================================
;;; Polling Loop
;;; ============================================================

(defun poll-updates (context handler &key (timeout 30) offset)
  "Start polling for updates and call HANDLER for each.

CONTEXT: TG context
HANDLER: Function (context update) called for each update
TIMEOUT: Long-polling timeout (default 30)
OFFSET: Starting offset (default: nil = from beginning)

This function blocks and polls continuously until interrupted.
Use Ctrl+C or call from a separate thread.

Example:
  (poll-updates ctx
    (lambda (ctx update)
      (when-let ((msg (update-message update)))
        (when (message-text msg)
          (reply ctx msg (message-text msg))))))"
  (let ((current-offset offset))
    (loop
      (handler-case
          (let ((updates (get-updates context 
                                       :offset current-offset
                                       :timeout timeout)))
            (dolist (update updates)
              ;; Process update
              (handler-case
                  (funcall handler context update)
                (error (e)
                  (format *error-output* 
                          "~&Error processing update ~d: ~a~%"
                          (tg.types:update-id update) e)))
              ;; Advance offset
              (setf current-offset (1+ (tg.types:update-id update)))))
        ;; Handle network errors gracefully
        (tg-network-error (e)
          (format *error-output* "~&Network error: ~a, retrying...~%" e)
          (sleep 5))
        (tg-too-many-requests (e)
          (let ((retry-after (tg-too-many-requests-retry-after e)))
            (format *error-output* "~&Rate limited, waiting ~d seconds...~%" retry-after)
            (sleep retry-after)))))))
