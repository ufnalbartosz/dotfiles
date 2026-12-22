#!/bin/sh
# Tests for mac/cmux/cmux-login-heal: which cmux servers count as left in an older login,
# and how each is stopped. Stub ps, launchctl, cmux and kill; never touches real servers.
# shellcheck disable=SC2016  # the stubs expand their own variables
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

if [ ! -x /usr/bin/python3 ]; then
    pass "skipped: needs /usr/bin/python3"
    done_testing
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
bin="$tmp/cmux.app/Contents/Resources/bin"
chief="$tmp/chief"
mkdir -p "$bin" "$chief/acpmux" "$tmp/stub" "$tmp/home"
export STUB_LOG="$tmp/calls" STUB_PS="$tmp/ps"

# launchctl: the login at the screen is $STUB_LOGIN; "" acts like a failing launchctl.
cat >"$tmp/stub/launchctl" <<'EOS'
#!/bin/sh
[ -n "$STUB_LOGIN" ] || exit 1
printf 'gui/501 = {\n\tsecurity context = {\n\t\tuid = 501\n\t\tasid = %s\n\t}\n}\n' "$STUB_LOGIN"
EOS
printf '#!/bin/sh\ncat "$STUB_PS"\n' >"$tmp/stub/ps"
# kill and cmux log the call and end what the real ones end: a stopped Chief host (20)
# takes its acpmux (22) with it. STUB_STUCK=1: cmux answers, but the server stays.
cat >"$tmp/stub/kill" <<'EOS'
#!/bin/sh
echo "kill $*" >>"$STUB_LOG"
grep -v -e "^$2 " -e '^22 ' "$STUB_PS" >"$STUB_PS.new"
mv "$STUB_PS.new" "$STUB_PS"
EOS
cat >"$bin/cmux" <<'EOS'
#!/bin/sh
echo "cmux $* [${CMUX_SESSION:-}]" >>"$STUB_LOG"
[ -n "${STUB_STUCK:-}" ] && exit 0
grep -v -- "--session $4 " "$STUB_PS" >"$STUB_PS.new"
mv "$STUB_PS.new" "$STUB_PS"
EOS
printf '#!/bin/sh\necho "notify $3" >>"$STUB_LOG"\n' >"$tmp/stub/notify"
chmod +x "$tmp/stub/"* "$bin/cmux"

# reset: the servers of a running cmux, one of another app and one of another Chief.
reset() {
    : >"$STUB_LOG"
    uid=$(id -u)
    cat >"$STUB_PS" <<EOS
10 $uid $bin/cmux-tui --headless --session cmux-app --socket /run/app.sock
20 $uid $bin/optchat-chief host --daemon-socket /run/chief.sock --mux-home $chief
21 $uid $bin/cmux-tui --headless --session cmux-chief-1 --socket /run/chief.sock
22 $uid $bin/acpmux daemon run --ready-fd 12
30 $uid $bin/acpmux daemon run --ready-fd 12
31 $uid $bin/optchat-chief host --daemon-socket /run/other.sock --mux-home $tmp/other-chief
32 $uid $bin/cmux-tui --headless --session cmux-chief-2 --socket /run/other.sock
40 $uid /Applications/other.app/bin/cmux-tui --headless --session cmux-app --socket /run/x.sock
EOS
    echo 22 >"$chief/acpmux/daemon.pid"
}

# heal <asids-json> [args]: run the script for login 200.
heal() {
    asids=$1
    shift
    STUB_LOGIN=${login-200} HOME="$tmp/home" CMUX_SESSION=leaked CMUX_LOGIN_HEAL_ASIDS=$asids \
        CMUX_LOGIN_HEAL_APP="$tmp/cmux.app" CMUX_LOGIN_HEAL_CHIEF_HOME="$chief" \
        CMUX_LOGIN_HEAL_PS="$tmp/stub/ps" CMUX_LOGIN_HEAL_LAUNCHCTL="$tmp/stub/launchctl" \
        CMUX_LOGIN_HEAL_KILL="$tmp/stub/kill" CMUX_LOGIN_HEAL_NOTIFY="$tmp/stub/notify" \
        CMUX_LOGIN_HEAL_WAIT=0 "$REPO/mac/cmux/cmux-login-heal" "$@"
}
calls() { grep -v '^notify' "$STUB_LOG"; }

current='{"10":200,"20":200,"21":200,"22":200,"30":100,"31":100,"32":100,"40":100}'
all_old='{"10":100,"20":100,"21":100,"22":100,"30":100,"31":100,"32":100,"40":100}'

reset
out=$(heal "$current")
assert_eq 0 $? "servers of this login: exit 0"
assert_contains "$out" "no cmux server from an older login" "servers of this login: says so"
assert_eq "" "$(cat "$STUB_LOG")" "servers of this login: nothing stopped, no notification"

reset
out=$(heal "$all_old" --dry-run)
assert_contains "$out" "would run: kill -TERM 20" "--dry-run names the commands"
assert_eq "" "$(cat "$STUB_LOG")" "--dry-run runs none"

reset
out=$(heal "$all_old")
assert_eq 0 $? "old servers: exit 0 once they are gone"
assert_eq "cmux daemon stop --session cmux-app --socket /run/app.sock []
kill -TERM 20
cmux daemon stop --session cmux-chief-1 --socket /run/chief.sock []" "$(calls)" \
    "old servers: terminals, Chief's host, its session server; other apps and Chiefs stay"
assert_contains "$(cat "$tmp/home/Library/Logs/cmux-login-heal.log")" "Chief's acpmux (pid 22) is from login 100" "the log names each old server"

reset
out=$(heal '{"10":200,"20":100,"21":100,"22":200}')
assert_eq 0 "$(calls | grep -c cmux-app)" "terminals of this login stay when only Chief is old"
assert_contains "$(calls)" "kill -TERM 20" "an old Chief is stopped"

reset
out=$(heal '{"10":100,"20":200,"21":200,"22":200}')
assert_eq "cmux daemon stop --session cmux-app --socket /run/app.sock []" "$(calls)" "Chief stays when only the terminals are old"

reset
out=$(STUB_STUCK=1 heal '{"10":100}')
assert_eq 1 $? "a server that does not stop: exit 1"
assert_contains "$(cat "$STUB_LOG")" "Restart the Mac" "a server that does not stop: the notification says what to do"

reset
out=$(login='' heal "$all_old")
assert_contains "$out" "cannot read the current login" "no login id: says so"
assert_eq "" "$(cat "$STUB_LOG")" "no login id: nothing stopped"

reset
out=$(heal '{}')
assert_eq "" "$(cat "$STUB_LOG")" "a server whose login does not read is left alone"

done_testing
