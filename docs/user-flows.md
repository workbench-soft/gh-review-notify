# User flows

## Install

1. The person runs the `gh api ... install.sh` one-liner from the README.
2. `install.sh` checks for macOS, `gh`, the `gh` login and Homebrew.
3. Homebrew installs `jq` and `terminal-notifier` if they are missing.
4. The first run records the last 3 days of events without notifications.
5. The agent loads, and a test notification shows.

```mermaid
flowchart TD
  start[Run the install one-liner] --> checks{macOS, gh, login, brew?}
  checks -- no --> stop[Message says what to install]
  checks -- yes --> deps[brew installs jq, terminal-notifier]
  deps --> seed[First run records past events]
  seed --> agent[Agent loads]
  agent --> test[Test notification]
```

## Update with custom settings

1. Inspect the saved launch agent plist before updating (see the README).
2. Run the installer with all desired non-default settings in one invocation.
   Omitted settings return to defaults.
3. Inspect the plist again to confirm the saved interval, lookback and bot filter.
   A manual `--status` shows the current command's lookback and bot values,
   which can differ from those of the scheduled agent.

## A review lands

1. A person approves, asks for changes or comments on a PR you take part in.
2. Within 3 minutes the agent runs the script.
3. A notification shows the kind, the PR, the person and the time.
4. With terminal-notifier, a click opens the review or comment on GitHub.
   A personal review request opens the PR page. If the AppleScript fallback
   shows the notification, open the named PR manually instead.

An individual comment with terminal-notifier follows this path:

```mermaid
flowchart LR
  review[Reviewer acts on GitHub] --> run[Agent run]
  run --> pop[Notification]
  pop -->|click| page[Comment on github.com]
```

## A comment burst

1. A reviewer leaves 5 or more inline comments at once.
2. The next run shows 1 notification, "💬 N new comments", with the names.
3. With terminal-notifier, a click opens the PR. With the AppleScript
   fallback, open the named PR manually.

With terminal-notifier:

```mermaid
flowchart LR
  burst[5+ new comments on a PR] --> one[1 notification with the count]
  one -->|click| pr[PR page]
```

## Troubleshoot

If the shell cannot find the command, run the installed script directly:

```sh
"$HOME/.local/bin/gh-review-notify" --status
"$HOME/.local/bin/gh-review-notify" --test
```

1. The person runs `gh-review-notify --status` to see the agent, the account
   and the last completed poll. A partial outcome means some PRs could not be
   checked or a search reached GitHub's limit; valid notifications still arrive.
   A failed early poll does not replace that record. A failed launchd query
   means the agent state is unknown, not that the agent needs reinstalling.
   An unavailable history or queue count means the cache file could not be read.
   An unavailable completed-poll record means its file could not be read or was
   empty or non-regular; it does not mean that the first poll never ran.
2. `gh-review-notify --test` sends a test notification.
3. A failed helper prints an error and leaves events pending. After fixing the helper, `--test` checks it again; the next successful poll retries queued events.
4. If the helper succeeds but no banner appears, the person allows terminal-notifier in System Settings > Notifications.

```mermaid
flowchart TD
  none[No notifications] --> status[--status]
  status --> test[--test]
  test -- nothing shows --> settings[Allow terminal-notifier in System Settings]
```

## Uninstall

1. The person runs the `gh api ... uninstall.sh` one-liner.
2. The script attempts to stop the agent and remove the script, plist, cache and log.
3. If a removal fails, the command reports the error and exits nonzero. Fix the
   reported file error and run the uninstall command again.

```mermaid
flowchart LR
  run[Run the uninstall one-liner] --> stop[Try to unload agent]
  stop --> clean{All file removals succeed?}
  clean -- yes --> done[Removed]
  clean -- no --> retry[Fix reported file error and retry]
```
