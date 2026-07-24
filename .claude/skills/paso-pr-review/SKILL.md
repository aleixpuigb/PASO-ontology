---
name: paso-pr-review
description: Use when asked to review a pull request or the current branch's changes in the PASO ontology repo. Dispatches a read-only subagent that reviews hierarchy, definitions, reference xrefs, synonym typing, ID-range compliance, ODK import hygiene, obsoletion safety and build-output leakage in PASO-edit.owl, returns a structured report, and can optionally publish it as a PR comment on request.
---

# PASO PR Review

On-demand, **local** PR/branch review for the PASO ontology. It never runs automatically and never posts to GitHub unless the user explicitly asks.

The heavy diff + ontology analysis runs in an isolated, **read-only** subagent (`paso-pr-reviewer`) so it does not clutter the main conversation and cannot accidentally modify or push anything.

> The `/paso-ticket` workflow already dispatches this reviewer as its pre-commit step. Use this skill for a standalone review — an open PR, someone else's branch, or a second look after changes.

## Step 1 — Determine the target

- **Argument given (a PR number):** target that PR. Confirm the repo with `gh repo view --json nameWithOwner -q .nameWithOwner` (expect `aleixpuigb/PASO-ontology`).
- **No argument:** review the **current branch** against `main` (works even with no open PR):
  - confirm the default branch with `git symbolic-ref --quiet refs/remotes/origin/HEAD`, falling back to `main`.
  - target = `git diff main...HEAD`.
- If there is no PR and the branch has no diff vs `main`, tell the user there's nothing to review and stop.

## Step 2 — Dispatch the read-only reviewer

Dispatch the **`paso-pr-reviewer`** subagent (Agent tool, `subagent_type: "paso-pr-reviewer"`). Hand it the concrete target, e.g.:

> Review **PR #42** in repo `aleixpuigb/PASO-ontology`. Get the diff with `gh pr diff 42` and context with `gh pr view 42 --json title,body,files,baseRefName,headRefName`. The edit file is `src/ontology/PASO-edit.owl` (OWL functional syntax). Return your structured report.

or, for a local branch:

> Review the **local branch `issue-42`** against base `main` in `aleixpuigb/PASO-ontology`. Get the diff with `git diff main...HEAD`. The edit file is `src/ontology/PASO-edit.owl` (OWL functional syntax). Return your structured report.

If the review was prompted by a specific concern ("check the obsoletion is safe", "did the import land?"), pass that along — the agent will still run the full checklist but will prioritise it.

The subagent is read-only: it produces a report and returns it — it does not edit, commit, push, or post.

## Step 3 — Relay the report

Show the subagent's returned report to the user (it is already formatted as a markdown review). Add a one-line note that nothing was posted to GitHub and that you can publish it on request.

## Step 4 — Publish only if the user asks

This is an outward-facing action — do it **only** on an explicit request, and confirm the PR number + repo first.

- Write the report to a temp file and post it as a **non-blocking comment**:
  `gh pr comment <N> --repo aleixpuigb/PASO-ontology --body-file <file>`
- Do **not** submit a formal `gh pr review --approve/--request-changes` unless the user explicitly asks — this is a local advisory review and should not pose as the CI gate.
- If there is no PR yet (local-branch review), there is nothing to comment on; tell the user to open the PR first.

## Notes

- Read-only by construction: the reviewer has no Edit/Write tools and is instructed never to push or post. The only GitHub-writing step is Step 4, which lives here in the main thread under explicit user control.
- The reviewer knows PASO's specifics: functional-syntax edit file, the `PASO_0000000`–`PASO_0999999` creator ID range, the four import sources (RO, COB, BAO, EFO), CURIE-based ODK term files, and which paths are build outputs.
- ODK checks it may run go through `src/ontology/run-agent.sh` (not `run.sh`, which requires a TTY). If docker isn't running, the reviewer reports that as a limitation rather than failing.
