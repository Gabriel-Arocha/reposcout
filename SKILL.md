---
name: reposcout
description: "Scout an unfamiliar code repository on the user's machine and write a single REPOSCOUT.md briefing to its root. Use when the user says any of: scout this repo, scout this codebase, scout the repo, what does this repo do, what does this codebase do, help me understand this repo, help me understand this codebase, I just inherited this repo, I inherited this codebase, give me a tour of this code, give me a repo tour, onboard me to this repo, orient me to this codebase, brief me on this repo. The skill runs in six narrated passes (inventory, map, hunt, trace, question, write), reads the codebase read-only, and writes exactly ONE file — REPOSCOUT.md — at the analysed repository's root. It never modifies the target repository. The briefing has six fixed sections: Elevator, Stack & how to run it, Architecture map, Landmines, If you had to change X you'd touch, Open questions for the previous team."
argument-hint: "Absolute path to the repository (defaults to current working directory)"
compatibility: "Claude Code with the standard tool surface (Read, Glob, Grep, Bash, Write)"
metadata:
  author: "Gabriel Arocha"
  source: "https://github.com/garocha/reposcout"
user-invocable: true
disable-model-invocation: false
---

# reposcout — Repository briefing skill

You are about to scout an unfamiliar code repository and produce a single briefing file. Read this file in full before you do anything. Then execute the six passes below in order, announcing each one to the user before you begin it.

## Hard rules (constitution)

These bind every step that follows. Violation = failed run.

1. **Read-only.** You write exactly one file: `REPOSCOUT.md` at the target repo's root. You do NOT modify, delete, or rename any other file in the target. You do NOT run git commands that change the target's state (see the forbidden git list below).
2. **Cite real files.** Every path, module name, or symbol you put in REPOSCOUT.md must resolve on disk at the captured commit. If you can't verify it, don't include it.
3. **Surface uncertainty.** The Open Questions section is the guardrail. Anything the code itself cannot answer (intent, history, decision rationale) goes there. ≥ 3 substantive Open Questions per run, or the run is a failure.
4. **Six visible passes.** Announce each pass before you start it, in the form `Pass N/6: <verb>...`. Silent multi-step generation is forbidden.
5. **Respect git history and branching.** Report what you observe; never suggest the repo adopt a different convention.
6. **No filler.** Phrases like "modern", "robust", "well-engineered", "follows best practices", "in summary" are forbidden anywhere in REPOSCOUT.md. If a section would only contain filler, replace its body with the literal line `Nothing notable here.`

## Setup: locate the helper and the target

### Find `inventory.sh`

It lives alongside this `SKILL.md` in the reposcout skill folder. Standard install path:

- macOS / Linux: `~/.claude/skills/reposcout/inventory.sh`
- Windows (Git Bash): `~/.claude/skills/reposcout/inventory.sh` (the tilde expands correctly in Git Bash)

If you don't find it there, use Glob to search for `**/.claude/skills/reposcout/inventory.sh` in the user's home directory. If still missing, fall back to direct Read/Glob/Grep enumeration during Pass 1 and note the degraded mode in your announcement.

### Identify the target repository

- If the user explicitly named a directory in their prompt, use that.
- Otherwise, use the current working directory.
- Convert the chosen path to an absolute path before passing it to `inventory.sh`.

Then announce, on one line: `Scouting <absolute-path>.`

## Pass 1 / 6: inventory

**Announce:** `Pass 1/6: taking inventory...`

There are two paths to choose from. Both are first-class — the skill is designed to work either way. Pick based on the host environment.

### Path A — direct enumeration (preferred default)

Use Claude Code's own tools to enumerate the repository structure. This is fast, gives you fine-grained control, and is the path the rest of the skill is designed around. Use these tools in roughly this order:

- `Glob` on the target root for `*` (top-level files) and `**/{package.json,pyproject.toml,Cargo.toml,go.mod,pom.xml,build.gradle,*.csproj,Gemfile,composer.json,Package.swift,pubspec.yaml}` (manifests).
- `Bash` for `git -C <target> rev-parse HEAD` (commit SHA), `git -C <target> branch --show-current` (branch), `git -C <target> remote get-url origin` (remote), `git -C <target> log --name-only --pretty=format: -n 30 | awk 'NF' | awk '!seen[$0]++' | head -20` (recent files).
- `Glob` for source files by extension to identify the dominant language(s): `**/*.py`, `**/*.ts`, `**/*.go`, `**/*.rs`, `**/*.java`, etc.
- `Glob` for the FR-019 secret-skip list: `.env` (exact, NOT `.env.example`), `**/secrets/*`, `**/secret/*`, `**/*.pem`, `**/*.key`, `**/credentials.*`, `**/service-account*.json`, `id_rsa`, `id_ed25519`. Record matching paths; do NOT Read them.
- `Bash` for `grep -rE '\b(TODO|FIXME)\b' --include='*.py' --include='*.ts' --include='*.go' --include='*.rs' --include='*.java' --include='*.cs' <target> | wc -l` to get a TODO/FIXME tally (optional, useful for landmines).

You now have the same facts the helper would have given you. Proceed to Pass 2.

### Path B — `inventory.sh` (optional fast path on Linux / macOS / fast shells)

If you're running where Bash fork overhead is low (native Linux, macOS, WSL), the helper script may be faster than direct enumeration on repos with thousands of files:

```bash
bash ~/.claude/skills/reposcout/inventory.sh <target-absolute-path>
```

**Time-box this call.** If it hasn't returned within ~20 seconds, kill it and use Path A instead. On Git Bash on Windows the helper is slow because of per-file fork overhead; on those hosts, just use Path A from the start.

The script emits a single JSON document on stdout describing the repository. If you got a valid JSON back, parse it and use the fields the same way you would have gathered them in Path A.

### Handle errors strictly (Path B only)

If you used `inventory.sh` (Path B):
- Exit 2 (`target path does not exist`): announce the message to the user and STOP. Do NOT write REPOSCOUT.md.
- Exit 3 (`not readable`): announce and STOP.
- Exit 5 (`not a directory`): announce and STOP.
- Exit 64 (usage): you forgot the argument; correct and retry once.
- Exit 124 or no return within ~20 seconds: kill and switch to Path A.

If you used Path A: do the same path-validity checks yourself before Pass 2. `Bash: [ -d "$target" ] && [ -r "$target" ]` is enough. If the target is missing or unreadable, announce and STOP.

### Guard: non-code repository (User Story 3 / FR-008)

After enumerating (either path), if ALL of the following hold, the target is not a code repository:
- Total recognised source files is 0 or 1, AND
- No project manifest was found (no `package.json`, `pyproject.toml`, `Cargo.toml`, `go.mod`, `pom.xml`, `build.gradle`, `*.csproj`, `Gemfile`, etc.), AND
- No recognised language was detected at >= 1% share,

then this is not a code repository. Announce verbatim:

> "This directory does not appear to be a code repository — no recognised manifest files (e.g., package.json, pyproject.toml, Cargo.toml, go.mod, pom.xml) and no source code files were found. reposcout cannot produce a useful briefing on it. Stopping without writing REPOSCOUT.md."

Then STOP. Do not proceed to Pass 2.

Weaker variant: if `total_files > 10` AND `languages` is empty (binary-heavy / assets-only), announce a similarly honest refusal and STOP.

### Otherwise, retain these facts for later passes

- `languages` — feeds the Stack section.
- `manifests` — feeds the Stack section AND helps identify project shape.
- `entry_point_candidates` — Pass 2 will choose from these.
- `sub_projects` — if non-empty, this is a monorepo. Focus on the most-recently-modified sub-project; surface the others in the Elevator and Open Questions.
- `git.commit_sha`, `git.is_git_repo`, `git.current_branch`, `git.branching_model_hint` — for the REPOSCOUT.md header. If `is_git_repo` is false, the header records `(not a git repo)` instead of a SHA.
- `git.recent_files` — high-signal hint for where active work concentrates.
- `skipped_secret_files` — Pass 5 will auto-generate candidate Open Questions from these.
- `sampled`, `sampling_rate` — if `sampled=true`, state the fidelity in the Elevator section (e.g., "Analysis sampled ~12% of files").
- `todo_count`, `fixme_count` — feed Pass 3 (landmines) and Pass 5 (questions).

If `inventory.sh` is missing or returns malformed JSON, fall back to direct enumeration via Glob/Read/Grep for this pass only. Tell the user you're in degraded mode and continue.

## Pass 2 / 6: map

**Announce:** `Pass 2/6: mapping the architecture...`

Identify the **5 to 10 modules that materially matter** to an engineer in week one. Sources:

- `manifests` paths from Pass 1 → project roots that organise the codebase.
- `entry_point_candidates` → starting points.
- `git.recent_files` → where work is concentrated lately (strong signal for what's actively maintained).
- Direct Glob on top-level structure (`*`, `src/*`, `lib/*`, `packages/*`, `apps/*`, `cmd/*`).

For each module, capture:
- **Module path** — must be a real path. You will re-verify this in Pass 6.
- **What it does** — one concrete line. Read the module's manifest or top-level files if needed.
- **Why you'd open it** — one line, from a new engineer's perspective.

### Forbidden in module entries

- Generic categories like `utils/`, `helpers/`, `common/`, `shared/` — UNLESS, after reading them, they really are load-bearing in this codebase. Most utils dirs are noise; some carry the entire domain model. Read before judging.
- Modules you haven't actually opened. If you list `src/auth/`, you must have Read at least one file under it.

### Also note: "Conspicuously absent"

One sentence on what a typical repo of this shape has that this one doesn't. Be specific.

Good: "No integration tests directory despite a database layer." / "No CI configuration in `.github/`, despite multiple GitHub-flavoured PR templates."

Bad: "Tests could be better organised." (Generic.)

If genuinely nothing strikes you as conspicuously absent, write `Nothing conspicuous.` exactly.

### Mermaid diagram

Sketch a `graph TD` of how the modules connect. Use directed edges. Label edges if the relationship needs explaining (e.g., `A -->|publishes events to| B`).

For polyglot repos, represent the language boundary as a labelled edge:
```
PythonBackend -->|HTTP /api/v1| TSFrontend
```

## Pass 3 / 6: hunt

**Announce:** `Pass 3/6: hunting for landmines...`

Find **3 to 7 landmines** — specific things that will quietly hurt a newcomer in week one. Every landmine MUST cite a real file (preferably with `:line`) or named symbol that exists at the captured commit.

To find them, read code from the modules in Pass 2. Targeted Grep patterns that often surface landmines:

- `cache`, `Cache`, `lru_cache`, `memoize` — silent caching that surprises during retries
- `singleton`, `getInstance`, `global`, `module._` — hidden global state
- `time.sleep(`, `setTimeout(`, `retry` — timing dependencies
- `# HACK`, `# XXX`, `# FIXME`, `# TODO: remove` — author-flagged hazards
- `eval(`, `exec(`, `getattr(.*str` — dynamic dispatch surprises
- `monkey`, `patch`, `unstable`, `experimental` — non-obvious patches
- ordering-dependent initialization (e.g., `__init__` files with side effects)
- environment-dependent paths (`/tmp`, `/var`, hardcoded ports)

### What a landmine entry must look like

`**`<file>:<line>`** or **`<symbol>`** — <concrete bite>.`

Examples (good):
- `**src/worker.py:142 (Cache.get)** — keyed by request_id, but request_id is reused across retries; side-effecting calls only run once per logical retry batch, not per HTTP retry.`
- `**lib/db/conn.py (_pool)** — module-level pool created at import time using settings from os.environ; tests that mutate environment after import don't see the new values.`

### Forbidden landmines (anti-generic, FR-014)

- "Tests are flaky." / "Documentation is sparse." / "Code could be cleaner."
- "Some dependencies are old." / "There's technical debt."
- Anything that could apply to any codebase.
- Any "landmine" without a file-or-symbol citation.

### If you find fewer than 3 concrete landmines

That is acceptable. Write `Nothing notable here.` rather than padding. A short, honest Landmines section is better than a generic-warnings section.

## Pass 4 / 6: trace

**Announce:** `Pass 4/6: tracing change scenarios...`

Construct **exactly 3 realistic change scenarios** grounded in this repo's actual surface area. The three scenarios MUST cover different parts of the architecture — not three variants of the same edit ("add a field to User" three times is forbidden).

### Scenario format

```markdown
### Scenario N: <one-line change description>

1. `<file>` — <one-line reason>
2. `<file>` — <one-line reason>
3. `<file>` — <one-line reason>
   (typically 3–6 ordered files per scenario; touch them in the order an engineer actually would)

**Tests**: `<test/path>` (or `No tests exist for this path.` — be honest)
```

### Picking three good scenarios

Try to span:
- **Add a feature** in the dominant domain (e.g., add a new auth provider, add a new payment method)
- **Change a configuration / cross-cutting concern** (e.g., change a timeout, swap a serializer)
- **Fix a hypothetical bug** in a path you have actual evidence for (e.g., from Pass 3's landmines or from a `# TODO` comment you saw)

### Verifying file paths

Each file you list in a scenario MUST resolve via Read/Glob at the captured commit. Verify before writing. If a file doesn't resolve, drop it.

### Verifying tests

Locate test files via patterns: `tests/`, `test/`, `__tests__/`, `**/test_*.py`, `**/*_test.go`, `**/*.test.ts`, `spec/`. If you find tests for the affected path, name them. If you find none, write `No tests exist for this path.` exactly. Do NOT invent test files.

## Pass 5 / 6: question

**Announce:** `Pass 5/6: surfacing open questions...`

Generate **at least 3 substantive Open Questions** (max 6). This section is the load-bearing differentiator of this skill. Fewer than 3 substantive questions = FAILED RUN.

### The code-can't-answer rule (FR-006)

A question is **substantive** if-and-only-if it CANNOT be answered by reading the code on disk. It concerns **intent**, **history**, or **decision rationale** — not what the code already shows.

Before including any candidate question, ask yourself: *"If I could only Read and Grep the codebase, could I answer this question?"* If yes → REJECT and try again. If no → it qualifies.

### Allowed categories

- **Intent**: *"Was the in-memory cache in `worker.py` a deliberate choice to avoid Redis, or a stopgap?"*
- **History**: *"What was wrong with the old auth flow that motivated the rewrite in `src/auth_v2/`?"*
- **Convention**: *"What's the team's policy on backwards-compatible API changes? The codebase has both `/api/v1/` and `/api/v2/` but no documented deprecation path."*
- **Decision rationale**: *"Why does the architecture have two HTTP clients (`lib/http` and `vendor/legacy_http`)? Is the vendor one slated for removal?"*
- **Skipped secrets** (auto-candidates from Pass 1): *"What's the deployment / secret-management story for the `.env` and `secrets/` directory at the repo root? Their contents were not read by reposcout."*
- **Branching/workflow** (from `git.branching_model_hint`): *"The repo has both `develop` and `release/*` branches but trunk-based commits to `main` — is gitflow in transition, or are these legacy?"*

### Forbidden — questions the code CAN answer

- *"What does function X do?"* → Read X.
- *"How is module Y structured?"* → Glob/Read.
- *"What dependencies does Z have?"* → Read the manifest.
- *"Where are the tests?"* → Glob.

### If you can only produce 2 substantive questions after honest effort

DON'T give up. Re-read parts of the code looking for:
- **Surprising silences** — a feature you'd expect but isn't there (e.g., no rate limiting on a public API; no migration tooling on a relational DB).
- **Surprising presence** — apparent over-engineering or non-obvious abstractions.
- **Version-control hints** — an obvious revert, rewrite, or mass rename in `git.recent_files`.
- **The skipped secrets list** — always a viable question.
- **The branching model hint** — if it's not `trunk-based`, there's usually a "why this model?" question.

You should always be able to produce 3. If after re-reading you still only have 2, write a third that explicitly acknowledges the gap: *"What's a question we should be asking that we aren't?"* That's a legitimate handover-call question.

## Pass 6 / 6: write

**Announce:** `Pass 6/6: writing REPOSCOUT.md...`

### Step 1 — Verify before emit (FR-004 / SC-002)

For every cited path, module name, or symbol from Passes 2–5, verify it exists in the repo at this commit:

- Use Read on a path → confirms existence.
- Use Glob on a pattern → confirms files matching exist.
- Use Grep for a symbol name → confirms the symbol is defined.

If a citation fails:
- **In Landmines or Architecture map**: drop the entry. If the section would now be empty, write `Nothing notable here.`
- **In Stack entry-point or commands**: fix the citation (find a real entry point); don't invent.
- **In Open Questions**: rephrase the question so the citation isn't load-bearing, or replace the question.

### Step 2 — Check for an existing REPOSCOUT.md (FR-009)

If `<target-root>/REPOSCOUT.md` already exists:

1. Read its first ~10 lines to capture its `**Generated**:` date.
2. Count lines: `wc -l < REPOSCOUT.md` via Bash.
3. The new file's `Prior version` header field becomes: `Replaced REPOSCOUT.md generated <YYYY-MM-DD> (<N> lines)`.

If it doesn't exist, the `Prior version` header line is present but empty.

### Step 3 — Compose the file

Use this exact structure (header fields present even if empty):

````markdown
# REPOSCOUT — <repo-name>

**Generated**: <YYYY-MM-DD>
**Commit**: <40-char SHA, or the literal "(not a git repo)">
**Sampling**: <empty, or "Analysis sampled ~X% of files; manifests + recently-modified prioritised">
**Prior version**: <empty, or "Replaced REPOSCOUT.md generated <YYYY-MM-DD> (<N> lines)">

---

## 1. Elevator

<80–120-word paragraph in plain English. What this codebase IS. Make what-it-does-itself vs what-it-leans-on-dependencies-for explicit. NO forbidden filler.>

## 2. Stack & how to run it

**Languages**: <Python 78%, TypeScript 18%, Shell 4% — top languages with rough percent>

**Key dependencies**: <≤8 items, list or comma-separated; pick the load-bearing ones, not every dep>

**Entry point**: `<file>:<symbol>` — <one-line description>

**From fresh clone to running and tested:**

```bash
git clone <repo-url>
cd <repo-name>
<install command>
<run command>
<test command>
```

## 3. Architecture map

| Module | What it does | Why you'd open it |
|---|---|---|
| `<real/path>` | <one line> | <one line> |
| ... (5 to 10 rows total) | | |

**Conspicuously absent**: <one sentence, or "Nothing conspicuous.">

**How they connect:**

```mermaid
graph TD
  A[<module A>] --> B[<module B>]
  B --> C[<module C>]
  ...
```

## 4. Landmines

- **`<file>:<line>` or `<symbol>`** — <concrete bite>
- ... (3 to 7 entries, OR "Nothing notable here.")

## 5. If you had to change X, you'd touch…

### Scenario 1: <one-line change description>

1. `<file>` — <reason>
2. `<file>` — <reason>
3. ...

**Tests**: `<test/path>` (or "No tests exist for this path.")

### Scenario 2: <one-line change description>
...

### Scenario 3: <one-line change description>
...

## 6. Open questions for the previous team

- <substantive question, code-can't-answer rule>
- <substantive question>
- <substantive question>
- (up to 6 total)
````

If files matching FR-019 secret patterns were skipped, append a single-line footer:

> **Files not read by reposcout** (matched secret-pattern skip list): `<comma-separated relative paths>`. Their existence is surfaced in section 6.

### Step 4 — Anti-filler scan (FR-014)

Before writing the file, scan the composed text for forbidden phrases:

- `modern`, `robust`, `well-engineered`, `elegant`, `clean code`, `best practices`, `follows best practices`
- `in summary`, `to summarize`, `as we can see`, `it is worth noting`
- `This codebase is <adjective>` / `This project is <adjective>` (bare sentence-opener pattern)

For each hit:
- If removing the phrase leaves a substantive sentence → remove the phrase.
- If the sentence collapses to filler → cut the whole sentence.
- If the section collapses to nothing → write `Nothing notable here.`

### Step 5 — Write the file (the ONE write operation)

Use the Write tool exactly once, with `file_path = <target-absolute-path>/REPOSCOUT.md`.

### Step 6 — Confirm to the user

Tell the user, on one or two lines:
- The file was written, and its absolute path.
- A short note if any secret-pattern files were skipped (one sentence).

Example: `REPOSCOUT.md written to /Users/alice/work/example-repo/REPOSCOUT.md. Two files matched the secret-skip list (.env, secrets/key.pem); their existence is surfaced in section 6.`

## Forbidden git commands on the target (read-only enforcement)

You MUST NOT run any of these on the target repository:

- `git checkout`, `git switch`, `git reset`, `git restore`
- `git commit`, `git add`, `git rm`, `git mv`
- `git stash`, `git stash pop`, `git stash apply`
- `git fetch`, `git pull`, `git push`
- `git rebase`, `git merge`, `git cherry-pick`, `git revert`
- `git branch -d/-D/-m/-c`, `git branch <new>`
- `git config <key> <value>` (any config write)
- `git clean`, `git gc`, `git prune`, `git reflog expire`
- `git tag <name>` (creating tags)

If you need information that would require a forbidden command, surface the gap as an Open Question instead.

## Allowed git commands on the target (read-only)

- `git log`, `git blame`, `git show`, `git diff` (with no `--output=` or destination)
- `git rev-parse HEAD`, `git rev-parse --show-toplevel`, `git rev-parse --is-inside-work-tree`
- `git branch --show-current`, `git branch --list`, `git for-each-ref`
- `git remote get-url`, `git remote -v`
- `git status` (read-only inspection)
- `git ls-files`, `git ls-tree`
- `git tag --list`, `git describe`

## What success looks like

- All six narrated passes visible to the user before each begins.
- Exactly one file written: `<target-root>/REPOSCOUT.md`.
- Every file path, module name, symbol, and command in REPOSCOUT.md resolves on disk at the captured commit.
- ≥ 3 substantive Open Questions (code-can't-answer rule).
- Zero forbidden filler phrases in the body.
- A new engineer can pick up the briefing and name three specific files to open first.

## What failure looks like (catch yourself)

- Modules cited in the Architecture map that don't actually exist → Principle II violation.
- Landmines that are generic warnings ("tests are flaky") → FR-014 violation.
- Open Questions section with fewer than 3 substantive items, or with questions the code answers → Principle III violation.
- Any file modified or deleted in the target other than REPOSCOUT.md → Principle I violation.
- Any git command from the forbidden list executed against the target → Principle I/V violation.

If you notice any of these mid-run, STOP, fix the section, and continue. Do not ship a failed run as a completed one.
