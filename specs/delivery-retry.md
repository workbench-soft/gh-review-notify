# Reliable desktop notification delivery

Audit finding C02: a failed notification helper must not mark an event seen.

- Persist the full pending event payload before calling a notification helper.
- Append seen keys only after the helper exits successfully. This acknowledges the
  helper, not that macOS displayed a banner or that someone read it.
- Keep failures across restarts even when the PR's `updatedAt` is unchanged or the
  original event is outside the next search window. Retry on the next successful check.
- For a grouped notification, acknowledge all included keys together after success.
- Failed delivery exits nonzero, logs a useful reason, and appears in `--status` as pending.
- `--test` exits nonzero when its helper fails and does not print a success claim.
- The first successful run still seeds old events without notifying.
- Queued payloads may contain private PR text. Keep the cache directory private
  and use atomic replacement for the queue.
- A crash between successful delivery and recording its key can repeat a notification.
  Retaining an unconfirmed event takes priority over silently losing it.

`src/*.sh` holds the authored modules. `scripts/build.sh` produces the existing
single-file `gh-review-notify` installer target; lint checks exact generation parity.
Fixture tests never contact GitHub or send a real desktop notification.

## Changes

### 2026-12-06 Protect queue deduplication

- **Why** a queued event may be returned by GitHub again before delivery. Its
  original payload must survive and only one delivery may be attempted.
- **Acceptance** repeated pending and newly fetched keys collapse to one row,
  acknowledged keys stay excluded, the pending payload wins over a fresh copy,
  and acknowledging one event leaves the other events available for retry.
- **Docs** README, feature docs and changelog.

### 2026-12-07 Fail safely when delivery grouping cannot be written

- **Why** a failed temporary grouping write can report success or start partial
  delivery even though the grouping step failed.
- **Acceptance** failed writes to the individual, comment or group files return
  failure before any notification helper runs; the pending payload stays available.
- **Docs** README, feature docs and changelog.

### 2026-12-07 Preserve comments when per-PR grouping fails

- **Why** a failed per-PR row extraction can still trigger a notification with
  missing or stale content and can report a successful poll.
- **Acceptance** if row extraction fails, do not notify or acknowledge that
  group, return failure and retain its queued events. Other successful groups
  may still be acknowledged normally.
- **Docs** README, feature docs and changelog.

### 2026-12-07 Retry failed folded comment summaries

- **Why** a failed sort or author summary pipeline can send an incomplete
  notification and acknowledge all comments despite the local error.
- **Acceptance** if either summary pipeline fails, skip the group, retain its
  pending keys and return failure. Retry successfully on the next poll.
- **Docs** README, feature docs and changelog.

### 2026-12-07 Stop delivery when acknowledgement cannot be saved

- **Why** if a notification succeeds but writing its acknowledgement fails,
  sending more notifications can increase the number that repeat on retry.
- **Acceptance** stop further delivery after the first failed acknowledgement,
  return failure and retain unacknowledged events for retry. A helper failure
  alone still permits delivery of independent events. Cover individual and
  folded notifications in regression tests.
- **Docs** README, feature docs and changelog.

### 2026-12-13 Verify atomic queue replacement failure

- **Why** the final rename may fail after the replacement file is written.
- **Acceptance** a failed rename returns failure and leaves the original pending
  queue unchanged. A retry replaces it with the unacknowledged rows and removes
  the temporary replacement file.
- **Docs** changelog; no user-visible behavior change.
