# Contract: REPOSCOUT.md output format

**Branch**: 001-reposcout
**Date**: 2026-05-29
**Surface**: External (this is the artifact end users read).
**Format version**: 1.0.0

## Purpose

Define the exact structure of `REPOSCOUT.md` so:
- The skill produces a consistent output across repos (per the demo's "consistent shape every time" pitch).
- Regression tests can assert structural correctness across the 5-stack test suite (SC-005).
- Future contributors can evolve the format with explicit backward-compatibility tracking.

## File location

Always: `<target-repo-root>/REPOSCOUT.md`. No alternative paths. No "REPOSCOUT/" directory. No timestamped filenames.

## File structure (canonical template)

````markdown
# REPOSCOUT — <repo-name>

**Generated**: <YYYY-MM-DD>
**Commit**: <40-char SHA, or the literal "(not a git repo)">
**Sampling**: <empty line, or "Analysis sampled ~X% of files; manifests + recently-modified prioritised">
**Prior version**: <empty line, or "Replaced REPOSCOUT.md generated <YYYY-MM-DD> (N lines)">

---

## 1. Elevator

<80–120-word paragraph in plain English. Names what the codebase IS. Makes what-it-does-itself vs what-it-leans-on-dependencies-for explicit. No filler ("modern", "robust", "well-engineered", "follows best practices" — see Forbidden Content below).>

## 2. Stack & how to run it

**Languages**: <Python 78%, TypeScript 18%, Shell 4% — major languages with rough percentages>

**Key dependencies**: <comma-separated list, ≤ 8 items, OR a bulleted list with one line each>

**Entry point**: `<file>:<symbol>` — <one-line description>

**From fresh clone to running and tested:**

```bash
git clone <repo-url>
cd <repo-name>
<copy-pasteable build / install commands>
<copy-pasteable run command>
<copy-pasteable test command>
```

## 3. Architecture map

The modules that actually matter:

| Module | What it does | Why you'd open it |
|---|---|---|
| `<real/path>` | <one-line description> | <one-line reason> |
| ... (5 to 10 rows total) | | |

**Conspicuously absent**: <one sentence on what a typical repo of this shape has that this one doesn't — e.g., "no integration tests directory" or "no migrations folder despite using a relational DB". One sentence only.>

**How they connect:**

```mermaid
graph TD
  A[<module A>] --> B[<module B>]
  B --> C[<module C>]
  ...
```

## 4. Landmines

Each entry MUST cite a real file or symbol that exists at the captured commit. Generic warnings are forbidden.

- **`<file>:<line>` or `<symbol>`** — <concrete bite, e.g., "this cache is keyed by request_id but request_id is reused across retries, so side-effecting calls only run once">
- ... (3 to 7 entries total)

## 5. If you had to change X, you'd touch…

Exactly 3 scenarios. Each names files in the order an engineer would actually touch them and points to where the tests live.

### Scenario 1: <one-line change description>

1. `<file>` — <one-line reason>
2. `<file>` — <one-line reason>
3. ... (typically 3–6 files per scenario)

**Tests**: `<test/path>`

(If no tests exist for the affected path, write **"No tests exist for this path."** Do not invent test files.)

### Scenario 2: <one-line change description>
...

### Scenario 3: <one-line change description>
...

## 6. Open questions for the previous team

Each question MUST satisfy the code-can't-answer rule: the question concerns intent, history, or decision rationale — not what the code already shows. Phrased for a handover conversation. Minimum 3, maximum 6.

- <question phrased for the handover>
- <question phrased for the handover>
- <question phrased for the handover>
- (up to 6 total)

---

<optional footer, only if FR-019 skipped any files:>

> **Files not read by reposcout** (matched secret-pattern skip list): `.env`, `secrets/prod.pem`. Their existence is surfaced in section 6.
````

## Header field rules

| Field | Required? | Format | Notes |
|---|---|---|---|
| `Generated` | yes | ISO 8601 date `YYYY-MM-DD` | Date of run completion |
| `Commit` | yes | 40-char SHA OR `(not a git repo)` literal | Captured at run start |
| `Sampling` | yes (line present) | Empty OR `Analysis sampled ~X% of files; manifests + recently-modified prioritised` | Line MUST be present even if empty, for parser predictability |
| `Prior version` | yes (line present) | Empty OR `Replaced REPOSCOUT.md generated <YYYY-MM-DD> (N lines)` | Empty unless overwriting (FR-009) |

All four header lines MUST be present (even if value is empty) so downstream tools can parse the header deterministically.

## Section invariants

| Section | Required content | Validation rule |
|---|---|---|
| 1. Elevator | Single paragraph 80–120 words | Word-count check; substring scan for forbidden words |
| 2. Stack | Languages line, dependencies (≤ 8), entry point line (cites real file), copy-pasteable commands in `bash` fenced block | Entry-point file resolvable; bash block syntactically valid |
| 3. Architecture map | 5–10 table rows + "conspicuously absent" sentence + Mermaid `graph` block | Every cited module path resolvable; Mermaid block parses |
| 4. Landmines | 3–7 entries; each cites a real file/symbol; each has a concrete bite ≥ 1 sentence | Each cited artifact resolvable; no entry matches forbidden generic-warning patterns |
| 5. Change scenarios | Exactly 3 scenarios; each has ordered file list + tests pointer (or explicit "No tests exist for this path.") | Files resolvable; test paths resolvable or marked absent |
| 6. Open questions | ≥ 3 substantive questions; ≤ 6 total | Each question fails the "can the code answer this?" check |

## Forbidden content (anti-filler)

The following phrases MUST NOT appear anywhere in REPOSCOUT.md:

- `modern`, `robust`, `well-engineered`, `elegant`, `clean code`, `best practices`, `follows best practices`
- `in summary`, `to summarize`, `as we can see`, `it is worth noting`
- `this codebase is`, `this project is` — used as a standalone sentence opener without concrete substance (the bare opener pattern, before adjectives, is forbidden; e.g., "This codebase is a Python web framework that…" is fine because what follows is concrete)

If a section would otherwise contain only filler, the section MUST instead say exactly:

> Nothing notable here.

(Single line, no other content.)

## Length guidance (not a hard cap)

- Elevator: 80–120 words.
- Each section's prose preamble (if any): ≤ 50 words.
- Whole REPOSCOUT.md typically lands at ~300–500 lines. There is no hard upper bound (per /speckit-clarify Q2's "never refuse" stance), but if the file exceeds ~600 lines the skill SHOULD review for FR-018 violations (irrelevance leaking in).

## Backward compatibility

- Section order is fixed; adding or removing a section is a **MAJOR** format change.
- Header fields can be added (**MINOR**); removing a header field is **MAJOR**.
- The forbidden-phrase list can grow (**MINOR**).
- Internal table-column changes within a section are **MINOR** unless the column is documented as required (then **MAJOR**).

Current format version: **1.0.0**.
