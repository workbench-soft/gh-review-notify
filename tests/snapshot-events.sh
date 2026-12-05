# shellcheck shell=bash disable=SC2034,SC2154
echo "== first run, logged out"
run logged-out
echo "== first run, a search fails"
run search-fails
echo "== first run, a reviewer lookup fails"
run lookup-fails
echo "== first run, a review list fails"
run fetch-fails
echo "== first run"
run seed
echo "-- umask of the run: $(cat "$GH_CALLS.umask")"
cp -R "$XDG_CACHE_HOME" "$work/seeded-cache"
# Without seen.txt the run seeds again, and reads every PR despite pr-updated.tsv.
rm "$XDG_CACHE_HOME/gh-review-notify/seen.txt"
echo "== first run again, seen.txt deleted"
run seed
echo "== second run"
run next
echo "== third run, nothing new, a log past 1 MB"
mkdir -p "$test_home/Library/Logs"
for i in $(seq 1 15000); do echo "$i A GitHub call failed. The next run tries again. Some padding text."; done > "$test_home/Library/Logs/gh-review-notify.log"
run next
echo "-- log lines left: $(wc -l < "$test_home/Library/Logs/gh-review-notify.log" | tr -d ' '), last: $(tail -n 1 "$test_home/Library/Logs/gh-review-notify.log" | cut -d' ' -f1)"
echo "== --test"
run next --test
echo "== --help"
run next --help
echo "== unknown option"
run next --stauts
echo "== bad setting, GH_REVIEW_NOTIFY_DAYS=3d"
GH_REVIEW_NOTIFY_DAYS=3d run next
echo "== bad setting, GH_REVIEW_NOTIFY_BOTS=yes"
GH_REVIEW_NOTIFY_BOTS=yes run next

# Without terminal-notifier the script falls back to osascript.
mkdir "$work/osascript-stubs"
cp "$STUBS"/* "$work/osascript-stubs/"
rm "$work/osascript-stubs/terminal-notifier"
rm -rf "$XDG_CACHE_HOME"
cp -R "$work/seeded-cache" "$XDG_CACHE_HOME"
echo "== second run, osascript"
STUBS="$work/osascript-stubs" run next

# With GH_REVIEW_NOTIFY_BOTS=1 the review by coderabbit[bot] shows too.
rm -rf "$XDG_CACHE_HOME"
cp -R "$work/seeded-cache" "$XDG_CACHE_HOME"
echo "== second run, GH_REVIEW_NOTIFY_BOTS=1"
GH_REVIEW_NOTIFY_BOTS=1 STUBS="$work/osascript-stubs" run next
