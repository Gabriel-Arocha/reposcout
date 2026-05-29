# Feature Specification: reposcout — Repository Briefing Skill

**Feature Branch**: `001-reposcout`

**Created**: 2026-05-29

**Status**: Draft

**Input**: User description: "reposcout is a Claude Code skill for engineers who have just inherited an unfamiliar codebase. The skill writes a single concise `REPOSCOUT.md` briefing covering Elevator, Stack & how to run it, Architecture map, Landmines, If you had to change X you'd touch, and Open questions for the previous team. It narrates six visible passes (inventory, map, hunt, trace, question, write) as it works. It must be reusable on any code repo regardless of language or framework, installable by a non-technical teammate in under 90 seconds without author help, produce no-fluff outputs, and never hallucinate file or symbol references that don't exist on disk."

## Clarifications

### Session 2026-05-29

- **Q**: What makes an Open Question "substantive"? **A**: A question is substantive iff it cannot be answered by reading the code on disk — it concerns intent, history, or decision rationale (not "what does this function do" or "where is X defined"). The skill MUST verify each candidate Open Question against this rule before including it. Propagated into FR-006.
- **Q**: How does the skill handle repositories that exceed the sampling threshold in FR-012 (which is expected to fire on a meaningful share of enterprise / legacy-modernisation engagements, not only on Chromium-class megamonoliths)? **A**: The skill MUST NOT refuse the briefing on the basis of repository size. It MUST always attempt, sample more aggressively as the repository grows, and state the sampling fidelity (e.g., "Analysis sampled ~12% of files") in the Elevator section so the reader knows how partial the briefing is. Refusal is the worst possible UX for the highest-value case (legacy onboarding); transparency over gatekeeping. Propagated into FR-012.
- **Q**: How does the skill handle potentially-sensitive files (`.env`, `secrets/`, `*.pem`, `*.key`, credentials, etc.) that it encounters in the analysed repository? **A**: Skip-by-pattern with surfacing in Open Questions. The skill defaults to defending the audience against accidental client-data exposure: it skips files matching a conservative secret-pattern list (without skipping safe variants like `.env.example`, `.env.sample`, `.env.template`), never reads their contents into the model, and surfaces their existence in the Open Questions section ("what's the deployment / secret-management story for the `.env` at the repo root?") without exposing contents. Codified in new FR-019; reflected in the privacy Assumption; new Edge Case added.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - First scout of an inherited repo (Priority: P1)

An engineer has just been handed a codebase they did not write. They open it in their editor, point Claude Code at the directory, and say "scout this repo." Within five minutes they have a `REPOSCOUT.md` at the repo root that tells them what the code does, how to run it, the 5–10 modules that actually matter, the landmines that will hurt them in week one, three realistic change scenarios with the files they'd touch, and a list of questions they should ask whoever wrote the code.

**Why this priority**: Core value. If this story does not deliver, nothing else in the skill is worth shipping. The "first three days lost to orientation" problem is the reason reposcout exists.

**Independent Test**: Point Claude Code at a publicly-cloned open-source repository the engineer has never read (e.g., a popular Python web framework). Say "scout this repo." Verify that `REPOSCOUT.md` is produced at the repo root, contains the six required sections, and that the engineer can name, using only `REPOSCOUT.md`, three specific files to open first to understand the codebase.

**Acceptance Scenarios**:

1. **Given** a freshly-cloned code repository with a project manifest and source code, **When** the user invokes the skill via a natural-language trigger phrase, **Then** the skill announces six narrated passes and writes a `REPOSCOUT.md` at the repository root containing all six required sections, each populated.
2. **Given** the produced `REPOSCOUT.md`, **When** the user inspects the Architecture map section, **Then** every module path listed in the table resolves to a real directory or file in the repository at the commit captured in the header.
3. **Given** the produced `REPOSCOUT.md`, **When** the user inspects the Landmines section, **Then** each entry cites a specific file path or symbol that exists in the repository, and the bite is described concretely (not as a generic warning that could apply to any codebase).
4. **Given** the produced `REPOSCOUT.md`, **When** the user inspects the Open Questions section, **Then** at least three substantive questions are present, each phrased for a handover conversation (questions about intent or history, not about what the code already shows).

---

### User Story 2 - Non-technical teammate installs and uses it without author help (Priority: P1)

A non-technical teammate watched the Monday demo. That afternoon they visit the public GitHub repository, follow the README, install the skill on their own machine, and produce a useful `REPOSCOUT.md` on a repository of their choosing — without contacting the demo author and without prior knowledge of how Claude Code skills work.

**Why this priority**: The deliverable is judged on whether a colleague can pick it up Monday afternoon and use it on a real engagement. If only the author can install or run reposcout, the demo failed regardless of how good the skill is. Reusability is therefore tied with Story 1 for P1.

**Independent Test**: A colleague with Claude Code installed but no prior reposcout knowledge opens the public README, follows the install steps, says "scout this repo" in a project folder of their choosing, and gets a usable `REPOSCOUT.md`. Total elapsed time from clicking the README link to a `REPOSCOUT.md` they consider useful: under 90 seconds for install, under 5 additional minutes for the first briefing.

**Acceptance Scenarios**:

1. **Given** a teammate with Claude Code installed and zero prior reposcout knowledge, **When** they follow only the README install steps, **Then** the skill becomes invocable within 90 seconds without any contact with the original author.
2. **Given** the skill is installed, **When** the teammate says "scout this repo" in any project folder on their machine, **Then** `REPOSCOUT.md` is produced and the six narrated passes are visible.
3. **Given** the README, **When** the teammate reads it, **Then** no step requires editing configuration files, setting environment variables, installing language toolchains, or knowing in advance what a "skill" or "trigger phrase" means in Claude Code.

---

### User Story 3 - Non-code directory, skill stops gracefully (Priority: P2)

A user accidentally invokes the skill in a directory that is not a code repository — a downloads folder, a document collection, an empty scratch directory. The skill says so plainly and stops, without inventing a briefing.

**Why this priority**: Trust. The single worst failure mode is producing a confident-sounding briefing for a directory that has no code in it. This story prevents that failure mode and is therefore essential to user trust, even though it is an edge case by volume.

**Independent Test**: Point the skill at three directories: an empty scratch directory, a folder containing only PDFs and images, and a folder containing only build artifacts (no source). For each, the skill must state plainly that the directory is not a code repository and refuse to produce `REPOSCOUT.md`.

**Acceptance Scenarios**:

1. **Given** a directory containing no project manifests and no recognisable source files, **When** the user invokes the skill, **Then** the skill reports that the directory is not a code repository and stops; no `REPOSCOUT.md` is created.
2. **Given** a directory containing only binary assets (no source code), **When** the user invokes the skill, **Then** the skill reports what it found, notes the directory is not a typical code repository, and either produces a short honest briefing about the assets or stops; in no case does it invent code structure that is not present.

---

### User Story 4 - Re-scout after material change (Priority: P3)

An engineer ran reposcout on a repository weeks ago. The repository has changed materially. They re-run reposcout and get a fresh briefing; the old briefing is replaced and the new file makes the replacement visible to the reader.

**Why this priority**: Reflects realistic long-term workflow (briefings go stale) but is not required for the demo or for first value delivery.

**Independent Test**: On a repository with an existing `REPOSCOUT.md`, modify the codebase non-trivially. Re-invoke the skill. Confirm the new `REPOSCOUT.md` has a single-line note at the top recording the date of replacement and the line count of the prior version.

**Acceptance Scenarios**:

1. **Given** a repository with an existing `REPOSCOUT.md` at the root, **When** the user re-invokes the skill, **Then** a fresh `REPOSCOUT.md` is written that includes a single-line note at the top recording the date of replacement and the line count of the prior file.

---

### Edge Cases

- **Monorepo with multiple sub-projects**: skill detects the sub-projects, focuses the briefing on the most-recently-changed sub-project (determined by git history), and surfaces the other sub-projects by name in the Elevator section and in Open Questions.
- **Polyglot repository** (e.g., Python backend + TypeScript frontend): both languages appear in the Stack section with a rough percentage split; the Architecture map shows the language boundary as a labelled edge.
- **Very large repository** (more than 10,000 files or more than 1,000,000 lines of code): skill samples rather than reading every file, and states the sampling rate in the Elevator section so the reader knows the briefing is partial.
- **Repository is not under git version control**: skill still produces a briefing, substitutes the directory name in place of git remote and SHA in the header, and states in the header that the target is not under git.
- **Repository with no obvious runnable entry-point** (e.g., a library): the Stack section names the library's primary public entry symbols instead of a CLI or server entry point.
- **User invokes from a non-existent or unreadable path**: skill verifies the path exists and is readable; if not, says so and stops.
- **Repository contains committed secrets** (e.g., a real `.env` file, certificates / keys, credentials JSON): skill skips files matching the secret patterns defined in FR-019 (their contents are never read into the model), surfaces their existence in the Open Questions section so the briefing acknowledges them, and continues with the rest of the analysis.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The skill MUST announce each of the six analysis passes (inventory, map, hunt, trace, question, write) to the user before that pass begins, in the form "Pass N/6: <verb>...".
- **FR-002**: The skill MUST write exactly one file per run: `REPOSCOUT.md` at the analysed repository's root directory.
- **FR-003**: The skill MUST NOT modify, delete, or rename any other file in the analysed repository, and MUST NOT execute git commands that change the analysed repository's state (no checkout, commit, fetch, pull, push, rebase, stash, branch creation, or configuration writes).
- **FR-004**: Every file path, module name, symbol, dependency name, and command cited in `REPOSCOUT.md` MUST resolve to a real artifact in the analysed repository at the commit captured in the header. Claims the skill cannot verify against the repository on disk MUST NOT be included in the briefing.
- **FR-005**: `REPOSCOUT.md` MUST contain the following six sections in this order: (1) Elevator, (2) Stack & how to run it, (3) Architecture map, (4) Landmines, (5) If you had to change X you'd touch…, (6) Open questions for the previous team.
- **FR-006**: The Open Questions section MUST contain at least 3 substantive questions phrased for a handover conversation, where "substantive" means a question that cannot be answered by reading the code on disk — it concerns intent, history, or decision rationale (see Clarifications). Questions whose answer is visible in the code MUST NOT count toward the threshold. A run that produces fewer than 3 substantive questions is a failed run; the skill MUST re-attempt or surface the deficiency rather than ship a thin section.
- **FR-007**: The skill MUST work on any code repository regardless of programming language, framework, project size, or project type (web service, library, CLI tool, ML notebook collection, infrastructure-as-code, polyglot monorepo, mobile app, embedded firmware). No per-repository configuration MUST be required for a usable first run.
- **FR-008**: When invoked against a directory containing no recognisable project manifest (e.g., a dependency declaration file in any common ecosystem) and no recognisable source code files, the skill MUST report that the directory is not a code repository and MUST NOT produce `REPOSCOUT.md`.
- **FR-009**: When an existing `REPOSCOUT.md` is present at the analysed repository's root, the skill MUST overwrite it and prepend a single-line note recording the replacement (replacement date in ISO format and the line count of the prior file).
- **FR-010**: When the analysed repository is a monorepo with multiple sub-projects, the skill MUST detect the sub-projects, focus the briefing on the most-recently-changed sub-project (determined by recent git history), and surface the existence of the other sub-projects in the Elevator section and in Open Questions.
- **FR-011**: When the analysed repository contains multiple programming languages, the skill MUST list all detected languages in the Stack section with a rough percentage split, and MUST represent the language boundary as a labelled edge in the Architecture map.
- **FR-012**: When the analysed repository contains more than 10,000 files or more than 1,000,000 lines of code, the skill MUST sample rather than read exhaustively, MUST state the sampling fidelity in the Elevator section (e.g., "Analysis sampled ~12% of files"), and MUST NOT refuse the briefing on the basis of repository size — the skill samples more aggressively as the repository grows rather than declining to run (see Clarifications).
- **FR-013**: When the analysed repository is not under git version control, the skill MUST still produce a briefing, substitute the directory name in place of git remote and SHA in the header, and state in the header that the target is not under git.
- **FR-014**: `REPOSCOUT.md` MUST NOT contain filler language. Phrases such as "modern", "robust", "well-engineered", "follows best practices", or any equivalent platitude MUST NOT appear. If a section would contain only filler, that section MUST instead say "Nothing notable here."
- **FR-015**: Installation MUST require no build step, no compilation, no language toolchain installation, and no editing of configuration files. The complete install MUST be achievable by a non-technical user, following only the README, in under 90 seconds.
- **FR-016**: The README's install instructions MUST fit on a single screen of standard width (no scrolling required on a 1080p display) and MUST NOT assume the reader knows in advance what a "skill", a "trigger phrase", or the skill installation location is — these MUST be explained inline in the README itself.
- **FR-017**: The skill MUST be triggerable by natural-language phrases including at minimum: "scout this repo", "what does this codebase do", "help me understand this repo", "I just inherited this repo", and "give me a tour of this code", in addition to direct skill invocation.
- **FR-018**: The skill MUST include only modules, files, and behaviors that materially matter to a new engineer in week one. Listing every directory or every file in the repository is forbidden; the skill MUST aggressively filter out the irrelevant.
- **FR-019**: The skill MUST NOT read into the model's context the contents of files matching common secret patterns. The skip list MUST include at minimum: `.env` (exact match — `.env.example`, `.env.sample`, and `.env.template` are NOT skipped and remain readable as informative template files), any file under a directory named `secrets/`, `*.pem`, `*.key`, `*.p12`, `*.pfx`, `credentials.*`, `service-account*.json`, and well-known SSH private-key names (`id_rsa`, `id_ed25519`, `id_ecdsa`, `id_dsa`). The skill MUST surface the existence of any skipped files in the Open Questions section (e.g., "What is the deployment / secret-management story for the `.env` and `secrets/` directory at the repo root?") without exposing their contents. The skill is NOT required to defend against secrets embedded inline in source code (e.g., a hardcoded API key inside a `.py` file); that risk remains with the user.

### Key Entities

- **Target Repository**: the code repository being analysed. Attributes: root path on local filesystem, git remote URL (optional), git commit SHA at run start (optional), set of detected programming languages, set of detected manifest files, set of detected sub-projects (for monorepos), total file count, total line count, sampling rate (optional, for very large repos).
- **Pass**: one of the six visible analysis stages. Attributes: index (1–6), verb name (inventory / map / hunt / trace / question / write), state (pending / running / completed / interrupted).
- **REPOSCOUT.md**: the single output briefing file. Attributes: header (run date, repo name, commit SHA, optional sampling rate, optional replacement note), six required sections in fixed order.
- **Open Question**: an individual entry in the Open Questions section. Attributes: question text phrased for a handover call, category (intent / history / convention / decision-rationale / unknown).
- **Landmine**: an individual entry in the Landmines section. Attributes: cited file path or symbol that exists in the repository, concrete description of how the landmine bites a newcomer in week one (not a generic warning).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A new engineer presented with an unfamiliar repository and a `REPOSCOUT.md` can complete a hand-traced "if I had to change X, I'd touch these files" walk using only the briefing, in under 10 minutes.
- **SC-002**: 100% of file paths, module names, and symbols cited in any produced `REPOSCOUT.md` resolve to real artifacts in the analysed repository at the commit captured in the header. Verification method: spot-check the first 10 cited references; all 10 MUST be resolvable.
- **SC-003**: A non-technical teammate, given only the public README link and a machine with Claude Code already installed, installs reposcout in under 90 seconds and produces their first `REPOSCOUT.md` on a repository of their choosing within an additional 5 minutes, with no contact with the original author.
- **SC-004**: The Open Questions section contains at least 3 substantive questions about intent or history on every successful run. Runs producing fewer questions are flagged and re-attempted by the skill rather than shipped as completed.
- **SC-005**: reposcout produces a useful briefing on at least 5 publicly-cloned repositories spanning different stacks (e.g., a Python web framework, a TypeScript application, a Go CLI tool, a Rust library, and a polyglot monorepo) without per-repository configuration.
- **SC-006**: From "scout this repo" to "REPOSCOUT.md written and visible to the user" takes under 5 minutes on a repository with fewer than 50,000 lines of code.
- **SC-007**: Zero produced `REPOSCOUT.md` outputs across a sample of 5 briefings contain forbidden filler phrases ("modern", "robust", "well-engineered", "follows best practices", or equivalents).

## Assumptions

- The analysed repository is on the user's local filesystem (a path on disk). Cloning remote URLs is out of scope for v1.
- The user is interactive with Claude Code (TUI, IDE extension, or equivalent surface). Headless or CI usage is out of scope for v1.
- "Non-technical teammate" means a colleague who has Claude Code installed and uses it for chat, but does not know in advance what a skill is, what a trigger phrase is, or where the skill installation directory lives.
- Supported operating systems for installation are macOS, Windows, and Linux. The skill itself (an instruction set for the model) is OS-agnostic; only helper scripts (if any) need cross-platform care.
- The skill MAY read the analysed repository's git history via non-mutating operations (e.g., `git log`, `git blame`, `git show`); these are not modifications and are explicitly permitted under the Read-Only principle.
- Privacy: contents of the analysed repository (except files matching the secret-pattern skip list defined in FR-019) may be sent to the model serving Claude Code for analysis. The user is assumed to have authorization to share the code being scouted. The skill defends the user against accidental exposure of committed secrets via FR-019's skip list, but is not required to defend against secrets embedded inline in source code (e.g., a hardcoded API key inside a `.py` file) — that risk remains with the user.
