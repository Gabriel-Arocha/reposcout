#!/usr/bin/env bats
# Tests for inventory.sh — Repository structural inventory helper.
#
# Per the constitution's Test-First-on-Helpers rule, these tests are written
# and demonstrated to FAIL before inventory.sh is implemented (TDD red phase).
# Once the tests are all green, no inventory.sh change ships without an
# accompanying test.
#
# Contract: specs/001-reposcout/contracts/inventory-sh-contract.md
# Spec FRs exercised here: FR-002, FR-004, FR-007, FR-008, FR-011, FR-012,
# FR-019, plus the constitution's Principle I (Read-Only).

bats_require_minimum_version 1.5.0
load 'helpers/bats-helpers'

# =============================================================================
# Group 1 — Invocation contract (T010)
# =============================================================================

@test "exits 64 with usage on stderr when no argument is given" {
  run --separate-stderr bash "${INVENTORY_SH}"
  [ "$status" -eq 64 ]
  [[ "$stderr" == *"usage:"* ]]
}

@test "exits 2 with 'target path does not exist' when path is missing" {
  run_inventory "/definitely/does/not/exist/here/$$"
  [ "$status" -eq 2 ]
  [[ "$stderr" == *"target path does not exist"* ]]
}

@test "exits 5 with 'target path is not a directory' when given a regular file" {
  local tmpfile
  tmpfile="$(mktemp)"
  run_inventory "$tmpfile"
  [ "$status" -eq 5 ]
  [[ "$stderr" == *"target path is not a directory"* ]]
  rm -f "$tmpfile"
}

@test "exits 0 on success with a known good fixture" {
  run_inventory "$(fixture single-python)"
  [ "$status" -eq 0 ]
}

@test "emits valid JSON to stdout on success" {
  require_python3
  run_inventory "$(fixture single-python)"
  [ "$status" -eq 0 ]
  printf '%s' "$output" | assert_valid_json
}

@test "emits schema_version: 1 in the JSON output" {
  require_python3
  run_inventory "$(fixture single-python)"
  [ "$status" -eq 0 ]
  local v
  v="$(json_field "$output" schema_version)"
  [ "$v" = "1" ]
}

# =============================================================================
# Group 2 — empty-dir fixture (T011)
# =============================================================================

@test "empty-dir: total_files is 0 or 1 (only .gitkeep at most)" {
  require_python3
  run_inventory "$(fixture empty-dir)"
  [ "$status" -eq 0 ]
  local n
  n="$(json_field "$output" total_files)"
  [ "$n" -le 1 ]
}

@test "empty-dir: languages array is empty" {
  require_python3
  run_inventory "$(fixture empty-dir)"
  [ "$status" -eq 0 ]
  local n
  n="$(json_array_len "$output" languages)"
  [ "$n" -eq 0 ]
}

@test "empty-dir: manifests array is empty" {
  require_python3
  run_inventory "$(fixture empty-dir)"
  [ "$status" -eq 0 ]
  local n
  n="$(json_array_len "$output" manifests)"
  [ "$n" -eq 0 ]
}

@test "empty-dir: sub_projects array is empty" {
  require_python3
  run_inventory "$(fixture empty-dir)"
  [ "$status" -eq 0 ]
  local n
  n="$(json_array_len "$output" sub_projects)"
  [ "$n" -eq 0 ]
}

# =============================================================================
# Group 3 — single-python fixture (T012)
# =============================================================================

@test "single-python: detects Python with >= 90% language share" {
  require_python3
  run_inventory "$(fixture single-python)"
  [ "$status" -eq 0 ]
  printf '%s' "$output" | python3 -c '
import json, sys
d = json.load(sys.stdin)
py = [l for l in d["languages"] if l["name"] == "Python"]
assert py, "Python not in languages: " + repr(d["languages"])
assert py[0]["percent"] >= 90, repr(py[0])
'
}

@test "single-python: manifests includes pyproject.toml" {
  require_python3
  run_inventory "$(fixture single-python)"
  assert_json_array_contains "$output" "manifests" "pyproject.toml"
}

@test "single-python: entry_point_candidates includes src/main.py" {
  require_python3
  run_inventory "$(fixture single-python)"
  assert_json_array_contains "$output" "entry_point_candidates" "src/main.py"
}

@test "single-python: total_files >= 3" {
  require_python3
  run_inventory "$(fixture single-python)"
  local n
  n="$(json_field "$output" total_files)"
  [ "$n" -ge 3 ]
}

# =============================================================================
# Group 4 — polyglot fixture (T013)
# =============================================================================

@test "polyglot: detects both Python and TypeScript, each >= 10% share" {
  require_python3
  run_inventory "$(fixture polyglot-ts-py)"
  [ "$status" -eq 0 ]
  printf '%s' "$output" | python3 -c '
import json, sys
d = json.load(sys.stdin)
langs = {l["name"]: l["percent"] for l in d["languages"]}
assert langs.get("Python", 0) >= 10, langs
assert langs.get("TypeScript", 0) >= 10, langs
'
}

@test "polyglot: manifests includes both pyproject.toml and package.json" {
  require_python3
  run_inventory "$(fixture polyglot-ts-py)"
  assert_json_array_contains "$output" "manifests" "pyproject.toml"
  assert_json_array_contains "$output" "manifests" "package.json"
}

# =============================================================================
# Group 5 — monorepo fixture (T014)
# =============================================================================
# Test setup pre-mutates filesystem mtimes so 'most-recently-modified'
# detection works even when the fixture itself is not under git. The
# fixture is committed in git but inventory.sh sees only filesystem mtime
# unless the analysed dir is itself a git repo with its own log.

setup_monorepo_mtimes() {
  local mr
  mr="$(fixture monorepo)"
  # Older: web (2 days ago)
  find "$mr/packages/web" -type f ! -name ".gitkeep" -exec touch -d "2 days ago" {} \;
  # Newer: api (now)
  find "$mr/packages/api" -type f ! -name ".gitkeep" -exec touch {} \;
}

@test "monorepo: sub_projects contains exactly 2 entries (packages/api and packages/web)" {
  require_python3
  setup_monorepo_mtimes
  run_inventory "$(fixture monorepo)"
  [ "$status" -eq 0 ]
  local n
  n="$(json_array_len "$output" sub_projects)"
  [ "$n" -eq 2 ]
  assert_json_array_contains "$output" "sub_projects" "packages/api"
  assert_json_array_contains "$output" "sub_projects" "packages/web"
}

@test "monorepo: packages/api is more-recently-modified than packages/web" {
  require_python3
  setup_monorepo_mtimes
  run_inventory "$(fixture monorepo)"
  [ "$status" -eq 0 ]
  printf '%s' "$output" | python3 -c '
import json, sys
d = json.load(sys.stdin)
sp = {x["path"]: x.get("last_modified", "") for x in d.get("sub_projects", [])}
api = sp.get("packages/api", "")
web = sp.get("packages/web", "")
assert api and web, "missing entries: " + repr(sp)
assert api > web, "expected api (" + str(api) + ") > web (" + str(web) + ")"
'
}

# =============================================================================
# Group 6 — secret-pattern skip list (FR-019) (T015)
# =============================================================================

@test "secret-skip: .env contents never appear in output; path appears in skipped_secret_files" {
  require_python3
  local scratch
  scratch="$(mktemp -d)"

  # Plant secret-pattern files with sentinel contents:
  echo "SUPER_SECRET_DO_NOT_LEAK_42" > "$scratch/.env"
  mkdir -p "$scratch/secrets"
  echo "-----BEGIN RSA PRIVATE KEY-----" > "$scratch/secrets/key.pem"

  # Safe template file — MUST NOT be in skip list:
  echo "MY_PUBLIC_TEMPLATE=value" > "$scratch/.env.example"

  # Need a manifest and a source file so it's recognised as a code repo:
  cat > "$scratch/pyproject.toml" <<'TOML'
[project]
name = "scratch"
version = "0.0.1"
TOML
  echo "print('hi')" > "$scratch/main.py"

  run_inventory "$scratch"
  [ "$status" -eq 0 ]

  # Sentinel contents MUST NOT appear in stdout:
  [[ "$output" != *"SUPER_SECRET_DO_NOT_LEAK_42"* ]]
  [[ "$output" != *"BEGIN RSA PRIVATE KEY"* ]]

  # .env and secrets/key.pem MUST appear in skipped_secret_files:
  assert_json_array_contains "$output" "skipped_secret_files" ".env"
  assert_json_array_contains "$output" "skipped_secret_files" "secrets/key.pem"

  # .env.example is a safe template — MUST NOT be skipped:
  assert_json_array_excludes "$output" "skipped_secret_files" ".env.example"

  rm -rf "$scratch"
}

# =============================================================================
# Group 7 — Performance contract (T016)
# =============================================================================
# Off by default (large fixture generation is expensive). Opt in with
# RUN_PERF_TESTS=1 in the environment.

@test "performance: small fixture runs in under 2 seconds (opt-in)" {
  if [ "${RUN_PERF_TESTS:-}" != "1" ]; then
    skip "perf tests off; set RUN_PERF_TESTS=1 to enable"
  fi
  local start end elapsed
  start="$(date +%s)"
  run_inventory "$(fixture polyglot-ts-py)"
  end="$(date +%s)"
  elapsed=$((end - start))
  [ "$status" -eq 0 ]
  [ "$elapsed" -lt 2 ]
}
