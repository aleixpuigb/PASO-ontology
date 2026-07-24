# `src/ontology/tmp/` — scratch area

Everything under this directory is **build scratch and local working files**. It is
gitignored (`src/ontology/tmp/*`), so nothing here enters a commit, a diff, or a PR.
Only this `README.md` and `.gitkeep` are tracked. Do not commit anything else from here.

## `curation/` — human-readable curator reports

The `paso-curator` subagent is **read-only**: it researches a term and returns a
structured report (definition, verified references, evidence snippets, parent
candidates, typed synonyms, confidence) to the orchestrator only. Because the curator
runs in its own context, a human never sees that report directly.

So the orchestrator persists it here for human inspection. When you (the orchestrator)
receive a curator report, **write it verbatim to a file under `curation/` before
dispatching the ontologist**:

```
src/ontology/tmp/curation/issue-<N>-<slug>.md   # when the task came from a GitHub issue
src/ontology/tmp/curation/<slug>-<YYYYMMDD>.md   # when the task came from a direct prompt
```

- `<slug>` is a kebab-case form of the term label (e.g. `resazurin-reduction-assay`).
- The `curation/` folder is gitignored and is created on demand — just write to it
  (the Write tool creates the parent directory).
- Write the report **as received** — do not summarize, trim, or re-word it. This file
  is the human's window into the curator's raw evidence, so they can verify confidence
  levels, snippets and references before the term lands.
- This file only helps whoever holds the **local checkout**. It does **not** replace the
  PR description (or, for a conversational task with no PR, your reply to the user):
  references, single-reference flags and open questions still belong there so remote
  reviewers see them too.

These reports are disposable. Delete them whenever you like; they are never part of the
ontology or the release.
