# shellcheck shell=bash disable=SC2034,SC2154,SC2329
# Shows a macOS notification for each review and comment another person leaves
# on a pull request you opened, joined or were asked to review.
# macOS runs this with bash 3.2: no associative arrays, no mapfile.
set -uo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
export GH_PAGER=cat
# The cache lists the URLs of private PRs, and a Mac home folder is open to other accounts.
umask 077

lookback_days=${GH_REVIEW_NOTIFY_DAYS:-3}
show_bots=${GH_REVIEW_NOTIFY_BOTS:-0}
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/gh-review-notify"
seen_file="$cache_dir/seen.txt"
updated_cache="$cache_dir/pr-updated.tsv"
requests_cache="$cache_dir/review-requests.tsv"
pending_file="$cache_dir/pending.tsv"
lock_dir="$cache_dir/lock"
log_file="$HOME/Library/Logs/gh-review-notify.log"
