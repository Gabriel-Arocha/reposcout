<!--
Sync Impact Report
==================
Version: TEMPLATE -> 1.0.0 (initial ratification)

Principles ratified:
- I.   Read-Only
- II.  Every Claim Cites Real Files
- III. Uncertainty Over Bluffing
- IV.  Six Visible Passes
- V.   Respect the Repo's Git History and Branching
- VI.  Fix the Skill, Never the Output

Sections added:
- Development Workflow
- Governance

Templates checked for cross-references:
- .specify/templates/plan-template.md - OK (Constitution Check section
  references constitution dynamically via "[Gates determined based on
  constitution file]"; no hardcoded principle names to update).
- .specify/templates/spec-template.md - deferred (will review during
  /speckit-specify run; no immediate conflict expected).
- .specify/templates/tasks-template.md - deferred (will review during
  /speckit-tasks run; TDD-for-helpers expectation flows in naturally).

Follow-up TODOs:
- None at ratification. Future runs of /speckit-plan and /speckit-tasks
  must re-validate against these principles; deviations require either
  spec revision or a constitutional amendment.
-->

# reposcout Constitution

## Core Principles

### I. Read-Only

The skill MUST write exactly one file: `REPOSCOUT.md` at the analysed repo's
root. It MUST NOT modify, delete, or rename any other file in the target
codebase. It MUST NOT run git commands that change the target repo's state
(no checkout, commit, fetch, pull, push, rebase, stash, branch creation, or
configuration writes). The target repo MUST be on disk in the same state on
the way out as it was on the way in.

Rationale: trust floor. A scout that damages the terrain isn't a scout.
Users hand this skill an unfamiliar codebase they may not have permission
to alter; the skill cannot be the thing that breaks their working tree.

### II. Every Claim Cites Real Files

Every section of REPOSCOUT.md MUST reference real files, paths, or symbols
that exist in the analysed repo. If a claim cannot be tied to something on
disk, it MUST NOT be included. Inventing module names, fabricating "common
patterns," or describing structure that isn't there is a failure mode, not
concision.

Rationale: the briefing has to be actionable in the first hour someone
reads it. A made-up file path wastes that hour and erodes trust in
everything else the briefing says.

### III. Uncertainty Over Bluffing

AI tools bluff. They write confident prose about codebases they only
half-understand, and the prose reads fine until someone tries to act on it.
The Open Questions section is the guardrail against that. Anything the
skill cannot answer from the code itself - intent, history, why a choice
was made over an obvious alternative - MUST go in Open Questions, phrased
for a handover call. A REPOSCOUT.md with fewer than 3 substantive Open
Questions is a failed run, not a polished one.

Rationale: this is the differentiator. Most AI repo-explainers smooth over
uncertainty into plausible prose. Surfacing it is the entire point of this
skill, and the room judges the output on whether it admits what it does
not know.

### IV. Six Visible Passes

The skill MUST run in six passes - inventory, map, hunt, trace, question,
write - and MUST announce each pass to the user before starting it
("Pass N/6: <verb>..."). The user MUST be able to watch each pass land and
interrupt one that is going wrong. Silent multi-step generation is
forbidden.

Rationale: narration is the antidote to confident bluffing. If the user
can see Pass 4 going off the rails they can stop it; if the whole run
happens silently they only see the polished bluff at the end.

### V. Respect the Repo's Git History and Branching

The skill MUST NOT rewrite, reorder, squash, or tidy the target repo's
git history. It MUST NOT create branches, switch branches, or change which
commit is checked out. When describing the repo's workflow - gitflow,
trunk-based, release-train, feature-branch, or anything else - the skill
MUST report what it observes and MUST NOT suggest the repo adopt a
different convention.

Rationale: conventions in use are evidence to surface in the briefing,
not problems to solve. The skill is a guest in the repo. A guest does
not rearrange the furniture.

### VI. Fix the Skill, Never the Output

When a run produces a weak section, the correction MUST be made to
`SKILL.md` so every future run improves. Hand-patching a single
`REPOSCOUT.md` is forbidden as a quality response. Editing an output
artifact treats a symptom; updating the skill treats the cause.

Rationale: a skill that only ever works on the most recent run is a script
in disguise. Fixing upstream is what makes the skill get better the more
it is used, which is what makes it worth installing across a team.

## Development Workflow

### Test-First on Helpers

Helper scripts (e.g., `inventory.sh`) MUST follow Red-Green-Refactor:
tests written first, demonstrated to fail, then implementation written
until tests pass. Per the `superpowers:test-driven-development` skill.
Production code without a failing test that motivated it is a process
violation.

### Spec-Kit Drives the Build

All build phases MUST go through spec-kit: Constitution -> spec -> clarify
-> plan -> tasks -> implement. Phases MUST NOT be skipped. Each phase's
artifact (`spec.md`, `plan.md`, `tasks.md`) is the input to the next
phase and the evidence the prior phase was actually done.

### Ship the Supporting Work

The shipped repo MUST include: `SKILL.md`, helper script(s), `README.md`,
`LICENSE`, and at least one runnable example (a generated `REPOSCOUT.md`
from a public repo, committed under `examples/`). A colleague MUST be
able to install reposcout into `~/.claude/skills/` and produce their
first REPOSCOUT.md in under 90 seconds from the README alone, with no
access to the original author.

## Governance

This constitution supersedes implementation conventions. Any spec, plan,
or code that conflicts with a principle MUST either be revised to comply
or formally amend the constitution.

Amendments MUST include:
- A semantic version bump (MAJOR for backward-incompatible principle
  removal or redefinition; MINOR for new principles or material
  expansions; PATCH for clarifications and wording fixes).
- A one-line entry in the Sync Impact Report at the top of this file.
- A reference in the spec or plan that motivated the amendment.

Compliance review: every PR that introduces new code, templates, or
skill instructions MUST be evaluated against the principles before
merge. Violations either get fixed or get an amendment - they do not
get waved through.

**Version**: 1.0.0 | **Ratified**: 2026-05-29 | **Last Amended**: 2026-05-29
