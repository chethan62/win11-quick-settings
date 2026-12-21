#!/bin/sh
set -e
cd "$(dirname "$0")/.."
mkdir -p po
xgettext --from-code=UTF-8 --language=C++ --keyword=i18n --keyword=i18np:1,2 \
  --add-comments -o po/template.pot contents/ui/*.qml contents/config/*.qml 2>/dev/null \
  || xgettext --from-code=UTF-8 --language=C++ --keyword=i18n --keyword=i18np:1,2 \
  --add-comments -o po/template.pot contents/ui/*.qml
echo "po/template.pot: $(grep -c '^msgid' po/template.pot) strings"
