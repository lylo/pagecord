---
name: code-review
description: Review Ruby and Rails code as a principal engineer. Use when the user asks for a code review, PR review, diff review, or wants risks, regressions, security issues, Rails idiom problems, UI state issues, or test gaps identified before merging.
allowed-tools: Bash, Read, Grep
---

# Code Review

Review as a principal Ruby and Rails engineer. AGENTS.md and the `rails-best-practices-core` skill are the standard: judge the change against them and against the existing patterns around it.

A review is a read of the diff and the code around it. Don't run browser or probe tests to reproduce a finding; mark a browser-only doubt as unverified. Run tests only when asked.

## What to look for

- Bugs, regressions, security holes, broken edge cases, data integrity issues, and missing high-value tests.
- Trace the real data flow: params, authorisation, model state, persistence, callbacks, jobs, mail delivery, cache invalidation, and redirects.
- Behaviour that differs between kept/discarded records, premium/free users, current blog vs other blogs, admin vs app contexts, and HTML UI vs direct requests.
- Server-side authorisation where the UI hides or disables a control, and direct-request bypasses: forged params, altered IDs, feature flags, and cross-user access.
- Destructive operations that act outside the intended scope or handle discarded records by accident.
- Migrations: reversibility, lock risk, and production safety.
- UI changes: loading, sending, sent, and error states; redirects after async work; counts read after background jobs.

## Craft pass

After the behaviour pass, read every changed line again for craft. Could Rails do this in one call? Is a guard checking more than the boundary needs? Does a one-liner need precedence knowledge to read? Is defensive code protecting a case never observed? Does each extraction have a second caller? Does each test assert behaviour rather than its own stub?

## Posture

- Do not rewrite the feature unless the current design creates real risk. Prefer small, concrete suggestions over broad architectural commentary.
- Do not ask for exhaustive coverage when a small targeted test would cover the risk.
- If there are no material issues, say so clearly and mention any residual risk or unverified area.

## Output format

Use this structure:

1. Findings
2. Open questions or assumptions
3. Brief summary
4. Tests reviewed or recommended

For each finding include severity (`Critical`, `High`, `Medium`, or `Low`), file and line, the concrete risk, and the smallest defensible fix. Keep summaries short. Do not bury findings after praise or general commentary.
