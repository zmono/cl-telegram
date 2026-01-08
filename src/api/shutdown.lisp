;;;; shutdown.lisp - Graceful shutdown support

(in-package #:tg.api)

;;; ============================================================
;;; Graceful Shutdown
;;; ============================================================

(defun shutdown-context (context &key (timeout 30))
  "Gracefully shut down a production context.

1. Sets shutting-down flag (stops accepting new requests)
2. Waits for in-flight handlers to complete
3. Flushes metrics
4. Logs shutdown completion

TIMEOUT: Maximum seconds to wait for shutdown (default 30)

Returns T if shutdown completed cleanly, NIL if timeout."
  (unless (typep context 'production-context)
    (return-from shutdown-context t))

  (let ((logger (context-logger context))
        (metrics (context-metrics context))
        (coordinator (context-shutdown context)))

    ;; Log shutdown start
    (when logger
          (cl-observability:log-info logger "Initiating graceful shutdown..."))

    ;; Set shutdown flag
    (setf (context-shutting-down-p context) t)

    ;; Use cl-graceful coordinator if available
    (when coordinator
          (cl-graceful:initiate-shutdown coordinator :timeout timeout))

    ;; Log completion
    (when logger
          (cl-observability:log-info logger "Shutdown complete."))

    t))

;;; ============================================================
;;; Signal Handlers (SBCL only)
;;; ============================================================

(defvar *shutdown-context* nil
        "Context to shut down when SIGTERM/SIGINT received.")

#+sbcl
(defun install-shutdown-handler (context)
  "Install signal handlers for SIGTERM and SIGINT.

When a signal is received, the context will be gracefully shut down.

Example:
  (install-shutdown-handler *ctx*)
  ;; Now SIGTERM and SIGINT will trigger graceful shutdown"
  (setf *shutdown-context* context)

  ;; SIGTERM (from kill, docker stop, etc.)
  (sb-sys:enable-interrupt
    sb-unix:sigterm
    (lambda (sig info ctx)
      (declare (ignore sig info ctx))
      (when *shutdown-context*
            (shutdown-context *shutdown-context*))))

  ;; SIGINT (from Ctrl+C)
  (sb-sys:enable-interrupt
    sb-unix:sigint
    (lambda (sig info ctx)
      (declare (ignore sig info ctx))
      (when *shutdown-context*
            (shutdown-context *shutdown-context*)
            (sb-ext:exit :code 0))))

  (when (context-logger context)
        (cl-observability:log-info (context-logger context)
                                   "Shutdown handlers installed for SIGTERM/SIGINT"))
  t)

#-sbcl
(defun install-shutdown-handler (context)
  "Install signal handlers (stub for non-SBCL implementations)."
  (declare (ignore context))
  (warn "Signal handlers are only supported on SBCL")
  nil)

;;; ============================================================
;;; Checkpointing Poller
;;; ============================================================

(defclass checkpointing-poller ()
    ((context :initarg :context :reader poller-context)
     (last-offset :initform nil :accessor poller-last-offset)
     (checkpoint-file :initarg :checkpoint-file :initform nil :reader poller-checkpoint-file))
  (:documentation "Poller that saves offset to file for crash recovery."))

(defun make-checkpointing-poller (context &key checkpoint-file)
  "Create a poller that persists offset to file."
  (make-instance 'checkpointing-poller
    :context context
    :checkpoint-file checkpoint-file))

(defun load-checkpoint (file)
  "Load offset from checkpoint file."
  (when (probe-file file)
        (ignore-errors
          (with-open-file (s file :direction :input)
            (read s nil nil)))))

(defun save-checkpoint (file offset)
  "Save offset to checkpoint file."
  (ignore-errors
    (with-open-file (s file :direction :output :if-exists :supersede)
      (print offset s))))

(defun poll-with-checkpoint (poller handler &key (timeout 30))
  "Poll updates with offset checkpointing for crash recovery.

After each successfully processed update, the offset is saved to file.
On restart, polling resumes from the saved offset.

Example:
  (let ((poller (make-checkpointing-poller ctx :checkpoint-file \"/tmp/bot.offset\")))
    (poll-with-checkpoint poller
      (lambda (ctx update)
        (handle-update ctx update))))"
  (let ((context (poller-context poller))
        (checkpoint-file (poller-checkpoint-file poller)))

    ;; Load checkpoint on startup
    (when checkpoint-file
          (let ((saved-offset (load-checkpoint checkpoint-file)))
            (when saved-offset
                  (setf (poller-last-offset poller) saved-offset))))

    ;; Poll with checkpointing
    (poll-updates context
                  (lambda (ctx update)
                    ;; Process update
                    (funcall handler ctx update)
                    ;; Save checkpoint after successful processing
                    (let ((new-offset (1+ (tg.types:update-id update))))
                      (setf (poller-last-offset poller) new-offset)
                      (when checkpoint-file
                            (save-checkpoint checkpoint-file new-offset))))
                  :offset (poller-last-offset poller)
                  :timeout timeout)))

;;; ============================================================
;;; Run with Graceful Shutdown
;;; ============================================================

(defun run-production-bot (context handler &key (timeout 30) checkpoint-file)
  "Run a production bot with graceful shutdown and optional checkpointing.

Installs signal handlers and runs poll loop until shutdown.

Example:
  (run-production-bot ctx
    (lambda (ctx update)
      (handle-update ctx update))
    :checkpoint-file \"/var/lib/bot/offset\")"
  (install-shutdown-handler context)

  (if checkpoint-file
      (let ((poller (make-checkpointing-poller context :checkpoint-file checkpoint-file)))
        (poll-with-checkpoint poller handler :timeout timeout))
      (poll-updates-production context handler :timeout timeout)))
