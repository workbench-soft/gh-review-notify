# gh-review-notify

Your Mac pops a notification when a person reviews or comments on your pull
request. With terminal-notifier, a click opens the relevant comment or pull
request.

## Why it exists

GitHub tells you by email. If you check mail twice a day, an approval waits for
hours.

The GitHub app for Slack posts each review in the repo, and it has no filter
for "only mine". `/github subscribe` also refuses to run in a DM with the app,
so you would need a channel just for yourself.

## What it does

A `launchd` agent starts a shell script every 3 minutes. The script asks the
GitHub CLI for each open pull request you take part in:

- **Author** you opened it.
- **Involved** you commented, or were mentioned or assigned.
- **Reviewer** you reviewed it before.
- **Asked** someone requested your review by name.

The script reads the reviews, the comments on the conversation tab and the
inline comments on the diff. It drops your own and the ones it already showed.
Each new personal review request can notify again, even on the same PR.
Each one left gets a notification:

```text
✅ Approved · api-users#570
alice · your PR · 14:32
LGTM
```

- **Title** says what happened: ✅ approved, ⛔️ changes requested, 👀 review
  requested, 📝 review, 💬 comment.
- **Subtitle** names the person, whose pull request it is, and the time in your
  timezone. An event from before today shows the date too: `Sep 15, 18:04`.
- **Preview** long review and comment text ends with an ellipsis when shortened.
- **Click** opens an individual review or comment, such as
  `.../pull/42#discussion_r123`. A review request or a grouped comment
  notification opens the PR page instead. If terminal-notifier is missing,
  the macOS AppleScript fallback can show a notification but does not attach
  a GitHub link; open the named PR in GitHub manually.

## What it leaves out

- **Bots** CodeRabbit and Semgrep post dozens of comments and hide the people.
  `GH_REVIEW_NOTIFY_BOTS=1` shows them again.
- **Team requests** GitHub search counts a review asked of your team as
  `review-requested:@me`, and most of the noise comes from there. The script
  checks each hit against `requested_reviewers` and keeps only your own name.
- **The rest** your own comments, closed PRs and CI.

## Bursts and the first run

Five or more new comments on one PR in a poll fold into "💬 7 new comments ·
api-users#570", with the names below. An approval or a change request comes on
its own, so a pile of comments can't hide it.

The first run records the last 3 days without a sound, so old events don't
flood the screen. The events already shown are listed in
`~/.cache/gh-review-notify/seen.txt`. The history retains acknowledged keys
without a count limit so a changed PR cannot replay an older event.

## Install

You need macOS, [Homebrew](https://brew.sh), and a signed-in
[GitHub CLI](https://cli.github.com). If `gh` was installed only for your shell,
run `brew install gh` so the background agent can find it on its standard
path. Use `gh auth login` before running the installer.

The installer checks the login and fetches files through the `gh` found on
the background agent's path. The poll uses macOS's system Perl for its file lock.

```sh
/bin/bash -c "$(gh api -H 'Accept: application/vnd.github.raw' repos/workbench-soft/gh-review-notify/contents/install.sh)"
```

1. Homebrew installs `jq` and `terminal-notifier` if they are missing.
2. The script goes into `~/.local/bin`. Stock macOS leaves that folder off
   `PATH`, and then the install prints the line to add to `~/.zshrc`.
3. The agent loads, and it starts again at each login.
   Home directory paths containing XML special characters are preserved in the agent settings.

To read the code before you run it:

```sh
gh repo clone workbench-soft/gh-review-notify
cd gh-review-notify && ./install.sh
```

The install ends with a test notification. If it doesn't show, switch on
**System Settings > Notifications > terminal-notifier** and run:

```sh
"$HOME/.local/bin/gh-review-notify" --test
```

The full path works before you add the folder to your `PATH`. The installer
prints a shell-escaped test command when the installed script is not on `PATH`,
so home paths containing spaces or shell metacharacters work too.

## Settings

The installer checks these and writes them into the agent. A value it can't
use stops the install with a message. Each run checks the days and the bot
setting again, and a bad value stops the run with a line in the log:

```sh
GH_REVIEW_NOTIFY_INTERVAL=60 ./install.sh   # poll every 60 seconds, default 180
GH_REVIEW_NOTIFY_DAYS=7 ./install.sh        # look 7 days back, default 3
GH_REVIEW_NOTIFY_BOTS=1 ./install.sh        # bot comments too, default off
```

The first run reads each pull request you take part in, and it takes a minute.
Later runs open only the PRs whose `updatedAt` moved. A run then takes under 10
seconds and a few API calls out of the 5000 GitHub gives you an hour.
Each search reads up to 1,000 PRs, newest updated first. At that limit, the log
warns that results may be incomplete.

Run the install again to update. A failed download keeps the script you have.
Each install rewrites the agent settings: omitted values return to their
defaults. Before updating an existing custom setup, inspect the saved values:

```sh
plutil -p "$HOME/Library/LaunchAgents/io.github.gh-review-notify.plist"
```

Look for `StartInterval` (seconds), `GH_REVIEW_NOTIFY_DAYS` and
`GH_REVIEW_NOTIFY_BOTS`. Pass all non-default values together when updating.
For example, to keep a 60-second interval, a 7-day lookback and bot comments:

```sh
GH_REVIEW_NOTIFY_INTERVAL=60 GH_REVIEW_NOTIFY_DAYS=7 GH_REVIEW_NOTIFY_BOTS=1 \
  /bin/bash -c "$(gh api -H 'Accept: application/vnd.github.raw' repos/workbench-soft/gh-review-notify/contents/install.sh)"
```

Use your own saved values rather than the example values. After installation,
inspect the same plist again to confirm the settings written by the installer.

## Uninstall

Uninstalling removes the local notification history, pending queue and log.
Reinstalling starts with a fresh history. Homebrew dependencies stay installed.

```sh
gh api -H 'Accept: application/vnd.github.raw' repos/workbench-soft/gh-review-notify/contents/uninstall.sh | bash
```

If a file cannot be removed, the command reports the error and returns a
failure status. It still attempts the other removals. Fix the reported file
error and run the uninstall command again.

## No notifications?

Run these commands even if the install folder is missing from your `PATH`:

```sh
"$HOME/.local/bin/gh-review-notify" --status
"$HOME/.local/bin/gh-review-notify" --test
"$HOME/.local/bin/gh-review-notify" --help
tail ~/Library/Logs/gh-review-notify.log
```

Status reports the agent, account and last completed poll. A failed or empty
GitHub account lookup reports no account without displaying partial output.
Its lookback and
bot values come from the current command's environment (or defaults), not
from the saved agent plist. Inspect the plist above for the installed settings.
The test checks the macOS side only.
Omit arguments to poll once. An empty argument or multiple options prints
usage and exits without polling or sending a test notification.

The last completed poll in `--status` is marked complete, partial, or delivery
pending (including both conditions). A partial poll keeps valid notifications
and retries failed PRs; reaching GitHub's search ceiling also counts as partial.
A failed early poll leaves the previous completed record unchanged. If no record
exists yet, status says so instead of guessing from a cache timestamp.
An existing empty, unreadable or non-regular poll record shows unavailable
status instead of suggesting that no poll has completed.
If the launchd query fails, status reports that the agent state is unavailable
instead of suggesting a reinstall; the other diagnostics still appear.
A missing history or pending queue file counts as zero; a failed read or
non-regular cache file shows an unavailable count.

"Could not read your GitHub login" in the log means the Mac was offline or
`gh` lost its login. "A GitHub call failed" means a call hit an error or the rate
limit, and the next run tries again. Each error line starts with its time, and
the log keeps its last 1000 lines once it passes 1 MB.

A user agent runs while you are logged in, and it sleeps with the Mac. On wake
it runs once and catches up.

It works with github.com only. Enterprise hosts are out.

## Development

Run `mise run e2e` to exercise the notification and recovery journeys with
isolated fixtures. The existing `mise run test` command runs the same suite.
No live GitHub calls or desktop notifications are sent by the tests.

`tests/run.sh` runs the script against canned GitHub answers in
`tests/fixtures`, feeds `install.sh` and the script bad settings, and runs the release scripts on a scratch repo. Stubs stand in for `gh`, the macOS `date` and
`terminal-notifier`, so it runs on Windows too. The queue regression test checks
that re-fetched events do not duplicate pending notifications and that partial
acknowledgement retains the other events. The poll lock tests check exclusion even after 15 minutes, recovery after a
process exits, legacy expired-lock recovery, seed cleanup and failed local
lock or workspace allocation. Do not run old and new script copies together. The poll initialization test checks that local file failures stop
before GitHub calls and preserve existing history. The cache setup test checks
that a directory or permission failure stops before GitHub calls or cache writes.
The event decoding test checks that malformed responses retry without losing valid events.
It also checks that incomplete local PR staging stops the poll. The request
staging test checks failed writes to request lists, scope caches and event rows. The delivery grouping test
checks that failed temporary writes stop affected delivery and leave queued events
for retry, including extraction of individual and folded PR comments and
failed folded-comment summary sorts. The acknowledgement regression test checks
that failed history writes stop further delivery while independent helper failures
still allow other groups to proceed.
mise pins `jq` and the linters.

```sh
mise run lint                # shellcheck, shfmt, markdownlint and oxfmt
mise run test                # compares with tests/expected.txt
bash tests/run.sh --update   # rewrites tests/expected.txt after a change you meant
git config core.hooksPath .githooks   # once per clone: lint runs before each push
```

CI runs lint and the full test suite on a GitHub macOS runner. Dependabot PRs
run the same checks before the shared workflow merges a verified update.
Ordinary PRs keep the existing branch-check switch. A main push
starts the independent release workflow, which checks for changes since the last
release. If the changes are limited to Markdown or docs, it skips the release.
Otherwise, it publishes a version such as `v2026.10.30.1` with commit notes on
the [Releases page](https://github.com/workbench-soft/gh-review-notify/releases).
The installer fetches the latest `main`.

## Licence

MIT
