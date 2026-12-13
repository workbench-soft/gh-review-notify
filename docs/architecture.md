# Architecture

gh-review-notify is one bash script that a macOS `launchd` agent starts every
few minutes. It reads GitHub through the `gh` CLI and shows notifications
through `terminal-notifier`.

## Parts

- **`gh-review-notify`** the generated installer target. `src/*.sh` holds focused authored modules; `scripts/build.sh` assembles them, and lint checks parity. `main` runs the steps below in order.
- **`install.sh`** copies the script to `~/.local/bin`, writes the agent plist
  and loads it.
- **`uninstall.sh`** unloads the agent and deletes the files `install.sh` made.
- **`tests/`** canned GitHub answers, stubs for `gh`, `date` and
  `terminal-notifier`, and the expected output.

```mermaid
flowchart LR
  launchd[launchd agent] -->|every 180 s| script[gh-review-notify]
  script -->|gh search, gh api| github[(GitHub API)]
  script <--> cache[(~/.cache/gh-review-notify)]
  script --> notifier[terminal-notifier or osascript]
  notifier --> center[macOS Notification Center]
```

## One run

1. **Lock** `take_lock` holds an OS advisory lock on the persistent
   `lock.flock` file and keeps a directory marker in `lock/`. A second run
   quits at once, even if the owner runs for more than 15 minutes.
2. **List PRs** `list_involved_prs` searches open PRs you authored, take part
   in or reviewed, updated in the last 3 days. A failed search stops the run
   before any cache file changes.
3. **Review requests** `collect_review_requests` keeps the requests that name
   you, and drops the team ones. A failed lookup stays out of the cache, so
   the next run asks again. A personal request uses the latest named timeline event;
   an unchanged PR reuses its cached lookup. Each hit reads its cached timestamp,
   scope and format in one pass, including legacy rows without a format.
4. **Read events** `collect_pr_events` reads reviews and comments of each PR
   whose `updatedAt` moved, or every PR on a seed. The poll classifies all
   watched PRs in one timestamp-cache scan. A conversation comment
   counts when it was written in the last 3 days, whatever its last edit.
   `fetch_pr_event_rows` gathers and decodes all three event sources, while the
   caller alone decides whether to save the PR timestamp. A failed transport or
   response decode leaves the PR out of the timestamp cache;
   a regular poll keeps valid rows, while an incomplete seed fails.
5. **Queue events** `prepare_pending` merges saved payloads with new events, drops keys in `seen.txt`, then atomically persists the pending queue before advancing PR caches.
6. **Notify** `deliver_notifications` dispatches approvals alone and delegates each comment group to `notify_comment_group`, which folds more than 4 comments on a PR into 1. Successful helper calls append their keys to `seen.txt`; failed events remain queued. Both delivery paths distinguish retryable notification failures from acknowledgement-write failures, which stop delivery.

```mermaid
sequenceDiagram
  participant A as launchd
  participant S as gh-review-notify
  participant G as GitHub
  participant C as cache
  participant N as Notification Center
  A->>S: start
  S->>G: search PRs, review requests
  S->>C: read pr-updated.tsv
  S->>G: reviews and comments of changed PRs
  S->>C: persist unseen pending payloads
  S->>N: notifications
  N-->>S: helper acknowledgement or failure
  S->>C: record acknowledged keys; retain failures
```

## Data

The script keeps its state in `~/.cache/gh-review-notify`, readable by your
account only, since it lists the URLs of private PRs:

| File                  | Holds                                                                                                 |
| --------------------- | ----------------------------------------------------------------------------------------------------- |
| `seen.txt`            | the key of each seeded or helper-acknowledged event, without a count limit                            |
| `pr-updated.tsv`      | PR url and the `updatedAt` read last time                                                             |
| `review-requests.tsv` | PR url, `updatedAt`, and `personal` or `team`, with a fourth `timeline-v2` field for personal lookups |
| `pending.tsv`         | full payloads waiting for acknowledged delivery                                                       |
| `lock/`               | compatibility marker; recovered under the OS lock after an interrupted poll                           |
| `lock.flock`          | persistent inode for process-lifetime exclusion; never unlink while installed                         |

An event key is the GitHub URL of the review or comment. A review request uses
the PR URL plus `#review-requested-` and the GitHub timeline event ID.
A legacy `personal` cache entry retains its old timestamp until migration succeeds.
An acknowledged legacy key covers an event at or before that timestamp; newer
requests use the new key. If the old cache is missing, the event is not suppressed.
`migrate_legacy_request_key` separates local persistence from timeline decoding.
An unreadable acknowledgement history stops the poll before the pending queue changes.

## Outside services

- **GitHub** through `gh search prs` and `gh api`, with the login of `gh auth`.
- **Homebrew** installs `jq` and `terminal-notifier` at install time.
- **launchd** runs the agent `io.github.gh-review-notify`.

## Decisions

### Platform: macOS only

- **Picked** a `launchd` user agent and macOS Notification Center.
- **Why** the tool was built for the Mac the person reviewed code on.
  `launchd` gives a timer that catches up on wake, and `terminal-notifier`
  opens a URL on click.
- **Trade-off** Windows and Linux get no notifications. Development moved to
  Windows, and the Windows installer in `local-ci` skips this tool.
- **Rejected**
  - **A cross platform app** each OS needs its own timer and notifier.
- **Cost to undo** high. The agent, the notifier calls and `install.sh`
  change.

### Language: one bash script

- **Picked** `gh-review-notify` is a single bash file that calls `gh`, `jq`
  and `terminal-notifier`.
- **Why** the job is glue between CLIs that the Mac already has or Homebrew
  installs. One file copies into `~/.local/bin` with no build and no
  runtime. No source records why bash won.
- **Trade-off** the org rule writes scripts in TypeScript run by Node, so the
  tool is off that rule. Bash has no types, and the tests need stubs for
  `gh`, the BSD `date` and the notifier.
- **Rejected**
  - **TypeScript run by Node** the Mac would need Node through mise for a
    background job.
  - **Rust** a binary per CPU to build and ship, for a small background script.
- **Cost to undo** high. A rewrite of the script and its tests.

### Delivery: poll GitHub every 3 minutes

- **Picked** the agent starts the script every 180 seconds.
  `GH_REVIEW_NOTIFY_INTERVAL` changes it.
- **Why** GitHub tells by email, and an approval waits for hours when mail
  gets checked twice a day. A poll needs no server.
- **Trade-off** an event shows up to 3 minutes late, and only while the Mac
  is awake.
- **Rejected**
  - **GitHub email** too slow, as above.
  - **The GitHub app for Slack** it posts each review in the repo with no
    "only mine" filter. `/github subscribe` refuses to run in a DM.
  - **Webhooks** GitHub would need a public address that reaches the Mac.
- **Cost to undo** medium. The agent plist and the run loop change.

### GitHub access: the `gh` CLI

- **Picked** each call goes through `gh search prs` and `gh api` with the
  `gh auth` login.
- **Why** `gh` keeps the login, so the tool stores no token. The install
  fetches its files through `gh api` too, since a private repo broke the
  `raw.githubusercontent.com` link.
- **Trade-off** the tool stops when `gh` loses its login. It works with
  github.com only.
- **Rejected**
  - **`curl` with a token** the tool would need to store and refresh a
    token.
- **Cost to undo** medium. Every GitHub call changes.

### State: flat files in `~/.cache/gh-review-notify`

- **Picked** `seen.txt` retains all seeded and acknowledged event keys. The `.tsv` files
  hold the `updatedAt` of each PR.
- **Why** `grep` and `awk` read them from bash, and a run reopens only the
  PRs whose `updatedAt` moved. A later run then takes under 10 seconds.
- **Trade-off** the private event history grows with activity. Dropping keys by
  count can replay old events from a changed PR. The files carry no format
  number; a new format takes a new file name, and the script then reseeds.
- **Rejected**
  - **SQLite** bash would need the `sqlite3` CLI and SQL for a list of URLs.
  - **No cache** each run would read every PR, which takes a minute.
- **Cost to undo** low. The script reseeds from GitHub on its next run.

### Noise filter: people only, with bursts folded

- **Picked** bot comments stay out, team review requests drop, and more than
  4 comments on one PR fold into 1. Approvals and change requests come on
  their own.
- **Why** CodeRabbit and Semgrep post dozens of comments and hide the people.
  Most review request noise came from team requests.
- **Trade-off** a person who wants bot comments sets
  `GH_REVIEW_NOTIFY_BOTS=1`.
- **Rejected**
  - **One notification per event** 10 inline comments gave 10 pop ups.
- **Cost to undo** low. `deliver_notifications` and the filters.

### Notifier: `terminal-notifier` with an `osascript` fallback

- **Picked** `terminal-notifier` when it is installed. `osascript` shows the
  text when it is missing.
- **Why** a click on a `terminal-notifier` alert opens the exact comment.
- **Trade-off** Homebrew installs one more package.
- **Rejected**
  - **`osascript` only** `display notification` takes no click action.
- **Cost to undo** low. One function.

### Install source and CI: latest `main`, checks on GitHub runners

- **Picked** `install.sh` fetches the latest `main`. Checks run on a GitHub
  macOS runner, and each green push gets a date release.
- **Why** the repo is public, so GitHub runners cost 0 minutes and fork code
  stays off the PC.
- **Trade-off** an install can pick up a commit before its checks on `main`
  finish.
- **Rejected**
  - **The PC runner** a public repo would run outside code on the PC.
  - **A Homebrew tap** it needs a formula update per release.
- **Cost to undo** low. `install.sh` and the workflows.
