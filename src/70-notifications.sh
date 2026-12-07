# shellcheck shell=bash disable=SC2034,SC2154,SC2329
deliver_notifications() {
  local count url rows last who failed=0
  # An approval or a change request stays separate from a batch of comments.
  awk -F'\t' '$2 != "comment"' "$work_dir/fresh.tsv" > "$work_dir/alone.tsv" || return 1
  awk -F'\t' '$2 == "comment"' "$work_dir/fresh.tsv" > "$work_dir/comments.tsv" || return 1
  awk -F'\t' '{ split($1, a, "#"); print a[1] }' "$work_dir/comments.tsv" |
    sort | uniq -c > "$work_dir/groups.tsv" || return 1
  notify_each "$work_dir/alone.tsv" || failed=1
  while read -r count url; do
    rows="$work_dir/pr-comments.tsv"
    awk -F'\t' -v u="$url#" 'index($1, u) == 1' "$work_dir/comments.tsv" > "$rows" || {
      failed=1
      continue
    }
    if [ "$count" -le 4 ]; then
      notify_each "$rows" || failed=1
      continue
    fi
    if ! last=$(sort -t
    if show_notification "💬 $count new comments · $(cut -f5 <<< "$last")" \
      "$(subtitle_for "$who" "$(cut -f6 <<< "$last")" "$(cut -f3 <<< "$last")")" \
      "$(from_tsv "$(cut -f7 <<< "$last")")" "$url"; then
      cut -f1 "$rows" >> "$seen_file" || failed=1
    else
      delivery_failed "$(cut -f5 <<< "$last")"
      failed=1
    fi
  done < "$work_dir/groups.tsv"
  return "$failed"
}

notify_each() {
  local key kind when actor pr pr_author text failed=0
  while IFS=$'\t' read -r key kind when actor pr pr_author text; do
    if show_notification "$(kind_label "$kind") · $pr" \
      "$(subtitle_for "$actor" "$pr_author" "$when")" \
      "$(from_tsv "$text")" "${key%#review-requested*}"; then
      printf '%s\n' "$key" >> "$seen_file" || failed=1
    else
      delivery_failed "$pr"
      failed=1
    fi
  done < "$1"
  return "$failed"
}
\t' -k3,3 "$rows" | tail -1) ||
      ! who=$(cut -f4 "$rows" | sort -u | paste -sd "," - | sed 's/,/, /g'); then
      failed=1
      continue
    fi
    if show_notification "💬 $count new comments · $(cut -f5 <<< "$last")" \
      "$(subtitle_for "$who" "$(cut -f6 <<< "$last")" "$(cut -f3 <<< "$last")")" \
      "$(from_tsv "$(cut -f7 <<< "$last")")" "$url"; then
      cut -f1 "$rows" >> "$seen_file" || failed=1
    else
      delivery_failed "$(cut -f5 <<< "$last")"
      failed=1
    fi
  done < "$work_dir/groups.tsv"
  return "$failed"
}

notify_each() {
  local key kind when actor pr pr_author text failed=0
  while IFS=$'\t' read -r key kind when actor pr pr_author text; do
    if show_notification "$(kind_label "$kind") · $pr" \
      "$(subtitle_for "$actor" "$pr_author" "$when")" \
      "$(from_tsv "$text")" "${key%#review-requested*}"; then
      printf '%s\n' "$key" >> "$seen_file" || failed=1
    else
      delivery_failed "$pr"
      failed=1
    fi
  done < "$1"
  return "$failed"
}
