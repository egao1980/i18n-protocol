(in-package #:i18n-protocol)

;;; 0.2.0: an in-memory gettext-style catalog backend, for tests, demos and
;;; small programs. No files, no FFI.
;;;
;;; MAKE-MEMORY-CATALOG &key locale messages plural-form → MEMORY-CATALOG
;;;   MESSAGES: entries (MSGID MSGSTR &key context). MSGSTR is a string, or a
;;;   vector of plural forms (gettext msgstr[0..n]). PLURAL-FORM: a function
;;;   of a count to a form index, or a language tag for GETTEXT-PLURAL-FORM;
;;;   default: LOCALE's rule (n != 1 for an unknown one).
;;; A catalog knows its backend (CATALOG-BACKEND), so CATALOG-MESSAGE,
;;; TRANSLATE and the rest need no *I18N-BACKEND*.
;;; LOAD-CATALOG with a MEMORY-I18N-BACKEND takes the MESSAGES list as source.

(defclass memory-i18n-backend (i18n-backend) ()
  (:documentation "In-memory gettext-style catalogs (capability :catalog)."))

(defmethod backend-capabilities ((backend memory-i18n-backend))
  '(:catalog))

(defvar *memory-i18n-backend* (make-instance 'memory-i18n-backend))

(defclass memory-catalog (message-catalog)
  ((messages :initform (make-hash-table :test 'equal) :reader %memory-messages)
   (plural-form :initarg :plural-form :reader memory-catalog-plural-form))
  (:default-initargs :backend *memory-i18n-backend*)
  (:documentation "A message catalog held in a hash table (MAKE-MEMORY-CATALOG)."))

(defun %language (tag)
  (let* ((s (string-downcase (string tag)))
         (end (position-if (lambda (c) (member c '(#\- #\_))) s)))
    (subseq s 0 end)))

(defun gettext-plural-form (locale)
  "The gettext plural rule of LOCALE (a language tag): a function from a
non-negative integer count to a plural form index. Known languages follow
the GNU gettext manual's Plural-Forms; any other gets n != 1."
  (let ((lang (%language locale)))
    (cond
      ((member lang '("ja" "zh" "ko" "vi" "th" "id" "ms" "tr") :test #'string=)
       (constantly 0))
      ((member lang '("fr" "hy") :test #'string=)
       (lambda (n) (if (> n 1) 1 0)))
      ((member lang '("ru" "uk" "be" "sr" "hr" "bs") :test #'string=)
       (lambda (n)
         (cond ((and (= (mod n 10) 1) (/= (mod n 100) 11)) 0)
               ((and (<= 2 (mod n 10) 4) (not (<= 12 (mod n 100) 14))) 1)
               (t 2))))
      ((string= lang "pl")
       (lambda (n)
         (cond ((= n 1) 0)
               ((and (<= 2 (mod n 10) 4) (not (<= 12 (mod n 100) 14))) 1)
               (t 2))))
      ((member lang '("cs" "sk") :test #'string=)
       (lambda (n) (cond ((= n 1) 0) ((<= 2 n 4) 1) (t 2))))
      (t (lambda (n) (if (/= n 1) 1 0))))))

(defun %plural-function (plural-form locale)
  (cond ((functionp plural-form) plural-form)
        ((and plural-form (symbolp plural-form)) (fdefinition plural-form))
        (plural-form (gettext-plural-form plural-form))
        (locale (gettext-plural-form (if (typep locale 'locale)
                                         (or (locale-string locale)
                                             (locale-language locale)
                                             "")
                                         locale)))
        (t (gettext-plural-form ""))))

(defun %add-entries (catalog messages)
  (dolist (entry messages catalog)
    (destructuring-bind (msgid msgstr &key context) entry
      (setf (gethash (message-context-key context msgid) (%memory-messages catalog))
            msgstr))))

(defun make-memory-catalog (&key locale messages plural-form)
  "An in-memory catalog (file header)."
  (%add-entries (make-instance 'memory-catalog
                               :locale locale
                               :plural-form (%plural-function plural-form locale))
                messages))

(defmethod backend-load-catalog ((backend memory-i18n-backend) source &key locale)
  (let ((catalog (make-memory-catalog :locale locale :messages source)))
    (setf (slot-value catalog 'backend) backend)
    catalog))

(defmethod backend-make-message-catalog ((backend memory-i18n-backend) &key locale)
  (backend-load-catalog backend '() :locale locale))

(defun %form (msgstr count catalog)
  (if (stringp msgstr)
      msgstr
      (let ((n (length msgstr)))
        (when (plusp n)
          (aref msgstr (if count
                           (min (max 0 (funcall (memory-catalog-plural-form catalog)
                                                (abs (truncate count))))
                                (1- n))
                           0))))))

(defmethod backend-catalog-get ((backend memory-i18n-backend) catalog key &key default)
  (multiple-value-bind (msgstr found) (gethash (string key) (%memory-messages catalog))
    (if found (%form msgstr nil catalog) default)))

(defmethod backend-catalog-has-p ((backend memory-i18n-backend) catalog key)
  (nth-value 1 (gethash (string key) (%memory-messages catalog))))

(defmethod backend-catalog-locales ((backend memory-i18n-backend) catalog)
  (and (catalog-locale catalog) (list (catalog-locale catalog))))

(defmethod backend-catalog-message ((backend memory-i18n-backend) catalog key
                                    &key context count)
  (multiple-value-bind (msgstr found)
      (gethash (message-context-key context key) (%memory-messages catalog))
    (and found (%form msgstr count catalog))))

(defmethod (setf backend-catalog-message) (pattern (backend memory-i18n-backend) catalog key
                                           &key context)
  (setf (gethash (message-context-key context key) (%memory-messages catalog)) pattern))
