# Changelog

## Unreleased

- **CI** verify Dependabot updates with the full macOS lint and notification tests before automatic merge.

- **Uninstall** Report a failed removal and let the user retry.

- **Checks** the number check of the installer settings takes one line, so `install.sh` is back at its earlier size.

- **Security** create the launchd notification log with private permissions and restrict existing log files before loading the agent.

- **CI** expose the isolated notification CLI suites as `mise run e2e`.

- **Notifications** preserve empty TSV fields so missing authors do not shift the title, byline or message.

- **Installer** print a copyable test command for home paths with spaces or shell metacharacters.

- **Poll recovery** stop before PR searches or cache advancement when the GitHub account lookup returns no login.

- **Installer** preserve home directory paths containing ampersands and angle brackets in the launchd property list.

- **Tests** cover literal quotes and backslashes in AppleScript notification strings.

- **Status** discard incomplete or empty GitHub account lookups rather than reporting an unconfirmed login.

- **Installer** check authentication and download with the GitHub CLI on the background agent's path, even when the shell finds another copy.

- **Queue recovery** cover a failed atomic replacement and verify the original pending queue survives until a successful retry.

- **Poll recovery** reject malformed pull request URLs before updating notification caches.

- Show an ellipsis when review or comment notification previews are shortened.

- **Command line** reject empty or combined options before polling or sending a test notification. Show usage instead of ignoring arguments.

- **Notifications** explain which clicks open a review, comment or PR, and how to navigate manually with the AppleScript fallback.

- Stop legacy review request migration when acknowledgement history cannot be read.

- **Settings** document preserving custom settings during updates and distinguish manual status from installed agent settings.

- **Status** distinguish an unavailable completed-poll record from one that has never been recorded.

- Clarify the Homebrew and GitHub CLI setup needed before installing.

- Separate event fetching from PR timestamp acknowledgement; regression checks cover transport and decode failures for all three event sources.

- CI: keep the shellcheck checkout token out of later Git commands.

- Separate comment-group delivery from the polling dispatcher while preserving notification and acknowledgement behavior.

- **Poll recovery** stop on failed local review-request staging writes before saving caches or delivering notifications.

- **Status** show unavailable history and queue counts when a cache file cannot be read, rather than reporting zero.

- **Status** distinguish a failed launchd query from an unloaded agent while keeping the remaining diagnostics visible.

- **Poll exclusion** hold an OS lock for the full poll lifetime, preventing a long-running poll from being overtaken and repeating notifications.

- **Delivery recovery** stop further notification delivery if saving an acknowledgement fails, limiting repeat notifications on retry.

- **Delivery recovery** retry a folded comment group if sorting its latest comment or author summary fails, without acknowledging its events.

- **Poll recovery** stop on failed local PR list or timestamp staging instead of treating incomplete results as a successful poll.

- **Status** show the last completed poll and its complete, partial or delivery-pending outcome rather than the cache timestamp; early failures no longer look like completed checks.

- **Poll recovery** stop before GitHub requests when local history, event or cache files cannot be initialized; release the lock and preserve existing history.

- **Delivery recovery** skip a PR's comments when row extraction fails; retain its queued events and report failure.

- **Delivery recovery** stop with a failure status before calling notification helpers when local grouping files cannot be written; retain queued events for retry.

- **Event decoding** retry a PR when any review or comment response cannot be decoded, keeping valid events from a regular poll and preventing incomplete seeds.

- **Cache setup** stop with an error if the private cache directory cannot be created or protected, before any GitHub request or cache write.

- **Poll recovery** stop before cache changes or GitHub requests when temporary workspace creation fails, and release the lock for the next run.

- **Tests** protect poll lock exclusion, expired lock recovery and seed cleanup against regressions.

- **Tests** protect notification queue deduplication, original pending payloads and partial acknowledgement against regressions.

- **Notification history** retain acknowledged event keys instead of dropping them after 3,000 later events, preventing duplicate notifications when a PR changes.

- **Search coverage** check up to 1,000 PRs per search instead of 100, with a log warning if GitHub's result limit is reached.

- **Review requests** a repeat request on the same PR now gets its own notification; unrelated updates do not repeat an acknowledged request.

- **Delivery recovery** failed notification helpers leave events in a private durable queue, with a pending count and retry on the next check. Only acknowledged events are marked seen; `--test` reports helper failures. The installed single-file script is generated from focused source modules.

- **No release for docs** Release runs the shared `affected` step of `workbench-soft/ci` with `since: release`, so a push that changed only Markdown or `docs/` since the last tag cuts no release. Proof with `affected.ts --since release`: code commit `a55f8ab` gives `run=true`, docs commit `fcfc624` gives `run=false`.
- **Older runs stop on GitHub** a newer push to `main` cancels the Checks and the release build of the older commit through `concurrency`, with the local-ci page off too.

- **CI** the release notes test sets its own `GITHUB_REPOSITORY`, so it passes on the runner, where GitHub sets one.

- **Reseed** a run without `seen.txt` reads every PR again, so old events of a PR stay quiet when it changes later. Before, they popped up as new.
- **Private cache** `~/.cache/gh-review-notify` is readable by your account only, the folder of an older install too. Before, other Mac accounts could list your private PR URLs.
- **Log** each error line starts with its time, and the log keeps its last 1000 lines once it passes 1 MB.
- **Help** `--help` lists the options, and an unknown option stops with the list. Before, both ran a full check of GitHub.
- **Missing tools** the install checks gh, jq and terminal-notifier in the folders the agent searches, and the run names those folders when gh or jq is missing. Before, a jq from mise passed the install and every run failed.
- **Newest first** each search keeps the 100 most recently updated PRs, so a fresh review request isn't cut past 100 open ones.
- **Battery** the agent runs as a macOS background job, and `seen.txt` is rewritten only once it passes 3000 keys.
- **Messages** `--status` says "offline or logged out" when the account check fails, a failed first install run points at the message on screen, and the install summary gives the full path when `~/.local/bin` is off PATH.
- **CI** lint finds each shell script through `shfmt -f`, the pre-push hook included. Dependabot keeps the action pins current, mise-action is 5.2.7, release notes drop `Co-Authored-By` trailers, and tests cover the bots setting, the lock and the comment fold.

- **Lint before the push** a pre-push hook runs `mise run lint`, so a lint or format error stays on the PC instead of failing Checks on `main`.

- **Docs** the README and the release spec say the script checks its settings at each run, and that Release starts on `workflow_run` of shellcheck.

- **CI** Release starts on `workflow_run` once shellcheck passes on `main`, one at a time. No job holds a runner while it waits.

- **CI** `gh release create` makes the tag with the release, so a failed publish leaves no stray tag. The Release comments say what each step does, the guard script is the `repo-ci` one with its run bit, and the docs lose the agent rules pasted in by the CI rollout.
- **Parallel release builds** releases build beside checks after a push. Only publication waits for matching checks; open PRs hold no build.

- **CI** Release waits while a PR of an agent session is open, so the last merge of a batch releases them all.
- **Settings** a run with a bad `GH_REVIEW_NOTIFY_DAYS` or `GH_REVIEW_NOTIFY_BOTS` stops and says what it takes. Before, it called GitHub with a broken date and logged a GitHub failure.
- **CI** mise pins `jq` and runs the tests through `mise run test`. Both workflows check out with the same `actions/checkout` release.
- **Docs** each heading of `docs/features.md` links its spec, and each feature that had no spec got one.
- **Markdown** markdownlint-cli2 lints the docs in `mise run lint`.

- **Architecture decisions** `docs/architecture.md` gets a Decisions section. Each big choice names its reason, its cost and the rivals it beat.

- **Lint and format** shfmt formats the scripts and oxfmt the Markdown. CI runs `mise run lint` with shellcheck.

- **Releases** each push to `main` that passes `shellcheck` gets a GitHub release such as `v2026.10.30.1`. Its notes list the commits since the release before.
- **Public** the repo is open source. CI runs on a GitHub macOS runner in place of the Windows PC.
- **Status** `--status` says whether the agent runs right now or waits for its next run. Before, it said "running" in both cases.
- **Offline log** a run without network logs "Check the network, or run gh auth login". Before, it said gh was logged out.
- **Install settings** `install.sh` stops on a bad interval, days or bots value and says what it takes. Before, the value went into the agent and broke it.
- **Update** a failed download during `install.sh` keeps the installed script. Before, the running agent got an empty or half written script.
- **PR titles** a backslash in a PR title shows once on an approval with no text. Before, it showed twice.
- **Edited comments** an old comment on the conversation tab, edited today, stays silent. Before, it popped up as new with its old date.
- **Review requests** a failed reviewer lookup is asked again on the next run. Before, the request counted as a team request and stayed silent.
- **Search errors** a failed GitHub search stops the run and keeps the caches. On the first run any failed call stops it, so a first install during an outage no longer floods the next run with 3 days of old events.
- **CI** runs on pushes to main only. PR runs are off, and the workflow says how to turn them back on.
- **CI** a newer push to main or to a PR cancels the checks and deploys still running for the older commit.
