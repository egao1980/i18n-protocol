# i18n-protocol

Lispy **CLOS** internationalization for [cl-stack](https://github.com/egao1980/cl-stack) — locales, **MessageFormat 2** templating, plural/select, catalogs.

| System | Nick | Role |
|--------|------|------|
| `i18n-protocol` | `stack-i18n` | Locale identity, MF2, plural rules, message catalogs |

**Not here:** Unicode properties / normalize / IDNA → [`unicode-protocol`](https://github.com/egao1980/unicode-protocol). Collation / number·date·currency format → [`l10n-protocol`](https://github.com/egao1980/l10n-protocol).

## Shape

| ICU / Unicode | This protocol |
|---------------|----------------|
| `Locale` / BCP 47 | `make-locale` / `parse-locale` / `*locale*` |
| `MessageFormatter` (MF2) | `make-message-formatter` / `format-message` |
| CLDR PluralRules | `plural-category` / `make-plural-rules` |
| ResourceBundle / catalogs | `load-catalog` / `translate` / `ntranslate` |

```lisp
(asdf:load-system "i18n-backend-icu")  ; forthcoming

(stack-i18n:format-message
  "Hello {$name}!"
  '(("name" . "Ada"))
  :locale "en")

(stack-i18n:format-message
  ".match {$n :plural} when 1 {one} when * {{$n} items}"
  '(("n" . 3))
  :locale "en")
```

## In-memory catalogs and gettext lookups (0.2.0)

`make-memory-catalog` holds gettext-style messages in memory (tests, demos, small programs). The catalog knows its backend, so no `*i18n-backend*` is needed.

```lisp
(let ((de (stack-i18n:make-memory-catalog
           :locale "de"
           :messages '(("Hello" "Hallo")
                       ("Open" "Öffnen" :context "verb")
                       ("%(num)d apple" #("%(num)d Apfel" "%(num)d Äpfel"))))))
  (list (stack-i18n:catalog-message de "Open" :context "verb")     ; "Öffnen"
        (stack-i18n:catalog-message de "%(num)d apple" :count 3)   ; "%(num)d Äpfel"
        (stack-i18n:catalog-message de "Bye")))                     ; NIL
```

- `catalog-message catalog key &key context count` → the pattern or NIL. `context` is gettext's msgctxt (`message-context-key`: context, EOT, key). `count` picks the plural form.
- Plural forms: a vector of msgstr forms; the index comes from `:plural-form` (a function, or a language tag for `gettext-plural-form`), default the catalog locale's rule (en/de n != 1, fr n > 1, ru/uk/pl/cs three forms, ja/zh one form).
- `(setf catalog-message)` adds an entry. `load-catalog` with a `memory-i18n-backend` takes the message list.
- `translate` / `ntranslate` take `:context`. A missing key signals `i18n-missing-message` (an `i18n-catalog-error`; readers `-key`, `-context`, `-catalog`) with `use-value`.
- Backends get `backend-catalog-message` (default: `backend-catalog-get` of the context key) and `(setf backend-catalog-message)`.

Tracks [cl-stack#151](https://github.com/egao1980/cl-stack/issues/151).

## License

MIT
