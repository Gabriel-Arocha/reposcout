# Phase 0 Research: reposcout

**Branch**: 001-reposcout
**Date**: 2026-05-29
**Status**: All NEEDS CLARIFICATION resolved; decisions below are inputs to Phase 1 design and Phase 2 tasks.

## Decisions

### Decision 1: Helper script language → Bash 3.2+ (single implementation)

**Decision**: `inventory.sh` is written in Bash 3.2+ (targeting macOS-default version for portability). No PowerShell parity helper.

**Rationale**:
- Bash is universal: native on macOS and Linux; on Windows it ships inside Git Bash, which is present on any machine where the user successfully ran `git clone`.
- A single implementation halves maintenance burden and removes the risk of behaviour divergence between two helpers.
- FR-015's no-toolchain rule is honoured cleanly: Bash is not a "toolchain install"; it is already present everywhere the install target is realistic.
- The demo line "install the skill folder, that's it" stays true.

**Alternatives considered**:
- **Bash + PowerShell parity (rejected)**: 2× maintenance and test burden. Helpful to a PowerShell-first audience, but most Windows engineers already use Git Bash for git operations, so the Windows-native gain is largely cosmetic.
- **Python (stdlib only) (rejected)**: Python is ubiquitous on Linux/macOS but genuinely absent or wrong-version on many Windows machines. Forces a "did you install Python 3.x?" troubleshooting step in the README, violating FR-016.
- **No helper script — pure SKILL-driven enumeration (rejected)**: Would mean Claude Code's Read/Glob/Grep tools do every structural walk inline. Acceptable on small repos but burns context and time on > 100k-file repos. inventory.sh's whole purpose is making large-repo runs feasible without blowing context.

### Decision 2: Test framework for inventory.sh → bats-core

**Decision**: Unit tests for `inventory.sh` are written in `bats-core` (Bash Automated Testing System). The `tests/` directory contains `.bats` test files plus `fixtures/` (tiny synthetic repos for predictable assertions) and `helpers/bats-helpers.bash` for shared utilities.

**Rationale**:
- bats-core is a single repository, no language runtime beyond Bash; trivial to install (or vendor under `tests/lib/` if needed).
- Wide adoption in the shell-script community; well-documented; outputs TAP for future CI integration.
- TDD discipline (per constitution Workflow + `superpowers:test-driven-development`) maps naturally onto bats's Given / When / Then structure.

**Alternatives considered**:
- **shunit2 (rejected)**: similar feature set, smaller community, less idiomatic for modern shell projects.
- **Pure-shell test harness (rejected)**: reinventing the wheel; introduces maintenance and reliability risk.
- **Polyglot test framework (Jest, pytest, etc.) (rejected)**: violates FR-015 by adding a toolchain dependency to the test surface.

### Decision 3: Sampling strategy on large repositories

**Decision**: When the analysed repository exceeds 10,000 files or 1,000,000 LOC (FR-012), `inventory.sh` produces a sampled inventory using **manifest-first + recent-files weighting**:
- **All recognised manifest files are read** (package.json, pyproject.toml, Cargo.toml, go.mod, pom.xml, build.gradle, *.csproj, requirements.txt, etc.) — high information density per byte.
- **Top N most-recently-modified non-test files** (per `git log --name-only --pretty=format:` or filesystem `stat`-mtime fallback) are weighted heavily — recent edits indicate active code paths.
- **Random sample** fills out the remainder up to a configurable file budget (default: 1,500 distinct file paths surfaced per run; this is the budget below which Claude Code's context window remains comfortable for the model writing six sections).
- The sampling fidelity (e.g., "~12% of files analysed; manifests + recently-modified prioritised") is reported in the REPOSCOUT.md Elevator section.

**Rationale**:
- Pure random sampling misses structural signal (manifests are gold; random misses them).
- Pure "read everything" doesn't scale past mid-7-figure file counts.
- Recent-files weighting matches the heuristic an experienced engineer uses when picking up an unfamiliar repo ("what's been changing lately?").

**Alternatives considered**:
- **Full walk with hard truncation (rejected)**: blows context budget unpredictably on large repos and produces inconsistent briefings.
- **Random uniform sample (rejected)**: misses manifests and misses active code paths; produces shallow briefings.
- **Coverage-by-language proportions (rejected)**: introduces a tuning surface (which languages get more sample weight?) without obvious gain over manifest-first.

### Decision 4: Secret-detection pattern list (FR-019)

**Decision**: The skip list is a small, conservative, pattern-based filter applied by `inventory.sh` (in its output) and by the skill (verification before any file Read). Patterns:

| Pattern | Match | Skip? | Notes |
|---|---|---|---|
| `.env` | exact filename | yes | Real env files |
| `.env.example`, `.env.sample`, `.env.template`, `.env.local.example`, `.env.dist`, `.env.defaults` | exact filenames | **no** | Templates — informative, safe to read |
| `secrets/`, `secret/` | any file under this dir | yes | By-convention secret directories |
| `*.pem`, `*.key`, `*.p12`, `*.pfx` | extension | yes | Private keys / cert bundles |
| `*.crt` | extension | **yes only if** a matching `*.key` exists alongside | Standalone certs are public; cert+key pairs are sensitive |
| `credentials.json`, `credentials.yml`, `credentials.yaml`, `*.credentials` | name match | yes | Common credential filenames |
| `service-account*.json`, `gcp-key*.json`, `aws-credentials` | prefix match | yes | Cloud-provider credentials |
| `id_rsa`, `id_dsa`, `id_ecdsa`, `id_ed25519` | exact filename | yes | SSH private keys |

**Rationale**:
- Conservative defaults — better to skip a benign-but-suspicious file than read a real secret into the model context.
- Surfaced (not silenced): every skipped path generates a candidate Open Question ("what's the deployment / secret-management story for X?"), so the briefing acknowledges the file's existence without exposing its content.
- The list is intentionally small and uses well-known patterns only; entropy-based scanning (false-positive-prone) is out of scope for v1.

**Alternatives considered**:
- **Full entropy-based detection (rejected)**: high false-positive rate, expensive to compute in a Bash helper, brittle.
- **Do-nothing / user-trust (rejected at /speckit-clarify Q3)**: unacceptable compliance story for the Accenture audience.
- **Refuse-and-warn at repo root (rejected at Q3)**: breaks the "just point and run" UX for any repo that legitimately ships an `.env.example`.

### Decision 5: Cross-platform path & line-ending handling

**Decision**: `inventory.sh` uses POSIX-portable path handling (`find`, `wc`, no Windows-specific drive-letter logic). Line endings: the skill normalises CRLF → LF for any file content it reads before emitting it inside REPOSCOUT.md fenced blocks; tests assert this behaviour on the Windows fixture.

**Rationale**: Most Bash-on-Windows-via-Git-Bash failures stem from line-ending edge cases. Normalising at the skill's read boundary avoids them entirely.

**Alternatives considered**:
- **Separate Windows path-handling code (rejected)**: complexity without benefit.
- **Force LF in repo .gitattributes (rejected for target repos)**: we don't modify the target repo (Principle I); we normalise on read instead.

### Decision 6: Trigger phrases (FR-017)

**Decision**: `SKILL.md` frontmatter `description` field carries the full natural-language trigger vocabulary. The description includes phrases like "scout this repo", "scout this codebase", "what does this repo do", "what does this codebase do", "help me understand this repo", "I just inherited this repo", "give me a tour of this code", "give me a repo tour", "onboard me to this repo", "orient me to this codebase", etc.

**Rationale**: Claude Code's skill router matches user prompts against the `description` field; rich, varied phrasing in `description` maximises trigger reliability without requiring users to remember a specific incantation. FR-017 names a minimum subset; the actual implementation extends it.

### Decision 7: REPOSCOUT.md format codification

**Decision**: The exact format of `REPOSCOUT.md` (header fields, section structure, table schemas, Mermaid diagram requirement, replacement-note format) is codified in `contracts/reposcout-md-format.md`. `SKILL.md` references the contract by relative path and copies the essential templates inline so the model has them in context at write time.

**Rationale**: Treating the output format as a versioned contract makes regression testing meaningful and lets future contributors evolve the format with clear backward-compatibility tracking.

## Decisions explicitly deferred to /speckit-tasks

- Test naming conventions (subjective; will follow bats community idiom).
- Whether to include a Makefile or task runner (likely no — adds toolchain; defer for now).
- Whether to ship a JSON Schema for `REPOSCOUT.md` validation (probably no for v1; the contract is prose, not schema-validated).

## Decisions explicitly deferred to v2+

- Headless / CI invocation mode (current assumption: interactive only).
- Cloning a remote URL directly (current scope: user must clone first).
- Additional helper script ports (Python, PowerShell) — only if a real user request appears.
- Entropy-based secret detection.
- Diff-against-prior-REPOSCOUT.md mode for the rerun case (FR-009 currently just records a replacement note; future versions could show a diff).

## NEEDS CLARIFICATION

None outstanding. The three /speckit-clarify questions (Q1 substantive-question rule, Q2 large-repo behaviour, Q3 secrets policy) resolved all ambiguities the spec carried in.
