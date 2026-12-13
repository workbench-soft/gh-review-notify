#!/bin/bash
# Exercise status when cache data is missing, unreadable or damaged.
# shellcheck source=tests/delivery-fixture.sh
source "$(dirname "$0")/delivery-fixture.sh"
record="$XDG_CACHE_HOME/gh-review-notify/last-poll.txt"

# A missing cache file has zero events; an invalid path has an unknown count.
rm -rf "$XDG_CACHE_HOME"
check_invalid_arguments() {
  run seed "$@"
  check test "$result" = 2
  check grep -q '^Usage:' "$work/output"
  check test ! -s "$GH_CALLS"
  check test ! -s "$NOTIFICATIONS"
  check test ! -e "$XDG_CACHE_HOME"
}
check_invalid_arguments --status --test
check_invalid_arguments --test --status
check_invalid_arguments --help --test
check_invalid_arguments ""
check_invalid_arguments "" --test

run seed --status
check grep -qx 'seen:     0 events, looking 3 days back, bots=0' "$work/output"
check grep -qx 'pending:  0 events waiting for notification delivery' "$work/output"
mkdir -p "$seen" "$pending"
run seed --status
check grep -qx 'seen:     unavailable events, looking 3 days back, bots=0' "$work/output"
check grep -qx 'pending:  unavailable events waiting for notification delivery' "$work/output"
rmdir "$seen" "$pending"
# An existing but unusable poll record must not look like a first run.
mkdir "$record"
run seed --status
check grep -qxF 'last completed poll: unavailable (check poll status file)' "$work/output"
rmdir "$record"
: > "$record"
run seed --status
check grep -qxF 'last completed poll: unavailable (check poll status file)' "$work/output"
printf '2025-10-29 12:00:00 (complete)\n' > "$record"
cat > "$STUBS/cat" << 'STUB'
#!/bin/bash
printf 'partial output\n'
exit 1
STUB
chmod +x "$STUBS/cat"
run seed --status
check grep -qxF 'last completed poll: unavailable (check poll status file)' "$work/output"
check test "$result" = 0
rm "$STUBS/cat"
printf 'a\nb\n' > "$seen"
printf 'a\n' > "$pending"
run seed --status
check grep -qx 'seen:     2 events, looking 3 days back, bots=0' "$work/output"
check grep -qx 'pending:  1 events waiting for notification delivery' "$work/output"
cat > "$STUBS/wc" << 'STUB'
#!/bin/bash
printf '  7\n'
exit 1
STUB
chmod +x "$STUBS/wc"
run seed --status
check grep -qx 'seen:     unavailable events, looking 3 days back, bots=0' "$work/output"
check grep -qx 'pending:  unavailable events waiting for notification delivery' "$work/output"
check test "$result" = 0
# Failed GitHub output cannot be mistaken for the current account.
cat > "$STUBS/gh" << 'STUB'
#!/bin/bash
case "${ACCOUNT_MODE:-ok}" in
  partial) printf 'stale-login\n'; exit 1 ;;
  empty) exit 0 ;;
  *) printf 'actual-login\n' ;;
esac
STUB
chmod +x "$STUBS/gh"
ACCOUNT_MODE=partial run seed --status
check grep -qx 'account:  none, gh is offline or logged out' "$work/output"
check test "$(grep -c '^account:' "$work/output")" = 1
check test "$result" = 0
ACCOUNT_MODE=empty run seed --status
check grep -qx 'account:  none, gh is offline or logged out' "$work/output"
check test "$result" = 0
run seed --status
check grep -qx 'account:  actual-login' "$work/output"
check test "$result" = 0
cp "$BASE_STUBS/gh" "$STUBS/gh"

echo 'Pass: missing and unreadable poll status data'
