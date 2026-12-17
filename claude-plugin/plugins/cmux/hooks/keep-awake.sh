#!/bin/sh
# Claude Code hook (prompt submitted, turn finished, session ended): keep the Mac
# awake while any cmux agent works by running cmux-sleep-sync, which
# `install.sh --mac` links into ~/.local/bin. Does nothing where it is missing.
cat >/dev/null
sync="$HOME/.local/bin/cmux-sleep-sync"
[ -x "$sync" ] || exit 0
"$sync" >/dev/null 2>&1
exit 0
