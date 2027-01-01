# macOS notifications for reviews and comments on my PRs

Finished on 2025-09-16, before the history was squashed to one commit. The old
commits are under `refs/backup/main` in the local backup mirror of
`gh-review-notify`.

## Why

GitHub email buried the reviews and comments on my pull requests. A desktop
notification shows each one as it arrives.

## User flows

- **A review lands** the notification names who approved or asked for changes,
  with an emoji badge.
- **A repeat request** each later personal review request can show again; an
  unrelated PR update does not repeat the same request.
- **A comment burst** many comments from one person come as 1 notification.
- **Status** `--status` tells what the tool checked last.

## Files

- **`gh-review-notify`** added.
- **`install.sh`** added.
- **`uninstall.sh`** added.
- **`LICENSE`** added.
- **`.github/workflows/shellcheck.yml`** added.

## Steps, in commit order

1. macOS notifications for reviews and comments on your PRs (4fa80b3, 2025-09-16)
2. Skip bots, fold comment bursts, re-read only the PRs that changed (c150d69, 2025-09-16)
3. Shorter README (3a66012, 2025-09-16)
4. Higher search limit, failed lookups kept out of the cache, `--status` (d75a557, 2025-09-16)
5. Emoji badges, a subtitle byline, approvals and change requests apart from comment bursts (47b9ae7, 2025-09-16)

## Docs

- `README.md`

## Changes

### 2026-12-06 Notify on repeat review requests

- **Why** a PR-wide key hides a later request after a reviewer has already been asked once.
- **Changes** use the latest personal review-request timeline event's ID, actor and time while the reviewer is currently requested. Cache successful lookups, retry failed ones, and keep the notification link on the PR. Quietly migrate a previously acknowledged request when the cached PR timestamp covers that event; preserve pending delivery. With no legacy timestamp, notify rather than guess which event was acknowledged.
- **Acceptance** a second request for the same PR notifies once, an unchanged request stays quiet, a team-only request stays quiet, a failed timeline lookup retries, and old acknowledged requests do not pop up during migration.
- **Docs** README, feature and architecture docs, and changelog.

### 2026-12-06 Cover larger PR searches

- **Why** the 100-result cap can hide eligible PRs and personal review requests.
- **Changes** use the GitHub CLI's paginated search up to GitHub's 1,000-result limit for every search role. Log a possible truncation at that limit; keep existing ordering, filters and event deduplication.
- **Acceptance** a search with 101 matches includes the last match; a full 1,000-result search logs a warning; smaller searches stay quiet; failed searches still return failure.
- **Docs** README, feature docs and changelog.

### 2026-12-06 Retain acknowledged event keys

- **Why** trimming the seen history to 3,000 keys forgets older events that
  GitHub can still return, causing duplicate notifications on changed PRs.
- **Changes** retain the existing private key file without a count limit.
  Keep the on-disk format and delivery retry semantics unchanged.
- **Acceptance** after more than 3,000 later keys, a previously seeded
  review remains acknowledged and a changed PR notifies only for new events.
- **Docs** README, architecture, feature docs and changelog.

### 2026-12-06 Protect poll lock and seed cleanup

- **Why** overlapping polls can deliver the same event twice, and a failed
  initial poll must not leave an incomplete acknowledgement history.
- **Acceptance** a second poll cannot acquire a fresh lock, an expired empty
  lock can be recovered, failed seed cleanup removes its incomplete history,
  and completed seed or ordinary poll cleanup retains acknowledged keys.
- **Docs** README, feature docs and changelog.

### 2026-12-07 Stop when poll workspace creation fails

- **Why** a failed temporary directory allocation leaves the poll using invalid
  paths and potentially changing its caches before it can complete.
- **Acceptance** allocation failure exits nonzero, releases the acquired lock,
  leaves existing cache files unchanged and makes no GitHub requests. A later
  poll can acquire the lock again.
- **Docs** README, feature docs and changelog.

### 2026-12-07 Stop when private cache setup fails

- **Why** a failed directory creation looks like a successful poll. A failed
  permission change allows polling to continue with an unprotected cache.
- **Acceptance** both failures exit nonzero before taking the poll lock or
  calling GitHub. Existing cache contents stay unchanged.
- **Docs** README, feature docs and changelog.

### 2026-12-07 Retry incomplete event decoding

- **Why** a malformed GitHub response can leave event decoding incomplete even
  when the API command exits successfully. Advancing the PR timestamp then
  hides its events until another update.
- **Acceptance** any failed review, conversation or diff decoding prevents
  advancing that PR's timestamp. A seed fails and retries; a regular poll
  retains successfully decoded events and retries the PR on the next run.
- **Docs** README, feature docs, architecture and changelog.

### 2026-12-07 Stop before GitHub when poll files cannot be initialized

- **Why** failed local file initialization can leave a poll running with missing
  history or queue files, even though the failure is unrelated to GitHub.
- **Acceptance** history, event file or cache initialization failure exits
  nonzero before GitHub calls, releases the lock and removes the temporary
  workspace. Failed seeds remove incomplete history; existing history stays.
- **Docs** README, feature docs and changelog.

### 2026-12-07 Distinguish completed and partial polls in status

- **Why** touching the PR cache before GitHub requests makes its timestamp look
  like a completed poll even when the request fails; individual PR failures
  can also leave a partial result without a status indicator.
- **Acceptance** status identifies the most recent completed poll as complete,
  partial, or awaiting notification delivery. Failed early polls do not advance
  that record. A partial poll delivers valid events and retries failed PRs;
  a search at GitHub's result ceiling is partial too. Older caches with no
  record display an explicit unknown state until the next completed poll.
- **Docs** README, feature docs, user flows and changelog.

### 2026-12-07 Reject incomplete local PR event staging

- **Why** a failed watched-PR sort or timestamp-cache write can look like a
  successful poll and discard cache coverage or leave an incomplete seed.
- **Acceptance** failed staging or timestamp writes return failure before the
  poll commits its caches or delivers notifications. Successful staging retains
  the existing event decoding and retry behavior.
- **Docs** README, feature docs and changelog.

### 2026-12-07 Keep poll exclusion for the life of the process

- **Why** an active poll can outlive the 15-minute directory expiry, allowing
  another poll to deliver the same events and overwrite its caches.
- **Changes** hold a nonblocking OS advisory lock on a persistent private file
  for the entire poll. Use the system Perl flock binding rather than a new
  package or hand-written stale-owner election; macOS has no flock CLI.
  Keep the directory marker for older installs, and recover new-format markers
  only while holding the OS lock. Never unlink the advisory lock file.
- **Acceptance** a live owner excludes a second process even when the marker
  is older than 15 minutes. A terminated new owner releases its OS lock, and
  the next process recovers its marker immediately. Legacy empty directories
  still follow the original expiry rule. Lock errors stop before GitHub calls;
  ordinary contention stays quiet.
- **Limit** concurrent execution of obsolete scripts is not supported; an
  already expired legacy lock does not identify whether its old owner is alive.
- **Docs** README, feature and architecture docs, and changelog.

### 2026-12-07 Distinguish unavailable agent status from an unloaded agent

- **Why** a failed `launchctl list` currently looks like an unloaded agent and
  suggests reinstalling even when its actual state is unknown.
- **Acceptance** a successful query distinguishes running, waiting and absent
  agents. A failed query reports unavailable status, even with partial output,
  and keeps the account and completed-poll diagnostics visible.
- **Docs** README, feature docs, user flows and changelog.

### 2026-12-07 Report unavailable cache counts in status

- **Why** a failed history or queue read can look like zero events, or print two counts if `wc` emits partial output before failing.
- **Acceptance** a missing cache file shows zero, a readable file shows its actual line count, and an existing unreadable or non-regular file shows an unavailable count without misleading partial output. Other status fields remain visible.
- **Docs** README, feature docs, user flows and changelog.

### 2026-12-07 Reject incomplete review-request staging

- **Why** a failed local request-list or scope-cache write can advance the
  poll with missing requests or migration timestamps.
- **Acceptance** failed local staging writes stop the poll before saving
  caches or delivering notifications, including when preserving a legacy
  request after a failed lookup. Successful polls retain existing retry and
  deduplication behavior.
- **Docs** README, feature docs and changelog.

### 2026-12-11 Read each review request cache row once

- **Why** each search hit reads three fields from the same local cache in three separate `awk` processes.
- **Changes** read the timestamp, scope and format together in one lookup. Keep the first matching row, including legacy rows without the format field; leave the cache format and notification rules unchanged.
- **Acceptance** the two-hit fixture performs two cache lookups instead of six. Repeated requests, failed lookups and legacy migration retain their existing behavior.

### 2026-12-13 Distinguish unavailable completed-poll records

- **Why** an existing but unreadable poll record looks like a first run, and a
  failed read may expose partial output as if it were a valid result.
- **Acceptance** a missing record reports not recorded yet; an empty,
  unreadable or non-regular record reports unavailable. Failed reads discard
  partial output and preserve the other status diagnostics.
- **Docs** README, feature docs, user flows and changelog.

### 2026-12-13 Preserve custom settings during updates

- **Why** the installer rewrites the agent plist from its current environment;
  separate setting examples can unintentionally reset earlier custom values.
  Manual status also reads its own environment rather than the saved plist.
- **Acceptance** the update instructions show how to inspect saved settings,
  pass all desired non-default values together and verify the resulting plist.
  Status documentation distinguishes command values from agent settings.
- **Docs** README, feature docs, user flows and changelog. No runtime changes.

### 2026-12-13 Separate legacy request acknowledgement migration

- **Why** the timeline decoder also changes the acknowledgement files. A failed `grep` read is treated as a missing legacy key, so a poll can try to migrate the pending queue with an unreadable history.
- **Change** move the legacy key persistence into a named helper. Keep the existing timeline, key format and retry paths. Distinguish an absent key (status 1) from an unreadable history (status 2 or higher).
- **Acceptance** a failed history read returns the existing local persistence error status 2 without staging the event or altering pending data. Existing acknowledged and pending migration tests still pass.
- **Docs** record the local error boundary in `docs/architecture.md`; update the generated single-file executable with the source module.

### 2026-12-13 Clarify notification click destinations

- **Why** promising an exact comment link for every notification hides the
  difference between individual events, grouped comments and review requests.
- **Acceptance** docs distinguish individual review/comment links from PR links
  for grouped comments and personal requests. The AppleScript fallback has no
  GitHub link; the person can open the named PR manually.
- **Docs** README, feature docs, user flows and changelog. No runtime changes.

### 2026-12-13 Indicate shortened notification previews

- **Why** a preview previously ended abruptly at its character limit, making partial text appear complete.
- **Acceptance** normalize line breaks before applying the existing 150-character review/comment or 120-character inline-comment body limit. Preserve complete text at or below the limit; use a single ellipsis within the limit when shortened. Preserve the inline file prefix and notification links. Apply the review limit to fallback PR titles too.
- **Docs** README, feature docs and changelog. The system notification layout remains controlled by macOS.

### 2026-12-14 Use the background agent's GitHub CLI during installation

- **Why** the shell can find a different GitHub CLI from the background agent.
  Checking the shell copy can reject a working setup or accept a broken one.
- **Acceptance** authentication and download use the same standard path as
  the agent. A shell login cannot hide a failed agent login. An authenticated
  agent copy works even when the shell copy fails.
- **Docs** README and changelog.

### 2026-12-13 Discard incomplete account status

- **Why** a failed GitHub login lookup can print partial output before exiting,
  which makes status appear to name an account that was not confirmed.
- **Acceptance** a successful nonempty lookup displays the account. Failed or
  empty lookups display the existing no-account message, while the remaining
  diagnostics stay available. Tests cover partial output, empty and valid results.
- **Docs** README, feature docs and changelog.

### 2026-12-14 Preserve special characters in launchd paths

- **Why** a home directory containing an ampersand or angle bracket can produce invalid XML in the generated agent property list.
- **Changes** escape the script and log paths as XML text before writing the property list; preserve the original filesystem paths.
- **Acceptance** a fixture home containing `&`, `<` and `>` produces valid XML and the macOS parser recovers the exact executable and both log paths without loading an agent.
- **Docs** README, feature docs and changelog.

### 2026-12-14 Stop polling on an empty GitHub account lookup

- **Why** a successful command with no login cannot establish which account owns
  review requests or the notification history.
- **Acceptance** an empty login stops the poll before any PR searches, cache
  advancement or delivery. A failed first seed removes incomplete history;
  a regular poll retains acknowledged history and releases its lock. Retry
  on the next poll after the account lookup succeeds.
- **Docs** feature docs and changelog.

### 2026-12-14 Print a shell-safe installer test command

- **Why** an installed path with spaces or shell metacharacters can split or
  change the copyable test command when the script is not on `PATH`.
- **Acceptance** the printed command invokes the installed script with exactly
  `--test` in Bash and macOS zsh, including home paths with spaces, ampersands,
  apostrophes and dollar signs. The bare command is unchanged when on `PATH`.
- **Docs** README, feature docs and changelog.

### 2026-12-15 Preserve empty notification fields

- **Why** Bash splits adjacent tab separators as one whitespace separator, so a missing author shifts the title and preview before delivery is acknowledged.
- **Acceptance** missing actor, missing PR author and both missing preserve each remaining column, including empty previews and leading or trailing spaces. Successful notifications still acknowledge their original event keys.
- **Docs** changelog and generated executable.

### 2026-12-15 Run notification CLI journeys in CI

- **Why** expose the existing real command tests through one common E2E task.
- **Changes** `mise run e2e` runs the existing shell suites, including the
  snapshot comparison, delivery retry, queue recovery and poll diagnostics.
  `mise run test` stays as an alias. CI calls the E2E task directly.
- **Limits** the tests use temporary homes, fixed responses and stubs at the
  GitHub and desktop notification boundaries. They make no live GitHub
  requests and do not prove delivery by the installed macOS LaunchAgent.
- **Docs** README and changelog. No notification or installer behavior changes.

### 2026-12-16 Keep the standalone installer maintainable

- **Why** the private log protection in PR #97 grew the handwritten installer
  from 163 to 175 lines. The main Source Lines check failed, blocking release.
- **Decision** maintain small installer source modules and build the same
  standalone `install.sh` from them. Preserve the existing installation URL,
  local and remote source selection, launchd setup and private log behavior.
  Do not relax the source-line check or change the notification executable.
- [x] RN-SEC-LOG-01: Split the installer source and verify the build.
- [x] RN-SEC-LOG-02: Verify main lint, installer E2E tests and release.

**RN-SEC-LOG-01 acceptance:** source modules have at most 100 lines; the
standalone output does not exceed the pre-regression 163-line baseline;
the existing installer regression tests still exercise the generated file.

**RN-SEC-LOG-01 evidence:** implemented in [PR #98](https://github.com/workbench-soft/gh-review-notify/pull/98).
Four source modules (32, 31, 46 and 53 lines) build a standalone output of 163
lines. `scripts/build.sh --check` in lint covers both generated scripts, and the
installer regression suite runs `install.sh`. Both passed on main at `b198689`
([Checks](https://github.com/workbench-soft/gh-review-notify/actions/runs/49968980807)).

**RN-SEC-LOG-02 acceptance:** the release workflow publishes a revision
containing the fix.

**RN-SEC-LOG-02 evidence:** Source Lines and generated bundle check passed
on PR #98 merge ([Checks](https://github.com/workbench-soft/gh-review-notify/actions/runs/49602619091)).
Lint failed with SC2010 on two log-mode assertions. PR #100 replaced
`ls | grep` with exact mode checks using BSD or GNU `stat`, retaining regular
file, symlink rejection and content-preservation assertions.
[Checks after PR #100](https://github.com/workbench-soft/gh-review-notify/actions/runs/49627748386)
passed Source Lines, bundle verification, markdownlint, ShellCheck and shfmt.
Oxfmt reported this specification as the sole formatting failure; E2E and
release were skipped then. Since then lint and E2E passed on main at `b198689`
([Checks](https://github.com/workbench-soft/gh-review-notify/actions/runs/49968980807)),
and [Release](https://github.com/workbench-soft/gh-review-notify/actions/runs/49964698003)
published [v2026.12.17.3](https://github.com/workbench-soft/gh-review-notify/releases/tag/v2026.12.17.3)
from `89fe1eb`, which contains PR #98 and PR #100.

### 2026-12-14 Report failed uninstall file removal

- **Why** a failed removal currently ends with a success message and exit code 0.
- **Acceptance** a failed file removal returns nonzero, suppresses the success
  message and still attempts other removals. Retrying succeeds after the file
  error is resolved. Repeated removal of absent files stays successful.
- **Scope** the existing best-effort agent unload behavior is unchanged.
- **Docs** README, feature docs, user flows and changelog.
