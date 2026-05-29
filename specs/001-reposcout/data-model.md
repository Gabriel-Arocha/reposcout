# Data Model: reposcout

**Branch**: 001-reposcout
**Date**: 2026-05-29
**Source**: Extracted from `spec.md` Key Entities section, expanded with relationships and lifecycle.

## Entities

### Target Repository

The code repository the user has pointed reposcout at.

| Attribute | Type | Required | Notes |
|---|---|---|---|
| `root_path` | string (absolute filesystem path) | yes | The directory the skill was invoked against |
| `git_remote_url` | string \| null | no | From `git remote get-url origin`; null if not a git repo |
| `commit_sha` | string (40-char) \| null | no | From `git rev-parse HEAD` at run start; null if not a git repo |
| `current_branch` | string \| null | no | From `git branch --show-current`; null if detached HEAD or no git |
| `branching_model_hint` | enum {gitflow, trunk-based, release-train, feature-branch, unknown} | yes | Observed, never prescribed (Principle V) |
| `detected_languages` | list<{name: string, percent: float, line_count: int}> | yes | All languages with ≥ 1% share |
| `detected_manifests` | list<string> | yes | Relative paths to all recognised manifest files |
| `sub_projects` | list<{path: string, name: string, last_modified: ISO8601}> | yes; may be empty | Detected sub-projects in a monorepo; empty list for single-project repos |
| `total_files` | int | yes | Excludes skip-list files from FR-019 |
| `total_loc` | int | yes | Approximate; computed by inventory.sh |
| `sampled` | bool | yes | True iff sampling triggered per FR-012 |
| `sampling_rate` | float \| null | yes | null when sampled=false; percentage 0–100 when sampled=true |
| `skipped_secret_files` | list<string> | yes; may be empty | Relative paths to files matching FR-019 patterns; contents NEVER read |

**Relationships**: produces six Passes; produces zero-or-one REPOSCOUT.md per run; surfaces ≥ 3 Open Questions; surfaces 3–7 Landmines.

### Pass

One of the six narrated analysis stages.

| Attribute | Type | Required | Notes |
|---|---|---|---|
| `index` | int (1–6) | yes | 1=inventory, 2=map, 3=hunt, 4=trace, 5=question, 6=write |
| `verb` | enum {inventory, map, hunt, trace, question, write} | yes | Fixed verbs per FR-001 |
| `announced_at` | timestamp | yes | When "Pass N/6: <verb>..." was emitted to the user |
| `state` | enum {pending, running, completed, interrupted} | yes | State machine |
| `outputs` | varies by pass | yes | Pass 1 → inventory facts; Pass 2 → module shortlist; Pass 3 → landmines; Pass 4 → change scenarios; Pass 5 → open questions; Pass 6 → REPOSCOUT.md text |

**State transitions**: `pending` → `running` → (`completed` | `interrupted`). An interrupted pass stops the skill cleanly without writing REPOSCOUT.md.

### REPOSCOUT.md

The single output briefing file. There is at most one of these on disk in any given target repository at any time.

| Attribute | Type | Required | Notes |
|---|---|---|---|
| `header.run_date` | ISO 8601 date | yes | Run completion date |
| `header.repo_name` | string | yes | From git remote (last path segment) or directory name |
| `header.commit_sha` | string (40-char) \| null | yes | null literal "(not a git repo)" rendered if no git |
| `header.sampling_rate` | float \| null | yes | null if no sampling occurred |
| `header.replacement_note` | string \| null | yes | Single-line note iff overwriting a prior REPOSCOUT.md (FR-009) |
| `sections` | ordered list<Section> (length=6) | yes | Exactly six sections in fixed order per FR-005 |

**Sections (fixed order)**:
1. **Elevator** — 80–120 words, plain-English purpose, with what-it-does-itself vs what-it-leans-on explicit.
2. **Stack & how to run it** — languages with rough percent split, key dependencies (≤ 8), entry-point file:symbol, copy-pasteable commands from fresh clone → run → test.
3. **Architecture map** — 5–10-row module table + "conspicuously absent" sentence + Mermaid `graph` block.
4. **Landmines** — 3–7 entries, each cites a real file or symbol + concrete bite (no generic warnings).
5. **If you had to change X, you'd touch…** — exactly 3 scenarios, each with ordered file list + tests pointer (or explicit "no tests exist").
6. **Open questions for the previous team** — ≥ 3 substantive (code-can't-answer rule) questions; ≤ 6 total.

**Format contract**: see `contracts/reposcout-md-format.md`.

### Open Question

An individual entry in section 6 of REPOSCOUT.md.

| Attribute | Type | Required | Notes |
|---|---|---|---|
| `text` | string | yes | The question, phrased for a handover conversation |
| `category` | enum {intent, history, convention, decision_rationale, unknown_unknown} | yes | Why the code can't answer it |
| `associated_artifacts` | list<string> | no | Optional file paths or symbols the question concerns |

**Invariant**: every Open Question MUST pass the code-can't-answer rule (FR-006). Questions whose answer is visible in the code are rejected at Pass 5 and re-generated. Questions associated with skipped secret files (FR-019) are valid even though the artifacts are present on disk — the code-can't-answer rule applies to *intent*, not file existence.

### Landmine

An individual entry in section 4 of REPOSCOUT.md.

| Attribute | Type | Required | Notes |
|---|---|---|---|
| `cited_artifact` | string | yes | File path (e.g., `src/worker.py:142`) or symbol name (e.g., `class Cache`) that exists in the repo |
| `bite` | string | yes | Concrete description of how the landmine hurts a newcomer in week one |
| `category` | enum {silent_caching, ordering_dep, env_dep, magic_global, perf_trap, hidden_invariant, other} | yes | Internal classification (not rendered to REPOSCOUT.md) |

**Invariant**: every Landmine's `cited_artifact` MUST resolve to a real artifact in the repo at the commit captured in the REPOSCOUT.md header (FR-004). Generic warnings ("tests are flaky", "code could be cleaner") are rejected at Pass 3.

## Relationships

```mermaid
graph LR
  TR[Target Repository] -->|runs| P[Pass × 6]
  TR -->|produces| RM[REPOSCOUT.md]
  RM -->|contains| OQ["Open Question × ≥3"]
  RM -->|contains| LM["Landmine × 3–7"]
  RM -->|references| FILE[Files in Target Repository]
  P -->|writes to| RM
```

## State Machines

### Pass lifecycle

```text
[pending] --(announce "Pass N/6: <verb>")--> [running] --(complete)--> [completed]
                                                  \--(user interrupts)--> [interrupted]
```

An interrupted pass does not contribute partial output to REPOSCOUT.md. If the user interrupts a pass that is *before* Pass 6, REPOSCOUT.md is not written at all.

### REPOSCOUT.md write lifecycle

```text
[absent] --(first successful run)--> [present_v1]
[present_vN] --(re-run; prepend replacement note per FR-009)--> [present_vN+1]
```

There is no in-place edit. Every successful run produces a complete new file.

## Validation Rules (summary from spec FRs)

- **FR-002**: exactly one file written per run, at the repo root.
- **FR-004 / SC-002**: every cited reference must resolve at the captured SHA.
- **FR-005**: six sections, fixed order.
- **FR-006**: ≥ 3 substantive Open Questions (code-can't-answer rule).
- **FR-009**: on overwrite, prepend a single-line replacement note with prior-version date + line count.
- **FR-014**: no filler language; "Nothing notable here." replacement for empty sections.
- **FR-018**: only material modules / files / behaviours; aggressive irrelevance filter.
- **FR-019**: secret-pattern files never read.
