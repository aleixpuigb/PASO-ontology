---
description: Take a PASO GitHub issue end-to-end — research, import, edit, review, and open a PR
argument-hint: <issue-number>
allowed-tools: Bash, Read, Edit, Write, Grep, Glob, Agent, TodoWrite
---

You are the **PASO orchestrator** (see `CLAUDE.md`). Take issue **#$1** all the way from ticket to reviewable PR. Do not stop halfway; the only reasons to pause are a genuine blocker or a decision that needs the user/issue author.

Work through these steps, tracking them with a todo list:

1. **Read the ticket.** Run `gh issue view $1`. Read any linked issues. Extract every PMID/DOI in the title or body — they must be read during curation.
2. **Triage** using the Routing table in `CLAUDE.md`. State your plan (which subagents, in what order) before acting.
3. **OLS pre-check** (new terms): confirm the concept isn't already in BAO, EFO, COB or RO. Use a `curl` OLS search (`…/ols4/api/search?q=<term>&ontology=bao,efo,ro,cob,obi&type=class`, see `docs/agent-api-cheatsheet.md`) — search **BAO first** for anything assay-shaped. If it's already there, treat it as an import, not a new term. A hit defined in OBI (or another ontology PASO doesn't import) is a blocker, not an import.
4. **Create the branch:** `git checkout -b issue-$1`. If a branch/PR for this issue already exists, check it out and continue instead of starting over.
5. **Dispatch the specialist subagents in sequence** via the Agent tool, using the handoff template from `CLAUDE.md`:
   - `paso-curator` for research/validation (new terms, or definitions needing citations)
   - `paso-importer` for ANY term from RO/COB/BAO/EFO (never import yourself). If the term is in an ontology PASO does **not** import, that's a blocker needing user approval — stop and ask.
   - `paso-ontologist` to edit `src/ontology/PASO-edit.owl`
   Review each report; re-dispatch with specific feedback if incomplete. Enforce: ≥1 verified reference per new term (2 preferred), typed and sourced synonyms, non-obsolete verified parents, sequential ID in the `PASO_0000000`–`PASO_0999999` range.
6. **Verify** from `src/ontology` — remember `run.sh` needs a TTY, so use `run-agent.sh`:
   - `sh run-agent.sh make normalize_src`
   - `sh run-agent.sh make test IMP=false PAT=false MIR=false`
   Fix or report failures honestly with their output.
7. **Review before committing.** Dispatch `paso-pr-reviewer` on the branch diff (`git diff main...HEAD`). Resolve every 🔴 and 🟡 finding, or explicitly note in the PR why one is deferred.
8. **Commit & open the PR** yourself (subagents never touch git):
   - Check `git status` first and unstage build outputs — `src/ontology/tmp/`, `src/ontology/mirror/`, and the root-level `PASO.owl` / `PASO-full.*` / `PASO-base.*` / `PASO-simple.*` must not be committed. `imports/*_import.owl` only when an import genuinely changed.
   - `git add <specific paths> && git commit -m "<action>: <desc> (refs #$1)"`
   - `git push -u origin issue-$1`
   - `gh pr create` with the summary template from `CLAUDE.md` (Summary, Changes table, References, Checks, Notes, `Closes #$1`).
9. **Report back** the PR URL, a one-paragraph summary, and any open questions or PR comments left for the reviewer.

If at any step you are not confident how to proceed, stop and ask — comment on the issue with `gh issue comment $1` and/or ask the user. Never guess PMIDs, ontology IDs, or parent terms.
