(defsystem "i18n-protocol"
  :version "0.2.0"
  :description "CLOS i18n protocol for cl-stack (locales, MessageFormat 2 templating, plural/select, catalogs)"
  :author "Nikolai Matiushev"
  :license "MIT"
  :depends-on ()

  :serial t
  :pathname "src"
  :components ((:file "package")
               (:file "conditions")
               (:file "backend")
               (:file "locale")
               (:file "message")
               (:file "catalog")
               (:file "memory"))
  :in-order-to ((test-op (test-op "i18n-protocol/tests"))))

(defsystem "i18n-protocol/tests"
  :depends-on ("i18n-protocol" (:version "rove" "0.15.1") (:version "rove-fixtures" "0.1.2"))
  :pathname "tests"
  :serial t
  :components ((:file "package")
               (:file "protocol-test")
               (:file "memory-test"))
  :perform (test-op (o c)
                    (unless (symbol-call :rove :run c)
                      (error "tests failed for ~A" (component-name c)))))
