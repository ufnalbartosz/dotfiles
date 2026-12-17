#!/bin/sh
# Tests for the Emacs config: it loads, names its server after the cmux workspace,
# and eglot navigates Python across files. Skipped when Emacs is not installed.
# Reuses packages from ~/.emacs.d when present so it does not download them all.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

if ! command -v emacs >/dev/null 2>&1; then
    pass "skipped: emacs not installed"
    done_testing
fi

tmp=$(mktemp -d)
server="dotfiles-test-$$"
trap 'emacsclient -w 5 -s "$server" --eval "(kill-emacs)" >/dev/null 2>&1; rm -rf "$tmp"' EXIT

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
out=$(CMUX_WORKSPACE_ID=TESTWS HOME="$tmp/home" emacs --batch --init-directory="$init" -l "$init/init.el" \
    --eval '(princ (format "server=%s eglot=%s monet=%s" server-name (fboundp (quote eglot-ensure)) (fboundp (quote monet-mode))))' \
    2>"$tmp/batch.log" | tail -1)
assert_eq "server=cmux-TESTWS eglot=t monet=t" "$out" "config loads; server named after the workspace"
[ "$out" = "server=cmux-TESTWS eglot=t monet=t" ] || tail -20 "$tmp/batch.log"

out=$(env -u CMUX_WORKSPACE_ID HOME="$tmp/home" emacs --batch --init-directory="$init" -l "$init/init.el" \
    --eval '(princ server-name)' 2>/dev/null | tail -1)
assert_eq "server" "$out" "outside cmux the server keeps the default name"

out=$(CMUX_TUI_CLI="$tmp/cmux-stub" CMUX_TUI_TERMINAL_ID=term_1 CMUX_WORKSPACE_ID=TESTWS HOME="$tmp/home" \
    emacs --batch --init-directory="$init" -l "$init/init.el" --eval '(princ server-name)' 2>/dev/null | tail -1)
assert_eq "cmux-ws_abc" "$out" "cmux 2: server named after the workspace from identify"

# --- eglot: cross-file definition and hover, in a daemon like the real thing ---
if ! command -v basedpyright-langserver >/dev/null 2>&1 && ! command -v pyright-langserver >/dev/null 2>&1; then
    pass "skipped navigation: no Python language server"
    done_testing
fi
cp -R "$REPO/tests/fixtures/pyproj" "$tmp/proj"
git -C "$tmp/proj" init -q
env -u CMUX_WORKSPACE_ID HOME="$tmp/home" emacs --daemon="$server" --init-directory="$init" >"$tmp/daemon.log" 2>&1

# ec <elisp>: evaluate in the test daemon, print the result without quotes.
ec() { emacsclient -w 90 -s "$server" --eval "$1" | sed 's/^"//; s/"$//'; }

# eglot-ensure connects after the next command; run-hooks stands in for a keypress.
ec "(progn (find-file \"$tmp/proj/shop/service.py\")
  (run-hooks 'post-command-hook)
  (let ((deadline (+ (float-time) 60)))
    (while (and (not (eglot-current-server)) (< (float-time) deadline))
      (accept-process-output nil 0.2)))
  (if (eglot-current-server) \"connected\" \"no server\"))" >"$tmp/connect.out"
assert_eq "connected" "$(cat "$tmp/connect.out")" "eglot connects to a Python server"
if command -v basedpyright-langserver >/dev/null 2>&1; then
    assert_contains "$(ec '(with-current-buffer "service.py" (format "%s" (process-command (jsonrpc--process (eglot-current-server)))))')" \
        "basedpyright-langserver" "eglot prefers basedpyright when installed"
fi

def=$(ec "(with-current-buffer \"service.py\"
  (goto-char (point-min)) (search-forward \"import Item\") (backward-char 2)
  (let* ((backend (xref-find-backend))
         (loc (xref-item-location (car (xref-backend-definitions backend (xref-backend-identifier-at-point backend))))))
    (format \"%s:%d\" (file-name-nondirectory (xref-file-location-file loc)) (xref-location-line loc))))")
assert_eq "models.py:8" "$def" "definition of Item is models.py:8"

hover=$(ec "(with-current-buffer \"service.py\"
  (goto-char (point-min)) (search-forward \"gross =\") (backward-char 4)
  (let ((r (jsonrpc-request (eglot-current-server) :textDocument/hover (eglot--TextDocumentPositionParams))))
    (format \"%s\" (plist-get (plist-get r :contents) :value))))")
assert_contains "$hover" "Decimal" "hover on gross shows Decimal"

# --- monet: opening a project file started an IDE server Claude's /ide can see ---
assert_contains "$(cat "$tmp/home/.claude/ide/"*.lock 2>/dev/null)" '"ideName":"Emacs (proj)"' "monet IDE server started for the project"

done_testing
