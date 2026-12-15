; paredit:ignore-file leftover-inspect-call -- CL-WEAVE's DESCRIBE is the BDD test DSL, not a debugger inspection call.
(in-package #:redis-kit/test)

(describe
    "generated command metadata"
  (it "keeps command declarations inspectable"
    (expect-assertions 6)
    (let* ((spec (redis-kit:redis-command-specification 'redis-kit:get))
           (names (redis-kit:redis-command-specification-names)))
      (expect (redis-kit:redis-command-spec-p spec) :to-be-truthy)
      (expect (redis-kit:redis-command-spec-command spec) :to-equal "GET")
      (expect (redis-kit:redis-command-spec-lambda-list spec)
              :to-satisfy
              (lambda (lambda-list)
                (equal lambda-list
                       '(redis-kit::key &key
                         (redis-kit::decode :utf-8)
                         redis-kit::timeout
                         (redis-kit::retry-safe-p t)))))
      (expect (redis-kit:redis-command-spec-decode spec)
              :to-satisfy
              (lambda (decode-form)
                (eq decode-form 'redis-kit::decode)))
      (expect (member 'redis-kit:get names) :to-be-truthy)
      (expect names
              :to-equal
              (sort (copy-list names) #'string< :key #'symbol-name)))))

  (it "rejects declarations with missing wire arguments"
    (signals error
      (macroexpand-1
       '(redis-kit:define-redis-command
            redis-kit::invalid-test-only-command
            "INVALID"
            (key)))))
(describe "command registration and macro expansion"
          (it "registers a command specification in the active registry"
              (let* ((spec (redis-kit:redis-command-specification (quote redis-kit:get)))
                     (redis-kit::*redis-command-specifications* (make-hash-table)))
                (expect (redis-kit::register-redis-command-specification spec) :to-be spec)
                (expect (redis-kit:redis-command-specification (quote redis-kit:get)) :to-be spec)
                (signals type-error (redis-kit::register-redis-command-specification nil))))
          (it "expands public command and resource macros"
              (expect (first (macroexpand-1 (quote (redis-kit:with-connection (c) c))))
                      :to-be (quote redis-kit:call-with-connection))
              (progn
                (expect (first (macroexpand-1 (quote (redis-kit::with-pool (c pool) c))))
                        :to-be (quote redis-kit:call-with-pool-connection))
                (let ((expanded (macroexpand-1 (quote (redis-kit::with-pool (c pool :timeout 1) c)))))
                  (expect (first expanded) :to-be (quote redis-kit:call-with-pool-connection))
                  (expect (getf (cdddr expanded) :timeout) :to-be 1)))
              (expect (first (macroexpand-1 (quote (redis-kit::with-command-metrics (m x) m))))
                      :to-be (quote let))
              (expect (first (macroexpand-1 (quote (redis-kit::%with-command-journal (c n) c))))
                      :to-be (quote let))
              (expect (first (macroexpand-1 (quote (redis-kit:define-redis-command redis-kit::test-only "TEST" (key) :arguments (list key)))))
                      :to-be (quote progn))))
