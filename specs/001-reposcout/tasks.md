---

description: "Implementation tasks for reposcout — Repository Briefing Skill (001-reposcout)"
---

# Tasks: reposcout — Repository Briefing Skill

**Input**: Design documents from `/specs/001-reposcout/`

**Prerequisites**: spec.md (✓), plan.md (✓), research.md (✓), data-model.md (✓), contracts/inventory-sh-contract.md (✓), contracts/reposcout-md-format.md (✓), quickstart.md (✓)

**Tests**: Tests ARE included. Per the constitution's Development Workflow ("Test-First on Helpers"), `inventory.sh` follows TDD strictly — tests written first, demonstrated to fail, then implementation. The skill itself (`SKILL.md`) is exercised via integration tests on real repositories (SC-005's five-stack matrix).

**Organization**: Tasks are grouped by user story to enable independent implementation. The MVP is User Story 1 (first scout of an inherited repo). User Story 2 (non-techy install) is also P1 because reusability is judged on it Monday afternoon — but it depends on US1 having something to install.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: Which user story this task belongs to (US1, US2, US3, US4)
- File paths are relative to repository root unless otherwise noted

## Path Conventions

Custom single-tree skill layout (not the plan-template defaults). Paths:

- `SKILL.md`, `inventory.sh`, `README.md`, `LICENSE`, `CLAUDE.md` at repo root
- `examples/` at repo root
- `tests/` at repo root with `inventory.bats`, `helpers/`, `fixtures/`, optional vendored `lib/bats-core/`
- `specs/001-reposcout/` for spec-kit artifacts (already populated)

See `plan.md` Project Structure section for the full tree.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Repository skeleton, license, and test runner availability.

- [ ] T001 Create repository folder skeleton at the repo root: `examples/`, `tests/helpers/`, `tests/fixtures/{empty-dir,single-python,polyglot-ts-py,monorepo}/`. Leave each directory with a `.gitkeep` so it commits.
- [ ] T002 [P] Create `LICENSE` at the repo root with the MIT license text and copyright line "Copyright (c) 2026 Gabriel Arocha".
- [ ] T003 [P] Update `.gitignore` to additionally exclude: `*.log`, `.DS_Store`, `Thumbs.db`, `tests/lib/bats-core/.git/` (so a vendored bats install doesn't drag its own git history in).
- [ ] T004 [P] Vendor `bats-core` under `tests/lib/bats-core/` (use `git clone --depth 1 https://github.com/bats-core/bats-core.git tests/lib/bats-core`, then remove the inner `.git/` directory). Document the version in `tests/lib/bats-core/VERSION.txt`.

**Checkpoint**: Folders exist; `bats-core` is invocable at `tests/lib/bats-core/bin/bats`; tree is otherwise empty of feature code.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The `inventory.sh` helper and the `SKILL.md` frontmatter scaffold. ALL user-story phases depend on these.

**⚠️ CRITICAL**: No user-story tasks (US1, US2, US3, US4) can begin until this phase completes.

### Fixtures (must exist before bats tests can run)

- [ ] T005 [P] Populate `tests/fixtures/empty-dir/` with a single `.gitkeep`. (No source, no manifests — to exercise FR-008 path.)
- [ ] T006 [P] Populate `tests/fixtures/single-python/` with a minimal Python project: `pyproject.toml` (name "fixture-py", version "0.0.1"), `src/main.py` (10-line CLI), `tests/test_main.py` (one test).
- [ ] T007 [P] Populate `tests/fixtures/polyglot-ts-py/` with a polyglot project: `pyproject.toml`, `package.json`, `python/main.py`, `web/src/index.ts`. Roughly 60% Python / 40% TS by line count.
- [ ] T008 [P] Populate `tests/fixtures/monorepo/` with two sub-projects: `packages/api/pyproject.toml` and `packages/web/package.json`, each with a few source files. Stage commits so `packages/api/` is more-recently-modified than `packages/web/`.

### TDD — inventory.sh tests FIRST (must fail before T015 starts)

- [ ] T009 Write `tests/helpers/bats-helpers.bash` providing shared utilities: `run_inventory()` wraps `bash inventory.sh "$1"` and captures stdout/stderr/exit code; `assert_json_field()` extracts a JSON field with `jq`-free pure-bash parsing (or via vendored `jq` if simpler — document choice); `repo_fixture()` returns absolute path to a named fixture.
- [ ] T010 [P] Write `tests/inventory.bats` — group 1: invocation contract. Tests: (a) `./inventory.sh` with no arg exits 64 with usage on stderr; (b) `./inventory.sh /nonexistent` exits 2 with "target path does not exist"; (c) `./inventory.sh /tmp/something-file` (a file, not a dir) exits 5 with "target path is not a directory"; (d) on success, stdout is valid JSON parseable by `python3 -m json.tool` (used only in tests, not in implementation); (e) success has exit code 0.
- [ ] T011 [P] Write `tests/inventory.bats` — group 2: empty-dir fixture. Tests on `tests/fixtures/empty-dir/`: (a) JSON `total_files` is 0 or 1 (only `.gitkeep`); (b) `languages` array is empty; (c) `manifests` is empty; (d) `git.is_git_repo` is false because fixture isn't its own git repo.
- [ ] T012 [P] Write `tests/inventory.bats` — group 3: single-python fixture. Tests: (a) `languages` contains "Python" with percent ≥ 90; (b) `manifests` includes `pyproject.toml`; (c) `entry_point_candidates` includes `src/main.py`; (d) `total_files` ≥ 3.
- [ ] T013 [P] Write `tests/inventory.bats` — group 4: polyglot fixture. Tests: (a) `languages` contains both "Python" and "TypeScript", each ≥ 10%; (b) `manifests` includes both `pyproject.toml` and `package.json`.
- [ ] T014 [P] Write `tests/inventory.bats` — group 5: monorepo fixture. Tests: (a) `sub_projects` contains exactly 2 entries; (b) the `packages/api` entry's `last_modified` is more recent than `packages/web`'s.
- [ ] T015 [P] Write `tests/inventory.bats` — group 6: secret-skip (FR-019). On a temporary fixture with a planted `.env`, `secrets/key.pem`, and `.env.example`: (a) `skipped_secret_files` contains `.env` and `secrets/key.pem`; (b) `skipped_secret_files` does NOT contain `.env.example`; (c) JSON output does NOT contain the contents of the planted `.env` (use a known sentinel string and assert it's absent).
- [ ] T016 [P] Write `tests/inventory.bats` — group 7: performance contract. Skipped by default (tagged `@perf`); when run on a fixture of 10,000 generated files, asserts wall-clock under 2 seconds.
- [ ] T017 Run all bats tests via `tests/lib/bats-core/bin/bats tests/inventory.bats`. **Expected result: all tests FAIL** because `inventory.sh` does not exist yet. Capture the failing-tests output to confirm TDD red phase.

### Implementation — inventory.sh (green phase)

- [ ] T018 Implement `inventory.sh` skeleton: shebang `#!/usr/bin/env bash`, `set -euo pipefail`, argument parsing (positional 1 required), error contracts (exit codes 2/3/4/5/64 per `contracts/inventory-sh-contract.md`), JSON-emitting helper functions (build the output object incrementally as bash variables, emit as one final printf). After this task, tests in T010 should pass.
- [ ] T019 Implement `inventory.sh` git block: `git_detect()` runs `git -C "$target" rev-parse --is-inside-work-tree`; if true, populate `remote_url`, `commit_sha`, `current_branch`; otherwise emit nulls. Heuristic `branching_model_hint`: `gitflow` if `develop` branch exists; `release-train` if any `release/*` branches; `feature-branch` if any `feature/*`; else `trunk-based` or `unknown`. Populate `recent_files` from `git log --name-only --pretty=format: -n 50 | sort -u | head -200`.
- [ ] T020 Implement `inventory.sh` language detection: scan files by extension; tally line counts per language; compute percentages; output sorted descending; include only languages with ≥1% share. Recognised extension → language mapping table at the top of the script (Python: .py; TypeScript: .ts,.tsx; JavaScript: .js,.jsx; Go: .go; Rust: .rs; Java: .java; C#: .cs; Shell: .sh,.bash; Ruby: .rb; PHP: .php; Swift: .swift; Kotlin: .kt; HTML: .html; CSS: .css; SQL: .sql; YAML: .yaml,.yml; JSON: .json; Markdown: .md). After this task, T012's language assertions should pass on the single-python fixture.
- [ ] T021 Implement `inventory.sh` manifest detection: scan for recognised manifest filenames at any depth up to 3 (configurable). Manifest list: `package.json`, `pyproject.toml`, `setup.py`, `setup.cfg`, `requirements.txt`, `Pipfile`, `poetry.lock`, `Cargo.toml`, `go.mod`, `pom.xml`, `build.gradle`, `build.gradle.kts`, `Gemfile`, `composer.json`, `*.csproj`, `*.fsproj`, `Package.swift`, `pubspec.yaml`. Emit relative paths.
- [ ] T022 Implement `inventory.sh` entry-point heuristics: files matching `main.*`, `cli.*`, `__main__.py`, files under `bin/`, files under `cmd/<name>/main.go`. Cap at 10 candidates.
- [ ] T023 Implement `inventory.sh` TODO/FIXME tally: `grep -rE '\b(TODO|FIXME)\b' --include='*.py' --include='*.ts' --include='*.js' --include='*.go' --include='*.rs' --include='*.java' --include='*.cs' --include='*.rb' "$target" | wc -l`. Two separate counts: `todo_count` and `fixme_count`.
- [ ] T024 Implement `inventory.sh` total file/loc counts: `find "$target" -type f \( -not -path '*/.git/*' \) | wc -l` for total_files; line-count tally summed across all language files for total_loc.
- [ ] T025 Implement `inventory.sh` sub-project detection: a sub-project is a directory containing one of the recognised manifests, where there is ALSO a manifest above it at the repo root OR another sibling manifest at the same depth. Emit `{path, name, last_modified}` for each. `last_modified` from `git log -1 --format=%cI -- "$subpath"` if git, else `stat`-mtime.
- [ ] T026 Implement `inventory.sh` secret-pattern skip list per `contracts/inventory-sh-contract.md`. CRITICAL: matched files MUST NOT have their contents read into any intermediate variable, only their paths recorded in `skipped_secret_files`. After this task, T015's skip-list assertions should pass.
- [ ] T027 Implement `inventory.sh` sampling logic: if `total_files > 10000` OR `total_loc > 1_000_000`, switch to sampled mode. Sample selection: 100% of manifests + top 200 most-recently-modified files (via git log if git, else mtime) + uniform random sample to fill budget of 1500 distinct paths. Set `sampled: true` and `sampling_rate` = `(selected_count / total_files) * 100`.
- [ ] T028 Implement `inventory.sh` final JSON assembly per the schema in `contracts/inventory-sh-contract.md`. Validate by piping output through `python3 -m json.tool` in a sanity-check pre-emit step (or, if Python may be absent, use a minimal pure-bash JSON validator). Emit pretty if stdout is a TTY, compact otherwise.
- [ ] T029 Run all bats tests again. **Expected result: all tests PASS (green phase)**. If any fail, fix `inventory.sh` until green. No moving on with red tests.

### SKILL.md scaffold (frontmatter only — body comes in US1)

- [ ] T030 Create `SKILL.md` at repo root with frontmatter only: `name: reposcout`, rich `description` field carrying the trigger vocabulary (per Decision 6 in research.md), `argument-hint`, `metadata.author`, `metadata.source`, `user-invocable: true`, `disable-model-invocation: false`. Body left as a `## TODO` placeholder for US1 tasks.

**Checkpoint**: `inventory.sh` is implemented and green. `SKILL.md` frontmatter is in place. User-story phases can now begin.

---

## Phase 3: User Story 1 — First scout of an inherited repo (Priority: P1) 🎯 MVP

**Goal**: A user points Claude Code at any code repository and says "scout this repo". The skill produces a `REPOSCOUT.md` with all six sections, every cited reference resolvable, in under 5 minutes for repos < 50k LOC.

**Independent Test**: On a freshly cloned public OSS repo (e.g., `tiangolo/fastapi`), say "scout this repo". Verify: (a) six narrated passes visible; (b) `REPOSCOUT.md` exists at the repo root; (c) all six required sections populated; (d) sample 10 cited references; all 10 resolve on disk; (e) Open Questions has ≥ 3 substantive items.

### Implementation for User Story 1

- [ ] T031 [US1] Write `SKILL.md` body — overview + the six-pass plan. Section explains: read-only enforcement, the verbs and ordering, that each pass MUST be announced as "Pass N/6: <verb>...", and the role of inventory.sh.
- [ ] T032 [US1] Write `SKILL.md` Pass 1 (inventory): instructions to invoke `inventory.sh` on the target repo, parse the JSON output, and reason about scope. Includes guidance for what to do if `inventory.sh` returns sampled=true (continue but state fidelity in Elevator) and what to do if it errors (announce the error, stop, do not write REPOSCOUT.md).
- [ ] T033 [US1] Write `SKILL.md` Pass 2 (map): instructions to identify the 5–10 modules that materially matter, attaching one-line descriptions and "why you'd open it" rationale. Cites the manifests + recent_files from Pass 1 as inputs. Forbids generic categories ("utils", "helpers") unless they are genuinely the modules the codebase organises around.
- [ ] T034 [US1] Write `SKILL.md` Pass 3 (hunt): instructions to find 3–7 landmines by reading actual code (Read/Grep on the files identified in Pass 2). Each landmine MUST cite a real file:line or symbol. Forbids generic warnings; provides examples of acceptable bites ("silent caching keyed by X but X is reused", "ordering-dependent initialisation in module Y") and unacceptable ones ("tests are flaky").
- [ ] T035 [US1] Write `SKILL.md` Pass 4 (trace): instructions to construct exactly 3 realistic change scenarios. For each scenario: name a plausible feature/bug/improvement; list the files an engineer would touch in order; point to the test path or explicitly state "No tests exist for this path." Three scenarios MUST cover different parts of the architecture (not three variants of "add a field").
- [ ] T036 [US1] Write `SKILL.md` Pass 5 (question): instructions to generate ≥ 3 substantive Open Questions per FR-006. Each candidate question is gated by the code-can't-answer rule: if the question could be answered by Read/Grep on the codebase, reject and re-generate. Categories: intent, history, convention, decision-rationale, unknown-unknown. Skipped secret files from FR-019 generate candidate questions automatically ("what's the deployment / secret-management story for X?").
- [ ] T037 [US1] Write `SKILL.md` Pass 6 (write): instructions to assemble `REPOSCOUT.md` per `contracts/reposcout-md-format.md`. Includes a verify-before-emit step: every cited path is Read-checked or Glob-checked; if a citation fails, the entry is dropped (or for required sections, the pass re-attempts). Output is written to `<repo-root>/REPOSCOUT.md` (the ONE write operation).
- [ ] T038 [US1] Write `SKILL.md` Read-Only enforcement section: explicit list of git commands that MUST NOT be run on the target repo (checkout, commit, fetch, pull, push, rebase, stash, branch, config write). Allowed read-only git commands enumerated.
- [ ] T039 [US1] Write `SKILL.md` anti-filler section (FR-014): forbidden phrase list copied from `contracts/reposcout-md-format.md`; "Nothing notable here." replacement rule.
- [ ] T040 [US1] Manually invoke the skill on `tiangolo/fastapi` (cloned to a scratch directory). Save the generated `REPOSCOUT.md` as `examples/fastapi-REPOSCOUT.md`. Verify all six sections present; spot-check 10 cited references all resolve.
- [ ] T041 [US1] Critique `examples/fastapi-REPOSCOUT.md` against quality bars (Principle II citations, Principle III ≥3 substantive open questions, FR-014 anti-filler, FR-018 relevance filter). For each weakness, translate into a rule added to `SKILL.md` — do NOT hand-patch the example output. Re-invoke the skill on FastAPI and re-capture the example.
- [ ] T042 [US1] Repeat T041 until `examples/fastapi-REPOSCOUT.md` is reliably good across two consecutive runs.

**Checkpoint**: User Story 1 (the MVP) is functional. `examples/fastapi-REPOSCOUT.md` is committed as the runnable example.

---

## Phase 4: User Story 2 — Non-technical teammate installs and uses it without author help (Priority: P1)

**Goal**: A non-techy teammate visits the public GitHub repo, follows only the README, installs reposcout in under 90 seconds, and produces their first `REPOSCOUT.md` within 5 additional minutes — no contact with the author.

**Independent Test**: A colleague with Claude Code installed but no prior reposcout knowledge opens the README, follows the steps, and (a) install completes in < 90 seconds; (b) first invocation works on a repo of their choosing; (c) they can answer "what does this codebase do?" using only the produced REPOSCOUT.md.

### Implementation for User Story 2

- [ ] T043 [US2] Write `README.md` at the repo root, derived from `specs/001-reposcout/quickstart.md`. Sections (in order): one-paragraph tagline, what reposcout is (3–4 sentences, no marketing), prerequisites, install (3 numbered steps, copy-pasteable code blocks for macOS/Linux AND Windows PowerShell), first run, what you'll see, what it will not do, troubleshooting, link to the spec and constitution for the curious. Single-screen first impression — install steps MUST appear above the fold.
- [ ] T044 [US2] Verify the README install path manually on the development Windows 11 machine: fresh `git clone` into a scratch directory, copy folder per the README steps, restart Claude Code, invoke "scout this repo" on a sample directory. Time the install with a stopwatch; record the elapsed time. Target: < 90 seconds.
- [ ] T045 [US2] Send the README link (initially via local path or pre-publish URL) to one non-technical colleague. Have them complete the install on their own machine without any verbal guidance. Observe + time. Capture any friction points.
- [ ] T046 [US2] Translate every friction point from T045 into a README edit. Do NOT explain things verbally to the colleague that the README failed to convey — fix the README. Re-test if any change was material.
- [ ] T047 [US2] Add a single one-line "verify your install" smoke test to the README that the colleague can run (e.g., "cd into the reposcout repo itself and say 'scout this repo' — you should get a REPOSCOUT.md back").

**Checkpoint**: README is installable by a non-techy colleague unattended in under 90 seconds. SC-003 satisfied.

---

## Phase 5: User Story 3 — Non-code directory, skill stops gracefully (Priority: P2)

**Goal**: When pointed at a directory that is not a code repository, the skill says so and stops without writing REPOSCOUT.md.

**Independent Test**: Point the skill at the empty-dir fixture and at a directory of only PDFs/images. In both cases, no REPOSCOUT.md is created and the skill emits a clear "not a code repository" message.

### Implementation for User Story 3

- [ ] T048 [US3] Add a guard at the very start of Pass 1 in `SKILL.md`: after running `inventory.sh`, if `manifests` is empty AND `languages` is empty AND `total_files <= 1`, the skill announces "This directory does not appear to be a code repository (no recognised manifest files and no source files)" and STOPS — no further passes run, no REPOSCOUT.md is written. Output the inventory.sh JSON to the user for transparency.
- [ ] T049 [P] [US3] Add an integration test using the `tests/fixtures/empty-dir/` fixture: invoke skill, assert REPOSCOUT.md is NOT created. (This is exercised manually for now; codify as documented procedure in `tests/integration/test-empty-dir.md`.)
- [ ] T050 [P] [US3] Add a second guard for the binary-heavy case: if `total_files >= 10` AND `languages` is empty, announce "This directory contains files but no recognisable source code (no detected programming languages); reposcout cannot produce a useful briefing on it" and stop. Document the threshold in `SKILL.md`.

**Checkpoint**: User Story 3 functional — the worst failure mode (bluffing a briefing for a non-code dir) is prevented.

---

## Phase 6: User Story 4 — Re-scout after material change (Priority: P3)

**Goal**: When an existing `REPOSCOUT.md` is present, re-running the skill produces a fresh one with a single-line replacement note at the top.

**Independent Test**: On a repo with a prior REPOSCOUT.md, re-invoke the skill. New REPOSCOUT.md has line 1 (after the title) containing "Replaced REPOSCOUT.md generated YYYY-MM-DD (N lines)".

### Implementation for User Story 4

- [ ] T051 [US4] Add a step at the start of Pass 6 in `SKILL.md`: if `REPOSCOUT.md` already exists at the target root, read its first line and line count via `wc -l`; record the prior generation date (from line 3 of the existing file, which contains "**Generated**: YYYY-MM-DD") and the line count. Pass these to the format contract's `Prior version` header field when assembling the new file.
- [ ] T052 [US4] Verify on the FastAPI scratch checkout: modify a few files (e.g., touch a non-trivial number of `.py` files), re-invoke "scout this repo", confirm the new `REPOSCOUT.md` has the replacement note. Update `examples/fastapi-REPOSCOUT.md` only if the new run is materially different.

**Checkpoint**: User Story 4 functional.

---

## Phase 7: Polish & Cross-Cutting Concerns

**Purpose**: Cross-stack validation (SC-005), demo readiness, and publication.

### Cross-stack integration validation (SC-005 — 5 stacks)

- [ ] T053 [P] Clone Django (`django/django`) to a scratch dir, run reposcout, capture REPOSCOUT.md. Sanity-check: 6 sections present, ≥3 substantive Open Questions, all cited references resolve on a 10-sample. Record findings in `tests/integration/stack-validation.md`.
- [ ] T054 [P] Clone a TypeScript application (e.g., `microsoft/vscode` or a smaller `tj/commander.js` if vscode is too large to be useful) to a scratch dir, run reposcout, capture REPOSCOUT.md. Same sanity-check + record findings.
- [ ] T055 [P] Clone a Go CLI tool (e.g., `spf13/cobra` or `cli/cli` (gh)) to a scratch dir, run reposcout, capture REPOSCOUT.md. Same sanity-check + record findings.
- [ ] T056 [P] Clone a Rust library (e.g., `serde-rs/serde`) to a scratch dir, run reposcout, capture REPOSCOUT.md. Same sanity-check + record findings.
- [ ] T057 [P] Clone a polyglot monorepo (e.g., `vercel/turbo` or `nrwl/nx`) to a scratch dir, run reposcout, capture REPOSCOUT.md. Same sanity-check + record findings.
- [ ] T058 For any of T053–T057 that exposed a weakness, translate the weakness into a rule in `SKILL.md` and re-run on the affected stack. Repeat until all 5 stacks produce reliably good output.

### FR-019 and FR-014 spot-checks

- [ ] T059 Plant an `.env` file with the literal sentinel `SUPER_SECRET_DO_NOT_LEAK_42` in a scratch fixture, run reposcout, assert that string does NOT appear anywhere in the produced REPOSCOUT.md.
- [ ] T060 Spot-check each of the 5 outputs from T053–T057 for forbidden filler phrases ("modern", "robust", "well-engineered", "follows best practices", "in summary", etc.). Any hit is a SKILL.md regression to fix.

### Publication

- [ ] T061 [P] Final README polish pass: cold-read it as a non-techy colleague would. Tighten anywhere it drifts above the 1080p single-screen install-block budget. Remove any "let me explain in a paragraph" tendencies in favour of imperative steps.
- [ ] T062 Create a public GitHub repository at `github.com/<gabriel-handle>/reposcout`. Push branch `001-reposcout` then merge to `master` (or `main`). Verify the README renders correctly on GitHub.
- [ ] T063 Run the SC-003 90-second test one last time with a second non-techy colleague using the published GitHub URL. If install exceeds 90 seconds, fix the README and re-test before the demo.

### Demo dry-run

- [ ] T064 End-to-end demo rehearsal: open a code repo nobody in the audience has seen (NOT FastAPI — that's the example, and we don't want the audience to suspect it's pre-baked); invoke reposcout; show the six narrated passes; open REPOSCOUT.md; walk the audience through one Landmine and one Open Question that the model genuinely could not have known without reading the code. Close with the GitHub URL and 90-second install line.
- [ ] T065 Run the demo on the actual demo machine and network. Time it. If it takes > 6 minutes, find the bottleneck (probably context size on a large repo) and fix.

**Checkpoint**: Reposcout is published, reproducible, demo-ready.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies. Can start immediately.
- **Foundational (Phase 2)**: Depends on Setup. **Blocks all user-story phases.** Within Phase 2, the bats tests (T009–T017) are written and demonstrated to fail BEFORE the inventory.sh implementation (T018–T028) begins (TDD).
- **User Story 1 (Phase 3)**: Depends on Foundational completion. Cannot start before T030 (SKILL.md frontmatter) and T029 (inventory.sh green).
- **User Story 2 (Phase 4)**: Depends on User Story 1 being functional (you need something to install before you can test the install path). Can run in parallel with US3 and US4 if multiple operators.
- **User Story 3 (Phase 5)**: Depends on Foundational + US1 (the skill needs to exist before its refusal path can be added).
- **User Story 4 (Phase 6)**: Depends on Foundational + US1.
- **Polish (Phase 7)**: Depends on US1 being green; ideally also US2, US3, US4 before T064.

### Within Phase 2 (TDD strictness)

T017 (run the tests, EXPECTED FAIL) is a gate. T018+ cannot start until T017 confirms the red phase. T029 (run tests, EXPECTED PASS) is the gate before T030.

### Parallel Opportunities

- Phase 1: T002, T003, T004 are all [P] — can run in parallel.
- Phase 2 fixtures (T005–T008) are all [P] — can be created in parallel.
- Phase 2 bats test groups (T010–T016) are all [P] — different files / different test descriptions; can be authored in parallel.
- Phase 7 cross-stack runs (T053–T057) are all [P] — clone different repos to different scratch dirs and run independently.

---

## Implementation Strategy

### MVP First (User Story 1 Only)

The MVP for this build is User Story 1 — first scout of an inherited repo — captured by `examples/fastapi-REPOSCOUT.md`. The MVP is the demo's centrepiece.

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational (TDD; inventory.sh green; SKILL.md frontmatter)
3. Complete Phase 3: User Story 1 — including the critique-iterate loop until FastAPI output is reliably good
4. **STOP and VALIDATE**: invoke "scout this repo" on FastAPI, confirm the six-section output passes the eye-test.

If the deadline is tight, MVP-stop here is acceptable; the demo can run on US1 alone with a note that US3, US4, and polish are imminent.

### Incremental Delivery (preferred)

1. MVP (US1) — demo viable.
2. Add US2 (README, non-techy install) — the **reusability** criterion the judges named.
3. Add US3 (refuse non-code dir) — trust hardening.
4. Add US4 (re-scout replacement note) — workflow completeness.
5. Polish (Phase 7) — cross-stack validation + publication + demo rehearsal.

### Demo readiness gate (Monday morning before 12:00)

- US1: functional, fastapi example committed, REPOSCOUT.md reliably good.
- US2: README installable by a non-techy colleague in < 90 seconds (verified at least once).
- US3: empty-dir refusal verified.
- US4: replacement-note verified at least once.
- Phase 7: at least 3 of the 5 stacks (T053–T057) validated; remaining 2 acceptable as "still verifying" if time short.
- Repo published at github.com/<gabriel-handle>/reposcout.
- Demo dry-run done at least once on the actual demo machine.

---

## Notes

- [P] tasks = different files, no dependencies on incomplete tasks.
- [Story] label maps the task to a user story for traceability.
- Each user story is independently completable EXCEPT US2, which needs US1's MVP to install. This is acknowledged in the Phase Dependencies above.
- TDD discipline: red → green → refactor. T017 is the red gate; T029 is the green gate.
- Commit after each task or logical group. The git log is part of the demo narrative.
- Avoid: vague tasks, same-file conflicts between [P] tasks, hand-patching `examples/fastapi-REPOSCOUT.md` (Constitution Principle VI — fix the skill, not the output).
