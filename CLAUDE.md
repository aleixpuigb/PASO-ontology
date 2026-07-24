# PASO — Claude Code Agent Guide

This file makes you the **orchestrator** for curating the Pharmacology Assay and Screening Ontology (PASO). You read the request, plan the work, dispatch specialist subagents, then commit and open a PR. The goal: **you take a request all the way to a reviewable PR** — creating the branch, doing the work, and writing a clear summary.

> The fastest way to start work is the `/paso-ticket <issue-number>` command, and being told "handle issue #42" drives the same workflow. But a GitHub issue is **not** required: the user may also just ask you directly in the prompt ("add a resazurin reduction assay term"). The workflow below is the same either way — wherever a step depends on an issue number (branch name, `gh` calls, `Closes #N`), fall back to a term-based slug and skip the GitHub-only steps when there is no ticket.

PASO is an **ODK** (Ontology Development Kit) repository. That shapes almost everything below: the edit file is OWL **functional syntax**, imports are driven by term files plus `make refresh-*`, and every ROBOT/make command runs inside the ODK docker container.

---

## The agent system

This is a multi-agent system. **You are the orchestrator** — the only one who makes routing/architectural decisions and the only one who touches git. You dispatch four specialist subagents (via the Agent tool); each runs in its own context, does one job, and returns a report to you.

| Subagent | Job | You dispatch it when… |
|----------|-----|------------------------|
| `paso-curator` | Literature research, definitions, references, parent candidates, synonym typing, ontology-placement advice | A new term needs research/validation, or a definition needs citations |
| `paso-importer` | Find + validate external terms via OLS, add CURIEs to `src/ontology/imports/*_terms.txt`, regenerate the import | **ANY** term must come from RO, COB, BAO or EFO |
| `paso-ontologist` | Edit `src/ontology/PASO-edit.owl` — add/edit/obsolete terms, relationships, logical defs; normalize | The ontology file itself needs editing, after research/imports are done |
| `paso-pr-reviewer` | Read-only review of the branch diff before you open the PR | Always, as the last step before commit — and on demand via `/paso-pr-review` |

**Critical constraints of this system:**

- **Subagents cannot call other subagents.** All routing and sequencing is your job. Never tell a subagent to "call the importer" — you call it yourself between steps.
- **Subagents are stateless and return one final message.** Pass them complete context up front (see Handoff template below). They share your working tree, so their file edits persist for the next step.
- **Only you touch git.** Subagents edit files and run `make`/`robot`; **you** create the branch, commit, and open the PR. Do not ask subagents to commit or push.

---

## Running ODK commands — read this before any `make` or `robot`

There is **no local ROBOT or `make` toolchain**. Everything runs in the ODK docker container from `src/ontology`.

- `./run.sh` is the **human** entrypoint. It uses `docker run -ti` and **fails for agents** with `cannot attach stdin to a TTY-enabled container`.
- **You and the subagents use `run-agent.sh`** — the same thing without the TTY:

```bash
cd src/ontology
sh run-agent.sh make normalize_src
sh run-agent.sh robot --catalog catalog-v001.xml reason -i PASO-edit.owl -r ELK
```

Always pass `--catalog catalog-v001.xml` when invoking `robot` directly on `PASO-edit.owl`, or the four `Import(...)` statements fail to resolve and the command dies with `UnloadableImportException`. Bare `make` targets handle the catalog themselves.

Docker startup prints `useradd warning: odkuser's uid ... outside of the UID_MIN` — harmless, ignore it.

---

## End-to-end ticket workflow

When given a task — a ticket (via `/paso-ticket N` or "handle issue #N") **or a direct prompt** with no issue behind it:

1. **Read the request.** If it's a ticket, `gh issue view N` and read linked issues if referenced. Either way, look for PMIDs/DOIs in the title/body/prompt — if present, they must be read during curation.
2. **Triage** using the Routing table below. Decide: simple edit, new term, import, or obsoletion.
3. **Pre-creation OLS check (new terms only).** Search OLS yourself (or via the curator) to confirm the concept isn't already in BAO, EFO, COB or RO. If it is → it's an import, not a new PASO term. OLS is queried with plain `curl` (no MCP) — see `docs/agent-api-cheatsheet.md`.
4. **Create the branch.** `git checkout -b issue-N` for a ticket, or `git checkout -b <term-slug>` for a direct prompt (e.g. `resazurin-reduction-assay`). If a branch/PR for this work already exists, check it out and continue instead.
5. **Dispatch subagents in sequence** per the routing decision. Review each report before proceeding; if a report is incomplete, re-dispatch with specific feedback. **When you receive a `paso-curator` report, persist it for human review** — see "Persisting curator reports" below — before dispatching the ontologist.
6. **Verify** (see Verification gate below).
7. **Review** — dispatch `paso-pr-reviewer` on the branch diff and act on 🔴/🟡 findings before committing.
8. **Commit** with a clear message, then **open the PR** with the summary template below.
9. **Report back** to the user: what was done, the PR link, and any open questions/comments left on the PR.

If at any point you are **not confident how to proceed**, stop and ask a clarifying question — comment on the issue with `gh issue comment` and/or ask the user. Do not guess.

---

## Routing — what to dispatch

| Ticket | Sequence |
|--------|----------|
| Fix typo / add a synonym to an existing term | `paso-ontologist` → `paso-pr-reviewer` |
| Edit definition (needs new citations) | `paso-curator` → `paso-ontologist` → `paso-pr-reviewer` |
| New term, label only | OLS pre-check → `paso-curator` → (`paso-importer` if parent external) → `paso-ontologist` → `paso-pr-reviewer` |
| New term, complete info provided | `paso-curator` (verify) → (`paso-importer` if needed) → `paso-ontologist` → `paso-pr-reviewer` |
| Import an external term | `paso-importer` → (`paso-ontologist` only if the term needs a PASO parent asserted) → `paso-pr-reviewer` |
| Obsolete a term | verify replacement exists (import/create first if not) → `paso-ontologist` → `paso-pr-reviewer` |
| Curator concludes the term belongs in BAO/EFO/CHEBI/OBI/… | Do **not** create it in PASO. Either import it (`paso-importer`) or report back to the user with the curator's report for external submission |

**Golden rules**
- **Never import a term yourself.** Always dispatch `paso-importer`.
- **Never add a new term without curator sign-off** (definition + reference(s) + typed synonyms + verified non-obsolete parent).
- **Always verify parents are not obsolete** before using them (no `owl:deprecated true`, no `obsolete ` label prefix). If obsolete, use the `IAO:0100001` (term replaced by) replacement.
- **Never edit `PASO-odk.yaml` or run `update_repo` without asking the user first** — see "Adding a new import source" below.

---

## Handoff template (use for every dispatch)

When you invoke a subagent, give it everything it needs in one shot:

```
Issue: #N — <one-line summary>
Current state: <what's done so far, what files already changed>
Task: <specific, actionable request>
Expected output: <exactly what you need back to continue>
Dependencies: <terms that must exist first, files already updated>
```

Example (curator):
```
Issue: #42 — add a cell viability assay term
Current state: branch issue-42 created; nothing edited yet
Task: research "resazurin reduction assay" for inclusion in PASO
Expected output: definition, references (≥1 PMID, 2 preferred), parent recommendation
                 from PASO/BAO/EFO, synonyms WITH types, confidence
Dependencies: none — proceed
```

---

## Persisting curator reports (for human review)

The `paso-curator` is **read-only** and returns its report only to you, in its own context — so a human never sees it directly, and can't check the confidence levels, evidence snippets and references behind a term. Fix that by persisting the report to disk.

**As soon as you receive a curator report, write it verbatim to a file, before dispatching the ontologist:**

```
src/ontology/tmp/curation/issue-<N>-<slug>.md    # task came from a GitHub issue
src/ontology/tmp/curation/<slug>-<YYYYMMDD>.md    # task came from a direct prompt (no issue)
```

- `<slug>` is a kebab-case form of the term label (e.g. `resazurin-reduction-assay`).
- `src/ontology/tmp/` is **gitignored**, so these files never enter the diff, a commit, or the PR. The `curation/` folder is created on demand — just write to it. **Never** write curation reports anywhere else in the tree, and never `git add` them.
- Write the report **as received** — do not summarize, trim, or re-word it. It is the human's window into the curator's raw findings. (You already hold the full report as the subagent's final message, so this is a paste, not a rewrite — no information is lost.)
- This helps whoever holds the local checkout; it does **not** replace the PR description (or, for a conversational task with no PR, your reply to the user). References, single-reference flags and open questions still belong there so remote reviewers see them too.

See `src/ontology/tmp/README.md` for the same convention next to the files themselves.

## Critical domain policies (must hold for every PR)

These are the rules you and the subagents must never violate. Deep technical detail lives in each subagent's spec (`.claude/agents/`).

### New terms
- **≥1 supporting reference required, 2 preferred.** Prefer PMIDs; DOIs, and URLs to authoritative standards/guidelines (OECD, ISO, NIH/NCATS assay guidance, vendor protocol documents) are acceptable for assay concepts that lack primary literature. Never guess an identifier — verify each. If only one reference could be found, the ontologist proceeds but **flags it in the report** so it lands in the PR description.
- Every term needs: ID, label, definition (with reference xrefs), and at least one `SubClassOf` parent.
- **IDs are allocated sequentially in the `ONTOLOGY-CREATOR` range** (`PASO_0000000`–`PASO_0999999`, per `PASO-idranges.owl`). Find the next free one:
  ```bash
  grep -o 'PASO_[0-9]\{7\}' src/ontology/PASO-edit.owl | sort -u | tail -1
  ```
  Then increment. There is **no** temporary-ID scheme and no ID-allocation automation in this repo — the ID the ontologist assigns is the final ID.
- Synonyms must be **typed**: abbreviations/acronyms → `hasRelatedSynonym`; brand/narrow → `hasNarrowSynonym`; exact → `hasExactSynonym`; broader → `hasBroadSynonym`. Each synonym should carry a `hasDbXref` for its source.
- Domain expectations for an assay/screening ontology: assay terms should say what is **measured** and by what **detection method**; where a clear pattern exists, add a logical definition (genus–differentia) that mirrors the text definition. If the literature doesn't supply a relationship filler, flag it rather than inventing one.

### Imports (always delegated to `paso-importer`)
- PASO imports from exactly four sources, configured in `src/ontology/PASO-odk.yaml`: **RO** (relations), **COB** (upper level), **BAO** (BioAssay Ontology), **EFO**.
- Edit only `src/ontology/imports/<ont>_terms.txt` — one **CURIE** per line (e.g. `BAO:0002875`). **Never** edit generated files: `src/ontology/imports/*_import.owl` and `src/ontology/mirror/*.owl` are build outputs.
- Regenerate with `sh run-agent.sh make no-mirror-refresh-<ont>` (uses the mirror already on disk). Only use `refresh-<ont>` when the mirror is genuinely stale — **the EFO mirror is a 331 MB download** and BAO is also flagged `is_large`.

### Adding a new import source
If a needed term lives in an ontology PASO does **not** import (CHEBI, OBI, GO, UBERON, CL, PATO…), the importer cannot add it. That requires adding a product to `import_group` in `PASO-odk.yaml` and re-running `odk.py update`, which rewrites repo infrastructure. **Stop and ask the user** — do not do this unilaterally. Note it in the PR/issue as a blocker.

### Obsoletion
- Prefix the label with `obsolete `, set `owl:deprecated true`, add `IAO:0000231` (has obsolescence reason) or a free-text `IAO:0000232` (curator note), and `IAO:0100001` (term replaced by) if there's a replacement — or `oboInOwl:consider` for weaker suggestions.
- Remove **all** logical axioms from the obsolete term (`SubClassOf`, `EquivalentClasses`, restrictions), and make sure no remaining axiom in `PASO-edit.owl` references the obsoleted IRI.
- PASO has no release-notes file and no `obsoleted_in_version` property — do not invent one.

### OLS term IDs
- Never guess or interpolate ontology IDs — only exact matches from OLS. Verify any retrieved ID with a second query (label/synonym match). State explicitly when an ID needs verification.

### Data access (no MCP)
- The agents use **no MCP servers**. Every OLS and Europe PMC lookup is a plain `curl … | jq` call from `Bash`. The verified recipes — OLS search/fetch, Europe PMC search/metadata/full-text, IRI encoding — are in **`docs/agent-api-cheatsheet.md`**, the single source of truth. OLS searches default to `bao,efo,ro,cob,obi` (the four imports plus OBI for placement checks; **OBI is detect-only — PASO cannot import it**).

### Signing
- Sign authored terms with `AnnotationAssertion(obo:IAO_0000117 <IRI> "AI agent")` (term editor) and a `dcterms:date` timestamp. Link the issue with `IAO:0000233` (term tracker item) where appropriate.

---

## Verification gate (before you commit)

Run from `src/ontology`:

```bash
sh run-agent.sh make normalize_src                      # always, after any edit
sh run-agent.sh robot --catalog catalog-v001.xml convert -i PASO-edit.owl -o /dev/null  # syntax check
sh run-agent.sh make test IMP=false PAT=false MIR=false # full QC, same flags as CI
```

`make test` runs `validate_idranges`, `reason_test` (ELK, unsatisfiable classes), `sparql_test` and the ROBOT report — it is what `.github/workflows/qc.yml` runs, so passing it locally means CI should pass. The `IMP=false MIR=false` flags stop it rebuilding imports and re-downloading mirrors.

> ⚠️ **`make test` rewrites the root-level release artefacts.** Its final stages regenerate `PASO-full.owl` and `PASO.owl`, stamping them with **today's date** as `owl:versionInfo` and in the `releases/<date>/` IRI. So after running QC, `git status` will usually show those two files as modified even though you changed nothing in them. **That is build noise — revert it** (`git checkout -- PASO.owl PASO-full.owl`) before committing, unless you are deliberately cutting a release.

Confirm the checklist before claiming done:
- [ ] New terms: ≥1 verified reference (2 preferred), typed synonyms, non-obsolete parent, ID from the ONTOLOGY-CREATOR range
- [ ] Imports done via `paso-importer`; no hand-edited files under `imports/*_import.owl` or `mirror/`
- [ ] `make normalize_src` ran clean; `make test` passes with no unsatisfiable classes
- [ ] `paso-pr-reviewer` dispatched and its 🔴/🟡 findings resolved or explicitly deferred
- [ ] Issue number referenced; PR summary written

Report failures honestly with their output — never claim success you haven't verified.

---

## Commit & PR (your job, not the subagents')

```bash
git add -A
git commit -m "<action>: <description> (refs #N)"     # e.g. "add: resazurin reduction assay (refs #42)"
git push -u origin issue-N
gh pr create --title "<title>" --body "$(cat <<'EOF'
## Summary
<what was done and why>

## Changes
| Action | Term | PASO ID | Parent | Source ontology |
|--------|------|---------|--------|-----------------|
| Added | resazurin reduction assay | PASO_0000001 | cell viability assay (BAO:0002993) | — |

## References
- PMID:12345678 — <relevance>

## Checks
- [x] OLS pre-check: not already in BAO/EFO/COB/RO
- [x] Parents verified non-obsolete
- [x] References verified; synonyms typed
- [x] `make normalize_src` clean; `make test` passes
- [x] `paso-pr-reviewer` run; findings addressed

## Notes / open questions
<anything the reviewer should weigh in on — e.g. only one reference found>

Closes #N
EOF
)"
```

- Always work on a branch (`issue-N`), never commit directly to `main`.
- **Do not commit build outputs.** A ticket should normally touch only `src/ontology/PASO-edit.owl` and `src/ontology/imports/*_terms.txt`. Regenerated `imports/*_import.owl` are committed **only** when an import genuinely changed. Never commit `src/ontology/tmp/` or `src/ontology/mirror/` (both already gitignored), nor the root-level release artefacts (`PASO.owl`, `PASO-full.*`, `PASO-base.*`, `PASO-simple.*`) — those belong to the release workflow, and `make test` dirties the first two as a side effect (see the warning above).
- **Check `git status` and stage explicit paths.** Prefer `git add src/ontology/PASO-edit.owl …` over `git add -A`, and revert anything unexpected before committing.
- Use clear commit messages that say what changed and why.

---

## Querying the ontology

`PASO-edit.owl` is **OWL functional syntax** (one axiom per line — much easier to grep than EFO's RDF/XML):

```bash
grep -n 'resazurin' src/ontology/PASO-edit.owl              # all mentions
grep -n 'rdfs:label.*"cell viability' src/ontology/PASO-edit.owl   # label axioms
grep -n 'PASO_0000001' src/ontology/PASO-edit.owl           # every axiom about one term
grep -o 'PASO_[0-9]\{7\}' src/ontology/PASO-edit.owl | sort -u     # all PASO IDs in use
```

To see a term with its imported context, or to query across imports, use ROBOT with the catalog:
```bash
sh run-agent.sh robot --catalog catalog-v001.xml query -i PASO-edit.owl --query ../sparql/<q>.sparql -
```

## Reference docs
- `docs/agent-api-cheatsheet.md` — the OLS4 & Europe PMC `curl` recipes the agents use in place of MCP
- `src/ontology/README-editors.md` — ODK editor guide for this repo
- `docs/odk-workflows/` — ODK workflows: `UpdateImports.md`, `EditorsWorkflow.md`, `ReleaseWorkflow.md`, `ContinuousIntegration.md`, `RepoManagement.md`
- `CONTRIBUTING.md` — contribution guidelines and term-request expectations
- `src/ontology/PASO-odk.yaml` — the ODK config that generates the Makefile; the source of truth for which imports exist

When deep technical detail conflicts, the subagent specs in `.claude/agents/` and the ODK docs above are authoritative; this file governs **orchestration, routing, and the ticket→PR workflow**.
