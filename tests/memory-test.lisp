(in-package #:i18n-protocol/tests)

;;; 0.2.0: message context, gettext plural forms, the in-memory catalog,
;;; I18N-MISSING-MESSAGE with USE-VALUE.

(defun de-catalog ()
  (make-memory-catalog
   :locale "de"
   :messages '(("Hello" "Hallo")
               ("Open" "Öffnen" :context "verb")
               ("Open" "Offen" :context "adjective")
               ("%(num)d apple" #("%(num)d Apfel" "%(num)d Äpfel"))
               ("%(num)d file" #("%(num)d Datei (Menü)" "%(num)d Dateien (Menü)")
                :context "menu"))))

(defun ru-catalog ()
  (make-memory-catalog
   :locale "ru"
   :messages '(("%(num)d apple" #("%(num)d яблоко" "%(num)d яблока" "%(num)d яблок")))))

(deftest memory-catalog-is-a-catalog
  (let ((c (de-catalog)))
    (ok (typep c 'message-catalog))
    (ok (typep c 'memory-catalog))
    (ok (equal (catalog-locale c) "de"))
    (ok (typep (catalog-backend c) 'memory-i18n-backend))
    (ok (equal (backend-capabilities (catalog-backend c)) '(:catalog)))))

(deftest memory-catalog-without-global-backend
  (let ((*i18n-backend* nil)
        (c (de-catalog)))
    (ok (equal (catalog-message c "Hello") "Hallo"))
    (ok (equal (catalog-get c "Hello") "Hallo"))
    (ok (catalog-has-p c "Hello"))
    (ok (not (catalog-has-p c "Bye")))
    (ok (null (catalog-message c "Bye")))
    (ok (equal (catalog-get c "Bye" :default "d") "d"))
    (ok (equal (translate "Hello" nil :catalog c) "Hallo"))
    (ok (equal (with-catalog c (translate "Hello")) "Hallo"))))

(deftest message-context
  (let ((c (de-catalog)))
    (ok (equal (catalog-message c "Open" :context "verb") "Öffnen"))
    (ok (equal (catalog-message c "Open" :context "adjective") "Offen"))
    (ok (null (catalog-message c "Open")) "no entry without context")
    (ok (null (catalog-message c "Open" :context "noun")))
    (ok (catalog-has-p c "Open" :context "verb"))
    (ok (not (catalog-has-p c "Open")))
    (ok (equal (translate "Open" nil :catalog c :context "verb") "Öffnen"))
    (ok (equal (message-context-key "verb" "Open")
               (format nil "verb~COpen" (code-char 4))))
    (ok (equal (message-context-key nil "Open") "Open"))
    (ok (equal (catalog-get c (message-context-key "verb" "Open")) "Öffnen")
        "gettext's msgctxt EOT msgid key")))

(deftest gettext-plural-forms
  (let ((de (de-catalog))
        (ru (ru-catalog)))
    (ok (equal (catalog-message de "%(num)d apple" :count 1) "%(num)d Apfel"))
    (ok (equal (catalog-message de "%(num)d apple" :count 0) "%(num)d Äpfel"))
    (ok (equal (catalog-message de "%(num)d apple" :count 5) "%(num)d Äpfel"))
    (ok (equal (catalog-message de "%(num)d apple") "%(num)d Apfel") "no count: form 0")
    (ok (equal (catalog-message de "%(num)d file" :count 2 :context "menu")
               "%(num)d Dateien (Menü)"))
    (ok (equal (catalog-message de "Hello" :count 3) "Hallo") "a single form for any count")
    (ok (equal (loop for n in '(1 2 5 11 21 22 25 111)
                     collect (catalog-message ru "%(num)d apple" :count n))
               '("%(num)d яблоко" "%(num)d яблока" "%(num)d яблок" "%(num)d яблок"
                 "%(num)d яблоко" "%(num)d яблока" "%(num)d яблок" "%(num)d яблок")))))

(deftest plural-form-rules
  (ok (equal (mapcar (gettext-plural-form "en") '(0 1 2)) '(1 0 1)))
  (ok (equal (mapcar (gettext-plural-form "de-AT") '(0 1 2)) '(1 0 1)))
  (ok (equal (mapcar (gettext-plural-form "fr") '(0 1 2)) '(0 0 1)))
  (ok (equal (mapcar (gettext-plural-form "ja") '(0 1 2)) '(0 0 0)))
  (ok (equal (mapcar (gettext-plural-form "ru") '(1 2 5 21 12)) '(0 1 2 0 2)))
  (ok (equal (mapcar (gettext-plural-form "pl") '(1 2 5 22 12)) '(0 1 2 1 2)))
  (ok (equal (mapcar (gettext-plural-form "xx") '(0 1 2)) '(1 0 1)) "unknown: n != 1")
  (let ((c (make-memory-catalog :messages '(("a" #("x" "y" "z")))
                                :plural-form (lambda (n) (if (< n 10) 0 2)))))
    (ok (equal (catalog-message c "a" :count 3) "x"))
    (ok (equal (catalog-message c "a" :count 30) "z")))
  (let ((c (make-memory-catalog :messages '(("a" #("x" "y")))
                                :plural-form (constantly 7))))
    (ok (equal (catalog-message c "a" :count 3) "y") "an index past the forms: the last")))

(deftest missing-message-restart
  (let ((c (de-catalog)))
    (ok (signals (translate "Bye" nil :catalog c) 'i18n-missing-message))
    (ok (signals (translate "Bye" nil :catalog c) 'i18n-catalog-error))
    (let ((seen nil))
      (ok (equal (handler-bind ((i18n-missing-message
                                  (lambda (e)
                                    (setf seen (list (i18n-missing-message-key e)
                                                     (i18n-missing-message-context e)))
                                    (use-value "Tschüss" e))))
                   (translate "Bye" nil :catalog c :context "greeting"))
                 "Tschüss"))
      (ok (equal seen '("Bye" "greeting"))))))

(deftest memory-catalog-add
  (let ((c (make-memory-catalog :locale "de")))
    (ok (null (catalog-message c "Hi")))
    (setf (catalog-message c "Hi") "Moin")
    (setf (catalog-message c "Hi" :context "formal") "Guten Tag")
    (ok (equal (catalog-message c "Hi") "Moin"))
    (ok (equal (catalog-message c "Hi" :context "formal") "Guten Tag"))))

(deftest load-memory-catalog
  (let ((c (load-catalog '(("Hello" "Bonjour")) :locale "fr"
                                                :backend (make-instance 'memory-i18n-backend))))
    (ok (typep c 'memory-catalog))
    (ok (equal (catalog-locale c) "fr"))
    (ok (equal (catalog-message c "Hello") "Bonjour"))
    (ok (equal (catalog-locales c) '("fr")))))
