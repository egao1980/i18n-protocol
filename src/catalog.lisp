(in-package #:i18n-protocol)

;;; Message catalogs / resource bundles — gettext-like DX over backend storage.
;;; Not tied to .po; backends may use ICU ResourceBundle, gettext, or JSON catalogs.

(defclass message-catalog ()
  ((locale :initarg :locale :reader catalog-locale :initform nil)
   (raw :initarg :raw :accessor catalog-raw :initform nil)
   (backend :initarg :backend :reader catalog-backend :initform nil
            :documentation "0.2.0: the backend that owns this catalog, or NIL
(then *I18N-BACKEND* serves it)."))
  (:documentation "Locale message catalog / resource bundle."))

(defun %catalog-backend (catalog backend)
  "BACKEND, else CATALOG's own backend, else *I18N-BACKEND*."
  (ensure-i18n-backend
   (or backend
       (and (typep catalog 'message-catalog) (catalog-backend catalog))
       *i18n-backend*)))

(defun message-context-key (context key)
  "0.2.0: gettext's catalog key for KEY in message CONTEXT: CONTEXT, EOT
(code 4), KEY. KEY itself when CONTEXT is NIL."
  (if context
      (concatenate 'string (string context) (string (code-char 4)) (string key))
      (string key)))

(defvar *message-catalog* nil
  "Dynamically bound default catalog for TRANSLATE.")

(defgeneric backend-load-catalog (backend source &key locale)
  (:documentation "Load catalog from SOURCE (pathname, string id, or opaque)."))

(defgeneric backend-make-message-catalog (backend &key locale)
  (:documentation "Empty or locale-default catalog."))

(defgeneric backend-catalog-get (backend catalog key &key default)
  (:documentation "Lookup KEY → pattern string or NIL."))

(defgeneric backend-catalog-has-p (backend catalog key))

(defgeneric backend-catalog-locales (backend catalog)
  (:documentation "Locales covered by this catalog family."))

(defgeneric backend-catalog-message (backend catalog key &key context count)
  (:documentation "0.2.0: the pattern of KEY in CATALOG, or NIL. CONTEXT: the
message context (gettext msgctxt). COUNT: pick the plural form for COUNT
(gettext ngettext); a backend without plural forms ignores it. Default
method: BACKEND-CATALOG-GET of (MESSAGE-CONTEXT-KEY CONTEXT KEY).")
  (:method (backend catalog key &key context count)
    (declare (ignore count))
    (backend-catalog-get backend catalog (message-context-key context key)
                         :default nil)))

(defgeneric (setf backend-catalog-message) (pattern backend catalog key &key context)
  (:documentation "0.2.0: store PATTERN (a string, or a vector of plural forms)
as KEY in CATALOG. Backends with read-only catalogs need no method."))

(defun load-catalog (source &key locale (backend *i18n-backend*))
  (backend-load-catalog
   (require-capability :catalog (ensure-i18n-backend backend))
   source :locale (or locale *locale*)))

(defun make-message-catalog (&key locale (backend *i18n-backend*))
  (backend-make-message-catalog
   (require-capability :catalog (ensure-i18n-backend backend))
   :locale (or locale *locale*)))

(defun catalog-get (catalog key &key default backend)
  (backend-catalog-get (%catalog-backend catalog backend) catalog key :default default))

(defun catalog-has-p (catalog key &key context backend)
  "Does CATALOG hold KEY (in CONTEXT, 0.2.0)?"
  (let ((b (%catalog-backend catalog backend)))
    (if context
        (and (backend-catalog-message b catalog key :context context) t)
        (backend-catalog-has-p b catalog key))))

(defun catalog-message (catalog key &key context count backend)
  "0.2.0: the pattern of KEY in CATALOG (in CONTEXT; the plural form for COUNT),
or NIL."
  (backend-catalog-message (%catalog-backend catalog backend) catalog key
                           :context context :count count))

(defun (setf catalog-message) (pattern catalog key &key context backend)
  "0.2.0: store PATTERN as KEY (in CONTEXT) in CATALOG."
  (setf (backend-catalog-message (%catalog-backend catalog backend) catalog key
                                 :context context)
        pattern))

(defun catalog-locales (catalog &key backend)
  (backend-catalog-locales (%catalog-backend catalog backend) catalog))

(defmacro with-catalog (catalog &body body)
  `(let ((*message-catalog* ,catalog))
     ,@body))

(defun translate (key &optional arguments &key catalog locale context count backend)
  "Lookup KEY in CATALOG (or *MESSAGE-CATALOG*), then MF2-format with ARGUMENTS.
Without ARGUMENTS, returns the raw pattern string. 0.2.0: CONTEXT (message
context) and COUNT (plural form) as CATALOG-MESSAGE. A missing KEY signals
I18N-MISSING-MESSAGE with USE-VALUE (a pattern to use instead)."
  (let ((cat (or catalog *message-catalog*)))
    (unless cat
      (error 'i18n-catalog-error :message "no message catalog bound"))
    (let* ((b (%catalog-backend cat backend))
           (pattern
             (or (catalog-message cat key :context context :count count :backend b)
                 (restart-case
                     (error 'i18n-missing-message
                            :key key :context context :catalog cat
                            :message (format nil "missing catalog key ~s~@[ in context ~s~]"
                                             key context))
                   (use-value (pattern)
                     :report "Use another pattern."
                     :interactive (lambda () (list (read-line)))
                     pattern)))))
      (if arguments
          (format-message pattern arguments :locale (or locale *locale*) :backend b)
          pattern))))

(defun ntranslate (key count &optional arguments &key catalog locale context backend)
  "Plural-aware translate: the plural form for COUNT, MF2-formatted with
:count merged into ARGUMENTS (for MF2 .match plural)."
  (let ((args (cond
                ((null arguments) (list (cons "count" count)))
                ((hash-table-p arguments)
                 (setf (gethash "count" arguments) count)
                 arguments)
                (t (acons "count" count (copy-list arguments))))))
    (translate key args :catalog catalog :locale locale :context context
                        :count count :backend backend)))
