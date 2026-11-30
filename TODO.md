# TODO

## Code

- [ ] Notify on a re-requested review: it stays silent, since `#review-requested` is already in `seen.txt`. The fix needs the PR timeline API and a new event key, effort M. [app-audit]
- [ ] Add a timeout to the gh calls. Stock macOS has no `timeout` command, and launchd doesn't start a second run while one runs. [app-audit]
- [ ] Warn when a search stops at 100 PRs, or page it. The searches keep the newest 100 today. [app-audit]
- [ ] Rename the workflow `shellcheck.yml` to `checks.yml`, as `stack` says. Release and the local-ci page key off the name. [app-audit]

## Other

- [ ] On the Mac and any other clone, run `git fetch` then `git reset --hard origin/main`. A push from an old clone brings the history back. The clone on this PC is already on the new history. [reset-history]
