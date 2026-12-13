#!/bin/bash
# Exercise status with actual script processes and isolated GitHub fixtures.
# shellcheck source=tests/delivery-fixture.sh
source "$(dirname "$0")/delivery-fixture.sh"
record="$XDG_CACHE_HOME/gh-review-notify/last-poll.txt"

run logged-out
check test "$result" = 1
run seed --status
check grep -q 'last completed poll: not recorded yet' "$work/output"
run seed
check test "$result" = 0
check grep -qx '2025-10-29 12:00:00 (complete)' "$record"

export NOW=1761739260
run logged-out
check test "$result" = 1
run seed --status
check grep -q 'last completed poll: 2025-10-29 12:00:00 (complete)' "$work/output"

# PR 7 has a failed reviewer lookup, but valid notifications are delivered.
run next
check test "$result" = 0
check test -s "$NOTIFICATIONS"
run next --status
check grep -q 'last completed poll: 2025-10-29 12:01:00 (partial)' "$work/output"

# A later successful lookup restores a complete result.
cp -R "$tests/fixtures/next" "$work/recovered"
rm "$work/recovered/repos_acme_web_pulls_7.json.fail"
printf '%s\n' '{"requested_reviewers":[]}' > "$work/recovered/repos_acme_web_pulls_7.json"
export NOW=1761739320
FIXTURES="$work/recovered" bash "$work/notify" > "$work/output" 2>&1
run next --status
check grep -q 'last completed poll: 2025-10-29 12:02:00 (complete)' "$work/output"

# With a fresh cache and a failing helper, both outcomes remain visible.
rm -rf "$XDG_CACHE_HOME"
run seed
export NOTIFIER_MODE=fail
run next
check test "$result" = 1
run next --status
check grep -q '(partial; delivery pending)' "$work/output"
# A failed launchctl query is not evidence that the agent is unloaded.
cat > "$STUBS/launchctl" << 'STUB'
#!/bin/bash
case "$AGENT_MODE" in
  absent) exit 0 ;;
  waiting) printf '%s\n' '- 0 io.github.gh-review-notify' ;;
  running) printf '%s\n' '123 0 io.github.gh-review-notify' ;;
  failed) exit 1 ;;
  partial)
    printf '%s\n' '123 0 io.github.gh-review-notify'
    exit 1
    ;;
esac
STUB
for mode in absent waiting running failed partial; do
  export AGENT_MODE="$mode"
  run next --status
  check test "$result" = 0
  case "$mode" in
    absent) expected='not loaded, run install.sh' ;;
    waiting) expected='loaded, waiting for the next run, last exit code 0' ;;
    running) expected='running now, last exit code 0' ;;
    *) expected='status unavailable (launchctl query failed)' ;;
  esac
  check grep -qxF "agent:    $expected" "$work/output"
  check grep -q 'last completed poll: .*partial; delivery pending' "$work/output"
done
# A missing cache file has zero events; an invalid path has an unknown count.
rm -rf "$XDG_CACHE_HOME"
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
echo 'Pass: completed, failed, partial, recovered and delivery-pending poll status'
