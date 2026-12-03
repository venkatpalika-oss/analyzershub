# Owner gate

A pull request to `main` can merge only when the owner has signed its exact
head commit with the owner's own SSH signing key. Labels, comments, reviews,
GitHub "Verified" badges and the shared GitHub identity used by automation
never authorize a merge.

## How it works

1. The owner reviews the PR head and pushes an annotated, SSH-signed tag
   `owner-authorize/pr-<N>/<head SHA>` whose message is exactly:

       analyzershub-owner-authorization v1
       repository: venkatpalika-oss/analyzershub
       pull-request: <N>
       head: <head SHA>

2. `.github/workflows/owner-gate.yml` runs **from main** (`pull_request_target`,
   a 15-minute schedule, or a manual run on main). One run at a time; every
   run re-checks every open PR to main. It never checks out PR code.
3. `gate.sh` lists all open PRs to main (all pages, or it publishes nothing),
   publishes a new in-progress "Owner gate" check on each head, refuses heads
   shared by more than one PR, runs `verify.sh`, and completes the check.
   Success needs verifier exit code 0 **and** a final `PASS:` line.
4. `verify.sh` fetches only that tag into an empty repository and checks:
   annotated tag, points at the head, exact signed message, and
   `git verify-tag` against `allowed_signers` minus `revoked_keys` (from main).
5. The check is published by the owner's "AnalyzersHub Owner Gate" GitHub App
   (Checks: write only, this repository only). Its private key is only in the
   `owner-gate` environment, restricted to the `main` branch. The ruleset
   requires "Owner gate" **from that App**, so a look-alike check from a PR's
   own workflow does not count.

## Limitations (not absolute fail-closed)

- **Revoking an earlier approval is best effort.** Check runs belong to
  commits and cannot be deleted. An earlier success on a signed commit is
  replaced only when a later run publishes a new check. It stands until the
  next run (up to the schedule interval, longer if GitHub delays or pauses
  schedules), and it stands while the App token, the check API or the PR list
  is unavailable. To revoke with certainty, close the PR.
- **Approval is per commit, not per PR.** Duplicate open PRs on the same head
  are refused, but until the next run an earlier success is visible on both.
- **Relies on GitHub behaviour not testable here:** the newest check run of a
  name from an app decides; `always()` steps run on cancellation; environment
  branch rules apply to `pull_request_target` as the base branch; rulesets can
  pin a required check to one app. Each is an integration test before use.
- **Relies on settings outside this repository's files:** the ruleset (no
  bypass), the environment's branch rule (type Branch, `main`), and the
  automation account having no Administration, Environments or Secrets write
  access. Anyone who can change those can bypass the gate.
- **A signature proves who approved, not how carefully.** Review the whole
  diff, especially `.github/`, before signing.
- Personal accounts have no merge queue, so nothing re-checks at merge time.

## Tests

    bash .github/owner-gate/tests/test-verify.sh   # signature verifier, throwaway keys
    bash .github/owner-gate/tests/test-gate.sh     # gate driver with a simulated GitHub API

`owner-gate-tests.yml` runs both on pull requests that change these files.
