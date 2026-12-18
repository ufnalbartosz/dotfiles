#!/bin/sh
# Tests for bin/e: argument parsing and routing, in dry-run mode with stub
# emacsclient and cmux.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/stub" "$tmp/x y"
touch "$tmp/a.py" "$tmp/x y/a.py" "$tmp/doc.pdf"
tmp=$(cd "$tmp" && pwd -P)

# Stub emacsclient: `-e t` succeeds only when STUB_ALIVE=1; the getenv query names Emacs's terminal.
cat >"$tmp/stub/emacsclient" <<'EOF'
#!/bin/sh
[ -n "${STUB_ENV_LOG:-}" ] && echo "emacsclient LOGNAME=$LOGNAME USER=$USER" >>"$STUB_ENV_LOG"
case "$*" in
    *"-e t"*) [ "${STUB_ALIVE:-0}" = 1 ] ;;
    *getenv*) echo '"term_emacs"' ;;
esac
EOF
# Stub cmux: identify answers only when STUB_WS is set.
cat >"$tmp/stub/cmux" <<'EOF'
#!/bin/sh
[ "$1 $2 $3 $4" = "--json workspace focused show" ] && [ -n "${STUB_FOCUSED:-}" ] &&
    printf '{"extra":{"kind":"home"},"focused":true,"id":"%s","index":0}\n' "$STUB_FOCUSED" && exit 0
[ "$1 $2 $3 $4" = "--json terminal term_emacs show" ] &&
    printf '{"value":{"tab_id":"tab_emacs","terminal_id":"term_emacs"}}\n' && exit 0
[ "$1 $2" = "--json identify" ] && [ -n "${STUB_WS:-}" ] &&
    printf '{"caller":{"agent_session":null,"pane":"pane_1","terminal_id":"term_1","workspace":"%s"},"app":"cmux-next"}\n' "$STUB_WS" && exit 0
exit 1
EOF
chmod +x "$tmp/stub/emacsclient" "$tmp/stub/cmux"

# e_run <args...>: run bin/e in dry-run mode from $tmp; print its plan.
e_run() {
    (cd "$tmp" && env -u CMUX_WORKSPACE_ID -u CMUX_BUNDLED_CLI_PATH E_DRY_RUN=1 \
        EMACSCLIENT="$tmp/stub/emacsclient" CMUX_TUI_CLI="$tmp/stub/cmux" \
        sh "$REPO/bin/e" "$@" </dev/null)
}

export STUB_WS=ws_test STUB_ALIVE=1
assert_eq "$tmp/stub/emacsclient -s cmux-ws_test -n +10:3 $tmp/a.py" "$(e_run a.py:10:3)" "path:line:col opens in the workspace Emacs"
assert_eq "$tmp/stub/emacsclient -s cmux-ws_test -n +7:1 $tmp/a.py" "$(e_run +7 a.py)" "+LINE path"
assert_eq "$tmp/stub/emacsclient -s cmux-ws_test -n +12:1 $tmp/a.py" "$(e_run a.py:12)" "path:line"
assert_eq "$tmp/stub/emacsclient -s cmux-ws_test -n +1:1 $tmp/a.py" "$(e_run a.py)" "bare path"
assert_eq "$tmp/stub/emacsclient -s cmux-ws_test -n +1:1 $tmp/x y/a.py" "$(e_run "file://$tmp/x%20y/a.py")" "file:// URL with %20"
assert_eq "$tmp/stub/emacsclient -s cmux-ws_test -n +5:1 $tmp/a.py" "$(e_run "file://$tmp/a.py#L5")" "file:// URL with #Lline"
assert_contains "$(e_run doc.pdf)" "open $tmp/doc.pdf" "PDF goes to the system opener"
assert_eq 0 "$(e_run doc.pdf | grep -c emacsclient)" "PDF does not go to Emacs"

out=$(e_run a.py:10:3)
assert_eq 0 "$(printf '%s\n' "$out" | grep -c focus)" "no focus change when not run from a terminal"
out=$(E_FOCUS=1 e_run a.py:10:3)
assert_contains "$out" "$tmp/stub/cmux tab tab_emacs focus" "E_FOCUS=1 focuses the tab that holds Emacs (cmux tab takes tab ids)"

STUB_ALIVE=0
assert_eq "$tmp/stub/cmux pane current split --right -- emacs -nw +10:3 $tmp/a.py" "$(e_run a.py:10:3)" "no Emacs yet: open one in a split"

# E_WORKSPACE=focused (the Emacsmux app, a GUI caller): the focused workspace and pane.
out=$(STUB_FOCUSED=ws_focus E_WORKSPACE=focused e_run a.py:4)
assert_eq "$tmp/stub/cmux pane focused split --right -- emacs -nw +4:1 $tmp/a.py" "$out" "focused: no Emacs yet, split the focused pane"
out=$(STUB_FOCUSED=ws_focus STUB_ALIVE=1 E_WORKSPACE=focused E_FOCUS=1 e_run a.py:4)
assert_contains "$out" "$tmp/stub/emacsclient -s cmux-ws_focus -n +4:1 $tmp/a.py" "focused: uses the focused workspace's Emacs"
assert_contains "$out" "$tmp/stub/cmux tab tab_emacs focus" "focused: E_FOCUS=1 focuses Emacs"
out=$(STUB_FOCUSED=ws_focus E_WORKSPACE=focused E_FOCUS=1 e_run a.py:4)
assert_eq "$tmp/stub/cmux pane focused split --right --focus -- emacs -nw +4:1 $tmp/a.py" "$out" "focused + E_FOCUS: the new split takes focus"
assert_eq 1 "$(cd "$tmp" && E_WORKSPACE=focused STUB_WS="" CMUX_TUI_CLI="$tmp/stub/cmux" sh "$REPO/bin/e" a.py </dev/null 2>/dev/null; echo $?)" \
    "focused: no focused workspace is an error, not a terminal Emacs"

# An agent session runs with another TMPDIR than the Emacs it targets: e finds
# the socket in the per-user temp dir and passes its path.
if command -v python3 >/dev/null 2>&1; then
    sockdir="$tmp/xdg/emacs"
    mkdir -p "$sockdir"
    python3 -c 'import socket, sys; socket.socket(socket.AF_UNIX).bind(sys.argv[1])' "$sockdir/cmux-ws_test"
    out=$(XDG_RUNTIME_DIR="$tmp/xdg" TMPDIR="$tmp/elsewhere" STUB_ALIVE=1 e_run a.py:2)
    assert_eq "$tmp/stub/emacsclient -s $sockdir/cmux-ws_test -n +2:1 $tmp/a.py" "$out" "finds the server socket outside its own TMPDIR"
fi

STUB_WS=""
out=$(cd "$tmp" && env CMUX_WORKSPACE_ID=UUID-1 E_DRY_RUN=1 STUB_ALIVE=1 EMACSCLIENT="$tmp/stub/emacsclient" \
    CMUX_TUI_CLI="$tmp/stub/cmux" sh "$REPO/bin/e" a.py </dev/null)
assert_eq "$tmp/stub/emacsclient -s cmux-UUID-1 -n +1:1 $tmp/a.py" "$out" "falls back to CMUX_WORKSPACE_ID"
assert_eq "$tmp/stub/emacsclient -t -a  +10:3 $tmp/a.py" "$(e_run a.py:10:3)" "outside cmux: terminal emacsclient"

# Started from a session with LOGNAME=root (some agent sessions), Emacs would load
# ~root/.emacs: e hands Emacs the real user, whichever route starts it.
real=$(id -un)
log="$tmp/env.log"
(cd "$tmp" && env -u CMUX_WORKSPACE_ID LOGNAME=root USER=root STUB_ENV_LOG="$log" \
    EMACSCLIENT="$tmp/stub/emacsclient" CMUX_TUI_CLI="$tmp/stub/cmux" sh "$REPO/bin/e" a.py </dev/null)
assert_eq "emacsclient LOGNAME=$real USER=$real" "$(tail -1 "$log")" "outside cmux: Emacs starts as the real user, not LOGNAME=root"
cat >"$tmp/stub/cmux-env" <<'EOF'
#!/bin/sh
[ "$1 $2" = "--json identify" ] && echo '{"caller":{"pane":"pane_1","workspace":"ws_test"}}' && exit 0
echo "cmux LOGNAME=$LOGNAME USER=$USER" >>"$STUB_ENV_LOG"
EOF
chmod +x "$tmp/stub/cmux-env"
(cd "$tmp" && env -u CMUX_WORKSPACE_ID LOGNAME=root USER=root STUB_ALIVE=0 STUB_ENV_LOG="$log" \
    EMACSCLIENT="$tmp/stub/emacsclient" CMUX_TUI_CLI="$tmp/stub/cmux-env" sh "$REPO/bin/e" a.py </dev/null)
assert_eq "cmux LOGNAME=$real USER=$real" "$(tail -1 "$log")" "in cmux: the split Emacs starts as the real user"

out=$(e_run 2>&1)
assert_eq 2 "$(cd "$tmp" && sh "$REPO/bin/e" >/dev/null 2>&1; echo $?)" "no argument: usage error"

# No server yet: the split's own output (cmux prints the new pane's ids) stays hidden.
cat >"$tmp/stub/cmux-noisy" <<'EOS'
#!/bin/sh
[ "$1 $2" = "--json identify" ] &&
    printf '{"caller":{"pane":"pane_1","terminal_id":"term_1","workspace":"ws_test"}}\n' && exit 0
echo "generation 1"; echo "value.pane_id pane_2"; exit 0
EOS
chmod +x "$tmp/stub/cmux-noisy"
out=$(cd "$tmp" && env -u CMUX_WORKSPACE_ID STUB_ALIVE=0 EMACSCLIENT="$tmp/stub/emacsclient" \
    CMUX_TUI_CLI="$tmp/stub/cmux-noisy" sh "$REPO/bin/e" a.py </dev/null 2>&1)
assert_eq "" "$out" "split output is not printed"

done_testing
