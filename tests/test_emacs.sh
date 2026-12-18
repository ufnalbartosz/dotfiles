#!/bin/sh
# Tests for the Emacs config: it loads, names its server after the cmux workspace,
# and eglot navigates Python across files. Skipped when Emacs is not installed.
# Reuses packages from ~/.emacs.d when present so it does not download them all.
# Every emacs and emacsclient call has a hard deadline (EMACS_TEST_DEADLINE seconds,
# default 120), and the test daemon is killed by its pid on exit, even when it hangs.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

if ! command -v emacs >/dev/null 2>&1; then
    pass "skipped: emacs not installed"
    done_testing
fi

deadline=${EMACS_TEST_DEADLINE:-120}
tmp=$(mktemp -d)
server="dotfiles-test-$$"
daemon_pid=""

# stop_daemon: ask the test daemon to exit; a daemon stuck in an eval cannot answer,
# so then stop it by its pid.
# shellcheck disable=SC2329 # called from the EXIT trap
stop_daemon() {
    [ -n "$daemon_pid" ] || return 0
    run_with_deadline 5 emacsclient -w 3 -s "$server" --eval "(kill-emacs)" >/dev/null 2>&1
    i=0
    while [ "$i" -lt 5 ] && kill -0 "$daemon_pid" 2>/dev/null; do
        sleep 1
        i=$((i + 1))
    done
    kill -TERM "$daemon_pid" 2>/dev/null && sleep 1
    kill -KILL "$daemon_pid" 2>/dev/null
    daemon_pid=""
}
trap 'stop_daemon; rm -rf "$tmp"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Emacs picks the init file by LOGNAME, not HOME: with LOGNAME=root (some agent
# sessions set it) a daemon loads ~root's init and none of this config. Pin it.
LOGNAME=$(id -un)
export LOGNAME

# em [VAR=value...] <command> <args>: run it through env with the deadline. (A VAR=value
# prefix on a shell function would outlive the call in POSIX sh; env keeps it local.)
em() { run_with_deadline "$deadline" env "$@"; }

# An init directory made of links to the tracked config, plus copies of installed packages.
init="$tmp/emacs.d"
mkdir -p "$init" "$tmp/home"
for item in init.el custom development functions modes; do
    ln -s "$REPO/emacs/$item" "$init/$item"
done
for cache in elpa tree-sitter; do
    [ -d "$HOME/.emacs.d/$cache" ] && cp -R "$HOME/.emacs.d/$cache" "$init/$cache"
done

# The real cmux environment would answer `identify`; tests choose what cmux says.
unset CMUX_TUI_CLI CMUX_TUI_TERMINAL_ID CMUX_BUNDLED_CLI_PATH
cat >"$tmp/cmux-stub" <<'EOF2'
#!/bin/sh
[ "$1 $2" = "--json identify" ] && echo '{"caller":{"pane":"pane_1","workspace":"ws_abc"}}'
EOF2
chmod +x "$tmp/cmux-stub"

# --- loads in batch, server named after the cmux workspace ---
out=$(em CMUX_WORKSPACE_ID=TESTWS HOME="$tmp/home" emacs --batch --init-directory="$init" -l "$init/init.el" \
    --eval '(princ (format "server=%s eglot=%s monet=%s" server-name (fboundp (quote eglot-ensure)) (fboundp (quote monet-mode))))' \
    2>"$tmp/batch.log" | tail -1)
assert_eq "server=cmux-TESTWS eglot=t monet=t" "$out" "config loads; server named after the workspace"
[ "$out" = "server=cmux-TESTWS eglot=t monet=t" ] || tail -20 "$tmp/batch.log"

out=$(em -u CMUX_WORKSPACE_ID HOME="$tmp/home" emacs --batch --init-directory="$init" -l "$init/init.el" \
    --eval '(princ server-name)' 2>/dev/null | tail -1)
assert_eq "server" "$out" "outside cmux the server keeps the default name"

out=$(em CMUX_TUI_CLI="$tmp/cmux-stub" CMUX_TUI_TERMINAL_ID=term_1 CMUX_WORKSPACE_ID=TESTWS HOME="$tmp/home" \
    emacs --batch --init-directory="$init" -l "$init/init.el" --eval '(princ server-name)' 2>/dev/null | tail -1)
assert_eq "cmux-ws_abc" "$out" "cmux 2: server named after the workspace from identify"

# --- Markdown and HTML: modes, and C-c v previews (bin/cmux-preview) ---
printf '# t\n' >"$tmp/note.md"
printf '# t\n' >"$tmp/README.md"
printf '<p>t</p>\n' >"$tmp/page.html"
out=$(em HOME="$tmp/home" emacs --batch --init-directory="$init" -l "$init/init.el" --eval "(princ (mapconcat
  (lambda (f) (with-current-buffer (find-file-noselect f) (format \"%s:%s\" major-mode (key-binding (kbd \"C-c v\")))))
  '(\"$tmp/note.md\" \"$tmp/README.md\" \"$tmp/page.html\") \" \"))" 2>/dev/null | tail -1)
# HTML is mhtml-mode, or html-ts-mode where its grammar is installed.
assert_eq "markdown-mode:my/preview gfm-mode:my/preview html:my/preview" \
    "$(printf '%s' "$out" | sed -E 's/(mhtml|html-ts)-mode:/html:/')" "Markdown and HTML buffers: their modes, C-c v previews"

# --- monet missing (offline first start, GitHub blocked): opening a project file still works ---
cp -R "$REPO/tests/fixtures/pyproj" "$tmp/nomonet"
git -C "$tmp/nomonet" init -q
out=$(em HOME="$tmp/home" emacs --batch --init-directory="$init" -l "$init/init.el" --eval "(progn
  (fmakunbound 'monet--get-session-context) (fmakunbound 'monet-start-server)
  (let ((noninteractive nil))
    (condition-case err (progn (find-file \"$tmp/nomonet/shop/models.py\") (princ \"opened\"))
      (error (princ (format \"error %S\" err))))))" 2>/dev/null | tail -1)
assert_eq "opened" "$out" "a project file opens when monet is not installed"

# --- eglot starts only where a language server is installed ---
mkdir -p "$tmp/gate"
printf '(message "hi")\n' >"$tmp/gate/x.el"
printf 'echo hi\n' >"$tmp/gate/x.sh"
out=$(em PATH=/usr/bin:/bin HOME="$tmp/home" "$(command -v emacs)" --batch --init-directory="$init" -l "$init/init.el" --eval "(princ (mapcar (lambda (f) (with-current-buffer (find-file-noselect f) (if (my/eglot-server-available-p) 'yes 'no)))
  '(\"$tmp/gate/x.el\" \"$tmp/gate/x.sh\" \"$tmp/nomonet/shop/models.py\")))" 2>/dev/null | tail -1)
assert_eq "(no no no)" "$out" "no server on PATH (or none for the mode): eglot is not started"

# --- Custom writes its variables outside the tracked init.el ---
out=$(em HOME="$tmp/home" emacs --batch --init-directory="$init" -l "$init/init.el" --eval '(princ (file-name-nondirectory (or custom-file "init.el")))' 2>/dev/null | tail -1)
assert_eq "emacs-custom.el" "$out" "custom-file is emacs-custom.el"
assert_eq 0 "$(grep -c custom-set-variables "$REPO/emacs/init.el")" "init.el holds no custom-set-variables"

# --- eglot: cross-file definition and hover, in a daemon like the real thing ---
if ! command -v basedpyright-langserver >/dev/null 2>&1 && ! command -v pyright-langserver >/dev/null 2>&1; then
    pass "skipped navigation: no Python language server"
    done_testing
fi
cp -R "$REPO/tests/fixtures/pyproj" "$tmp/proj"
git -C "$tmp/proj" init -q
# The daemon is a job of this shell (--fg-daemon), so its pid is known and
# stop_daemon can always kill it.
env -u CMUX_WORKSPACE_ID HOME="$tmp/home" emacs --fg-daemon="$server" --init-directory="$init" \
    >"$tmp/daemon.log" 2>&1 </dev/null &
daemon_pid=$!

# ec <elisp> [seconds]: evaluate in the test daemon within <seconds> (default 90) and
# print the result without quotes. emacsclient's own -w only bounds the wait for the
# server's first reply, not the eval. So inside Emacs, with-timeout ends a blocked
# eval (such as a prompt, which a daemon without a frame can never answer), and
# outside, run_with_deadline stops emacsclient.
ec() {
    ec_secs=${2:-90}
    run_with_deadline $((ec_secs + 15)) emacsclient -w 10 -s "$server" \
        --eval "(with-timeout ($ec_secs (error \"test eval timed out after $ec_secs s\")) $1)" |
        sed 's/^"//; s/"$//'
}

# skip_navigation <reason>: fail, show the daemon log, and stop here.
skip_navigation() {
    fail "$1; navigation checks not run"
    tail -20 "$tmp/daemon.log" | sed 's/^/  daemon: /'
    done_testing
}

# The daemon answers once it has loaded the config.
i=0
until [ "$(ec t 5 2>/dev/null)" = t ]; do
    kill -0 "$daemon_pid" 2>/dev/null || skip_navigation "the test Emacs daemon exited"
    [ "$i" -lt "$deadline" ] || skip_navigation "the test Emacs daemon did not answer within ${deadline}s"
    sleep 1
    i=$((i + 1))
done
out=$(ec '(if (featurep (quote eglot)) "loaded" (format "not loaded: init-file-user=%S user-init-file=%S" init-file-user user-init-file))')
assert_eq "loaded" "$out" "the daemon loads the config"
[ "$out" = loaded ] || skip_navigation "the daemon did not load the config"

# A prompt in the daemon (the old hang: xref fell back to etags and asked for a TAGS
# file) must fail within its deadline, and the daemon must keep answering.
t0=$(date +%s)
out=$(ec '(read-string "prompt: ")' 2 2>&1)
assert_contains "$out" "timed out after 2 s" "a prompt in the daemon fails within its deadline"
assert_eq 1 "$([ $(($(date +%s) - t0)) -lt 15 ] && echo 1 || echo 0)" "a prompt is stopped in under 15 s"
assert_eq t "$(ec t 5)" "the daemon answers after a stopped prompt"

# eglot-ensure connects after the next command; run-hooks stands in for a keypress.
out=$(ec "(progn (find-file \"$tmp/proj/shop/service.py\")
  (run-hooks 'post-command-hook)
  (let ((deadline (+ (float-time) 60)))
    (while (and (not (eglot-current-server)) (< (float-time) deadline))
      (accept-process-output nil 0.2)))
  (if (eglot-current-server) \"connected\" \"no server\"))")
assert_eq "connected" "$out" "eglot connects to a Python server"
[ "$out" = connected ] || skip_navigation "eglot did not connect"
if command -v basedpyright-langserver >/dev/null 2>&1; then
    assert_contains "$(ec '(with-current-buffer "service.py" (format "%s" (process-command (jsonrpc--process (eglot-current-server)))))')" \
        "basedpyright-langserver" "eglot prefers basedpyright when installed"
fi

def=$(ec "(with-current-buffer \"service.py\"
  (goto-char (point-min)) (search-forward \"import Item\") (backward-char 2)
  (let ((backend (xref-find-backend)))
    (unless (eq backend 'eglot) (error \"xref backend is %s, not eglot\" backend))
    (let ((loc (xref-item-location (car (xref-backend-definitions backend (xref-backend-identifier-at-point backend))))))
      (format \"%s:%d\" (file-name-nondirectory (xref-file-location-file loc)) (xref-location-line loc)))))")
assert_eq "models.py:8" "$def" "definition of Item is models.py:8"

hover=$(ec "(with-current-buffer \"service.py\"
  (goto-char (point-min)) (search-forward \"gross =\") (backward-char 4)
  (let ((r (jsonrpc-request (eglot-current-server) :textDocument/hover (eglot--TextDocumentPositionParams))))
    (format \"%s\" (plist-get (plist-get r :contents) :value))))")
assert_contains "$hover" "Decimal" "hover on gross shows Decimal"

# --- monet: opening a project file started an IDE server Claude's /ide can see ---
assert_contains "$(cat "$tmp/home/.claude/ide/"*.lock 2>/dev/null)" '"ideName":"Emacs (proj)"' "monet IDE server started for the project"

done_testing
