#!/bin/sh
# shellcheck disable=SC2016 # the stub is literal shell text
# Tests for bin/cmux-preview with a stub cmux that logs what it is asked to do.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

if ! command -v jq >/dev/null 2>&1; then
    pass "skipped: jq not installed"
    done_testing
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tmp=$(cd "$tmp" && pwd -P)
mkdir -p "$tmp/stub"
echo "# hi" >"$tmp/doc.md"

# Stub cmux: STUB_RIGHT names the pane to the right (none when empty); STUB_TABS is
# that pane's tab list. Every call that changes something is logged.
cat >"$tmp/stub/cmux" <<'EOF2'
#!/bin/sh
case "$*" in
    "--json pane current neighbor right")
        if [ -n "${STUB_RIGHT:-}" ]; then printf '{"pane":{"id":"%s"}}\n' "$STUB_RIGHT"; else echo '{"pane":null}'; fi ;;
    "--json tab list --pane "*) printf '%s\n' "${STUB_TABS:-[]}" ;;
    "--json browser list") printf '%s\n' "${STUB_BROWSERS:-[]}" ;;
    "--json pane current split --right")
        echo "$*" >>"$STUB_LOG"
        echo '{"value":{"pane_id":"pane_new","tab_id":"tab_split"}}' ;;
    "--json tab create terminal --pane "*)
        echo "$*" >>"$STUB_LOG"
        printf '{"value":{"pane_id":"%s","tab_id":"tab_scratch"}}\n' "$6" ;;
    *) echo "$*" >>"$STUB_LOG" ;;
esac
EOF2
chmod +x "$tmp/stub/cmux"

# preview <args...>: run cmux-preview from $tmp with the stub; print the stub's log.
preview() {
    STUB_LOG="$tmp/log.$$"
    : >"$STUB_LOG"
    (cd "$tmp" && STUB_LOG="$STUB_LOG" CMUX_TUI_CLI="$tmp/stub/cmux" sh "$REPO/bin/cmux-preview" "$@")
    status=$?
    cat "$STUB_LOG"
    return "$status"
}

# page <route>: a Markdown page tab showing <route>.
page() { printf '{"id":"tab_old","extra":{"conversation":{"page":"markdown","route":"%s"}}}' "$1"; }
other='{"id":"tab_other","extra":{"conversation":{"page":"markdown","route":"/elsewhere.md"}}}'

out=$(STUB_RIGHT="" preview doc.md)
assert_eq "--json pane current split --right
file open --path $tmp/doc.md --target pane_new --where tab
tab tab_split close" "$out" "no pane to the right: split one off, open the page, close the split's shell"

out=$(STUB_RIGHT=pane_r STUB_TABS="[$other]" preview doc.md)
assert_eq "--json tab create terminal --pane pane_r
file open --path $tmp/doc.md --target pane_r --where tab
tab tab_scratch close" "$out" "a pane to the right: the page opens there; other pages stay"

out=$(STUB_RIGHT=pane_r STUB_TABS="[$(page "$tmp/doc.md"),$other]" preview --refresh doc.md)
assert_eq "--json tab create terminal --pane pane_r
tab tab_old close
file open --path $tmp/doc.md --target pane_r --where tab
tab tab_scratch close" "$out" "refresh: the old page is replaced; a temporary tab keeps the pane open"

out=$(STUB_RIGHT=pane_r STUB_TABS="[$(page "file://$tmp/doc.md")]" preview --refresh doc.md)
assert_contains "$out" "tab tab_old close" "refresh: a page with a file:// route counts too"

out=$(STUB_RIGHT=pane_r STUB_TABS="[$other]" preview --refresh doc.md)
assert_eq 3 "$?" "refresh with no page showing the file: exit 3"
assert_eq "" "$out" "refresh with no page: nothing changes"

out=$(STUB_RIGHT="" preview --refresh doc.md)
assert_eq 3 "$?" "refresh with no pane to the right: exit 3"

# HTML shows in a browser tab, which reloads in place.
html_tab='{"id":"tab_web"}'
out=$(STUB_RIGHT=pane_r STUB_TABS="[$html_tab]" \
    STUB_BROWSERS="[{\"tab_id\":\"tab_web\",\"url\":\"file://$tmp/doc.md\"},{\"tab_id\":\"tab_far\",\"url\":\"file://$tmp/doc.md\"}]" \
    preview --refresh doc.md)
assert_eq "browser tab_web reload" "$out" "refresh: a browser tab showing the file in that pane reloads"

out=$(preview nope.md 2>&1)
assert_eq 2 "$?" "missing file: exit 2"
assert_contains "$out" "no such file" "missing file: says so"

done_testing
