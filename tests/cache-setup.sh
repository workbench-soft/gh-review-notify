#!/bin/bash
# Fail closed when the private cache cannot be created or protected.
set -euo pipefail
# shellcheck source=src/10-main.sh
source "$(dirname "$0")/../src/10-main.sh"
# shellcheck source=src/20-diagnostics.sh
source "$(dirname "$0")/../src/20-diagnostics.sh"
# shellcheck source=src/30-lifecycle.sh
source "$(dirname "$0")/../src/30-lifecycle.sh"
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
mkdir "$root/bin"
export api_called="$root/api-called"
cat > "$root/bin/gh" << 'STUB'
#!/bin/bash
touch "$api_called"
exit 1
STUB
cat > "$root/bin/chmod" << 'STUB'
#!/bin/bash
exit 1
STUB
chmod +x "$root/bin/gh" "$root/bin/chmod"
export PATH="$root/bin:$PATH"
log_file="$root/log"
lookback_days=3
show_bots=0

check_failure() {
  cache_dir=$1
  lock_dir="$cache_dir/lock"
  seen_file="$cache_dir/seen.txt"
  updated_cache="$cache_dir/pr-updated.tsv"
  requests_cache="$cache_dir/review-requests.tsv"
  pending_file="$cache_dir/pending.tsv"
  if (
    set --
    main "$@"
  ) > "$root/error" 2>&1; then
    echo 'Poll succeeded despite cache setup failure' >&2
    exit 1
  fi
  test ! -e "$api_called"
  test ! -e "$lock_dir"
  grep -q 'Could not prepare the private cache directory' "$root/error"
}

# A file in place of the directory must not look like a successful poll.
printf '%s\n' preserved > "$root/not-a-directory"
check_failure "$root/not-a-directory"
test "$(cat "$root/not-a-directory")" = preserved

# An older cache that cannot be protected must not receive new private data.
mkdir "$root/cache"
printf '%s\n' acknowledged > "$root/cache/seen.txt"
check_failure "$root/cache"
test "$(cat "$root/cache/seen.txt")" = acknowledged
test ! -e "$root/cache/pr-updated.tsv"
test ! -e "$root/cache/review-requests.tsv"
test ! -e "$root/cache/pending.tsv"
echo 'Pass: cache setup failure stops before GitHub and preserves data'
