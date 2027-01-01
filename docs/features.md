# Features

## Review and comment notifications

A notification shows each review and comment another person leaves on the open
PRs you take part in. The agent checks GitHub every 3 minutes by default.
Set `GH_REVIEW_NOTIFY_INTERVAL` at install time to change the interval.
The installer preserves home directory paths containing XML special characters
in the launchd property list.
The printed test command also escapes shell metacharacters in the installed path.

- **Where** Notification Center. With terminal-notifier, a click opens the
  individual review or comment. The AppleScript fallback shows a notification
  without a GitHub link; open the named PR manually.
- **Limits** github.com only. By default, the agent searches for open PRs with
  updates in the last 3 days and reads the newest 1,000 per search. Set
  `GH_REVIEW_NOTIFY_DAYS` at install time to change the lookback. The log warns
  when a search reaches its limit.
- **History** acknowledged events stay recorded, even after more than 3,000
  later events, so changed PRs do not replay them.

Long review and comment previews show an ellipsis when shortened; notification links still open the source.

Spec: [review-notifications](../specs/review-notifications.md).

## Review requests

A notification shows when someone asks you by name to review a PR, including
a later request for the same PR.

- **Where** Notification Center, with the 👀 badge. With terminal-notifier,
  a click opens the PR page.
- **Limits** a request sent to one of your teams stays silent. The agent searches
  open review requests regardless of when the PR was last updated. This search
  also reads up to 1,000 PRs and logs possible truncation at that limit.

Spec: [review-notifications](../specs/review-notifications.md).

## Comment bursts

More than 4 new comments on one PR in a run come as 1 notification with the
count and the names. Approvals and change requests still come one by one.

- **Where** Notification Center. With terminal-notifier, a click opens the PR.

Spec: [review-notifications](../specs/review-notifications.md).

## Quiet first run

The first run records the last 3 days of events and shows none of them. A first
run that fails records nothing, so the next run seeds again. The poll lock
regression tests check competing polls even after 15 minutes, immediate
recovery after a new owner exits, expired legacy empty locks and preservation
of acknowledged keys after completed seeds or ordinary polls. A failed temporary
workspace allocation releases the lock without changing caches or calling GitHub.
If the private cache directory cannot be created or protected, the poll stops
before acquiring the lock or calling GitHub. If history, event or cache file
initialization fails, the poll releases the lock and stops before GitHub calls.
An empty GitHub login stops the poll before PR searches, cache advancement or
notifications; an incomplete seed is removed and existing history is retained.
An event decoding failure also prevents a PR timestamp from advancing. A regular
poll retains valid events and retries the PR; a seed fails and retries.
A failed local watched-PR list or timestamp staging write stops the poll before
it saves the caches or delivers notifications. The same rule covers local
review-request staging, including legacy scope preservation.

- **Where** the install prints "Seeded N past events".

Spec: [review-notifications](../specs/review-notifications.md).

## Bot filter

Comments by bot accounts stay silent.

- **Where** `GH_REVIEW_NOTIFY_BOTS=1 ./install.sh` turns them on.

Spec: [review-notifications](../specs/review-notifications.md).

## Status and test

- **`--status`** prints the agent state, the account, the last completed poll,
  its complete/partial/delivery-pending outcome, the settings, pending delivery
  count and the log path. Early failures preserve the previous completed poll;
  an absent record is shown explicitly, while an empty, unreadable or non-regular
  record shows unavailable status. Partial polls retain valid events and
  retry failed PRs; a search at GitHub's ceiling also counts as partial.
  A failed launchd query reports unavailable agent status, not an unloaded agent.
  A failed or empty GitHub account lookup reports no account, without partial output.
  An unreadable or non-regular history or queue file shows an unavailable count;
  a missing file counts as zero.
  Lookback and bot values describe the current command, not the installed agent.
  Reinstalling with omitted settings resets them to defaults.
- **`--test`** sends a test notification and exits nonzero if the notification helper fails.
- **`--help`** lists the options. An unknown option prints the list and
  stops before any GitHub call.

Spec: [review-notifications](../specs/review-notifications.md).

## Uninstall

The uninstall command attempts to remove the installed script, agent plist,
cache and log. A failed file removal returns a failure status instead of
reporting success. The command still attempts the other removals. Fix the
reported file error and run the command again.

Spec: [review-notifications](../specs/review-notifications.md).

## Releases

- **What it gives** a tagged release such as `v2026.10.30.1` for each push to `main` that passes `shellcheck`. Its notes list the commits since the release before.
- **Where** the [Releases page](https://github.com/workbench-soft/gh-review-notify/releases).
- **Limits** notes only, with no files to download.

Spec: [releases](../specs/releases.md).

## Delivery recovery

Failed notifications stay in a private queue and retry on the next successful check, even if the PR has not changed. A successful helper call acknowledges its events; macOS notification permissions still control whether a banner appears. The queue
regression test covers duplicate event keys, persisted payload precedence and
partial acknowledgement. If preparing the individual or grouped notification
files fails, delivery returns a failure status and queued events remain for retry.
If extracting one PR's comments or preparing its folded summary fails, that group
is skipped without acknowledgement. If writing an acknowledgement fails after a
successful helper call, further delivery stops to limit repeated notifications on
retry. Helper failures alone still allow independent events to be delivered.

Spec: [delivery-retry](../specs/delivery-retry.md).
