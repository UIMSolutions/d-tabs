#!/usr/bin/env bash
# Starts server mode with an empty library and checks pages, languages, editing, files and access protection.
# Usage: tests/smoke.sh <binary> [port]
set -u
bin=$(realpath "${1:?binary missing}"); port=${2:-18766}; base=http://127.0.0.1:$port; fail=0
tmp=$(mktemp -d)
"$bin" --mode=server --port="$port" --data="$tmp/library" >"$tmp/log" 2>&1 & pid=$!
trap 'kill $pid 2>/dev/null; wait $pid 2>/dev/null; rm -rf "$tmp"' EXIT
for _ in $(seq 50); do curl -s -o /dev/null "$base/" && break; sleep 0.1; done

check() { # description, expected text, curl arguments...
    local name=$1 want=$2; shift 2
    if curl -s -m 5 -i "$@" | grep -aqF -- "$want"; then echo "ok   $name"; else echo "FAIL $name"; fail=1; fi
}
while read -r code help author; do
    check "help $code"  ">$help<"   "$base/help?lang=$code"
    check "about $code" ">$author<" "$base/about?lang=$code"
    check "start $code" "<html lang=\"$code\"" "$base/?lang=$code"
done <<'L'
de Hilfe Autor
en Help Author
ja ヘルプ 作者
fr Aide Auteur
es Ayuda Autor
tr Yardım Yazar
L
check "Accept-Language"  'lang="fr"' -H 'Accept-Language: it, fr;q=0.8' "$base/"
check "cookie"           'lang="tr"' -H 'Cookie: tabulator_lang=tr' -H 'Accept-Language: fr' "$base/"
check "unknown language" 'lang="en"' "$base/?lang=xx"
check "tabler.io local"  '200 OK'    "$base/assets/tabler.min.css"
check "htmx local"       '200 OK'    "$base/assets/htmx.min.js"

id=$(curl -s -o /dev/null -w '%{redirect_url}' --form-string 'title=<b>Riff</b>' --form-string tuning=Standard "$base/tabs" | sed 's|.*/||')
tab=$base/tabs/$id; hx=(-H 'HX-Request: true')
check "create"           '&lt;b&gt;Riff&lt;/b&gt;' "$base/"
check "chord"            'e|--0-|'   "${hx[@]}" -d 'chord=0 2 2 1 0 0' "$tab/chords"
check "note"             '--0--12-|' "${hx[@]}" -d 'string=5&fret=12&technique=none' "$tab/notes"
check "hammer-on"        '12h14-|'   "${hx[@]}" -d 'string=5&fret=14&technique=hammerOn' "$tab/notes"
check "rule violated"    '422'       "${hx[@]}" -d 'string=0&fret=3&technique=pullOff' "$tab/notes"
check "bad number"       '422'       "${hx[@]}" -d 'string=x&fret=3&technique=none' "$tab/notes"
check "translated error" 'Perde 0 ile 24' "${hx[@]}" -H 'Cookie: tabulator_lang=tr' -d 'string=0&fret=25&technique=none' "$tab/notes"
check "without htmx"     '303'       -d '' "$tab/rests"
check "bar"              '--|'       "${hx[@]}" -d '' "$tab/bars"
for f in json txt gp4; do
    curl -s -o "$tmp/copy.$f" "$tab/export/$f"
    check "import $f"    '303'       -F "file=@$tmp/copy.$f" "$base/import"
done
check "import damaged"   '422'       -F "file=@$tmp/copy.json;filename=x.gp4" "$base/import"
check "import nothing"   '422'       -F 'file=@/dev/null;filename=' "$base/import"
head -c 5000000 /dev/zero > "$tmp/big.txt"
if curl -s -m 10 -i -F "file=@$tmp/big.txt" "$base/import" | grep -aq '303'; then echo "FAIL too large"; fail=1; else echo "ok   too large"; fi
check "clear"            'e|-|'      "${hx[@]}" -d '' "$tab/clear"
check "delete"           '303'       -d '' "$tab/delete"
check "deleted"          '404'       "$tab"
check "path traversal"   '404'       --path-as-is "$base/tabs/..%2F..%2Fx"
check "unknown page"     '404'       "$base/nope"
check "foreign host"     '403'       -H 'Host: evil.example' "$base/"
check "foreign origin"   '403'       -H 'Origin: http://evil.example' -d 'title=x&tuning=Standard' "$base/tabs"
check "origin null"      '403'       -H 'Origin: null' -d 'title=x&tuning=Standard' "$base/tabs"
check "own origin"       '303'       -H "Origin: $base" -d 'title=x&tuning=Standard' "$base/tabs"
if curl -s "${hx[@]}" "$base/help" | grep -q '<html'; then echo "FAIL fragment"; fail=1; else echo "ok   fragment"; fi
exit $fail
