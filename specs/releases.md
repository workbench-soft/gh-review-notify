# Releases

## What it does for the person

Each qualifying push to `main` gets a GitHub release in this repo, such as `v2026.10.30.1`. Its notes list the commits since the
release before, so a reader sees what changed without reading the log.

## User flows

1. A PR merges into `main`.
2. Checks reports its result independently.
3. Release tags the current main commit and publishes the release notes.

## How it works

- **`.github/workflows/release.yml`** starts from a qualifying main push or a
  manual run on main. It verifies the source immediately before publication.
- **`.github/scripts/next-version.sh`** picks the tag: the date, then the
  number of the release that day.
- **`.github/scripts/release-notes.sh`** writes the notes from the commits
  since the last tag.

## Limits

- **Notes only** the repo builds no file, so the release carries none.

## Changes

### 2027-01-02 Dependabot checks (DB02)

[Shared CI plan DB02](https://github.com/workbench-soft/ci/blob/main/specs/shared-workflows.md#2027-01-02-dependabot-only-pre-merge-checks-and-recovery).

- [ ] DB02-gh-review-notify: run the existing macOS lint and E2E suite on
  same-repository Dependabot PRs with read-only permissions. The trusted
  callback requires signed metadata, green checks and the exact head. Ordinary
  PRs keep the existing branch-check switch. Dispatch shellcheck and Release
  after merging. State: implementation prepared; hosted validation, a real
  automated merge, main check and release remain to verify.

### 2026-12-17 Publish releases independently of Checks

REL02 in the [workspace rollout](https://github.com/workbench-soft/workspace/blob/main/specs/release-check-independence.md)
moves release dispatch to source pushes and verifies main again before
publication. Existing diagnostics continue separately.

### 2026-10-30 a release after each passing check

- **Why** the repo had checks and shipped no release, so a merge left no
  tagged point to go back to.
- **Changes** the Release workflow and its two scripts come from the
  `repo-ci` templates. `.gitattributes` keeps LF endings on `*.sh`.
- **Steps** this spec, then the workflow and scripts, then the docs.
- **Docs** `README.md`, `CHANGELOG.md` and `docs/features.md`.

### 2026-11-09 Week review

- **Why** the parallel release change pushed the tag before the release, left comments above the wrong steps, a guard script with mode 100644 and agent rules in the docs.
- **Changes** `release.yml` follows the `repo-ci` template, with `gh release create --target`. The pasted "Release build timing" sections go.

### 2026-11-10 Release starts on workflow_run

- **Why** 9b81ccf moved Release from a push run that waited for shellcheck to `workflow_run`, so no job holds a runner while it waits.
- **Docs** the top of this spec and `CHANGELOG.md` describe the `workflow_run` start.
