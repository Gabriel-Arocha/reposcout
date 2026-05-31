#!/usr/bin/env bash
# Shared utilities for tests/inventory.bats.
#
# Conventions:
#   REPO_ROOT     reposcout repository root (where inventory.sh lives once built)
#   FIXTURES_DIR  tests/fixtures (where the synthetic fixtures live)
#   INVENTORY_SH  absolute path to inventory.sh at the repo root
#
# Bats runs each @test in a subshell, so these vars are recomputed each time.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
FIXTURES_DIR="${REPO_ROOT}/tests/fixtures"
INVENTORY_SH="${REPO_ROOT}/inventory.sh"

# Invoke inventory.sh on a target path; captures stdout/stderr separately.
# Bats's `run --separate-stderr` puts stdout in $output and stderr in $stderr,
# and sets $status to the exit code.
#
# Usage: run_inventory <target-path>
run_inventory() {
  local target="$1"
  run --separate-stderr bash "${INVENTORY_SH}" "${target}"
}

# Absolute path to a named fixture directory under tests/fixtures/.
# Usage: fixture <name>     # e.g., fixture single-python
fixture() {
  local name="$1"
  echo "${FIXTURES_DIR}/${name}"
}

# Skip a test if Python 3 isn't available. Our test helpers parse JSON via
# python3 because that's the most portable JSON parser in tests (bash itself
# cannot parse JSON safely). Note: inventory.sh's IMPLEMENTATION does NOT
# depend on python3 — only the tests do. This keeps the 90-second non-techy
# install dependency-free for end users.
require_python3() {
  if ! command -v python3 >/dev/null 2>&1; then
    skip "python3 required by test helpers (not by inventory.sh itself)"
  fi
}

# Assert that the JSON document on stdin is parseable.
# Usage: printf '%s' "$output" | assert_valid_json
assert_valid_json() {
  python3 -m json.tool >/dev/null 2>&1
}

# Assert that a top-level JSON field equals an expected value.
# Usage: assert_json_field "$output" total_files 832
assert_json_field() {
  local json="$1"
  local key="$2"
  local expected="$3"
  local actual
  actual="$(printf '%s' "$json" | python3 -c "
import json, sys
d = json.load(sys.stdin)
print(d.get('$key'))
" 2>/dev/null || true)"
  if [ "$actual" != "$expected" ]; then
    echo "expected $key=$expected, got $actual" >&2
    return 1
  fi
}

# Assert that a JSON array field contains a value. For arrays of objects,
# matches the 'name' or 'path' attribute; for arrays of scalars, matches
# the value directly.
# Usage: assert_json_array_contains "$output" "languages" "Python"
#
# Note: implementation uses `python3 -c '<code>' arg1 arg2` (NOT heredoc-on-
# stdin); piping JSON via stdin AND using `python3 - <<EOF` for the code
# silently discards the pipe because the heredoc wins as stdin.
assert_json_array_contains() {
  local json="$1"
  local array_key="$2"
  local needle="$3"
  printf '%s' "$json" | python3 -c '
import json, sys
d = json.load(sys.stdin)
arr = d.get(sys.argv[1], [])

def hit(item):
    if isinstance(item, dict):
        return item.get("name") == sys.argv[2] or item.get("path") == sys.argv[2]
    return item == sys.argv[2]

sys.exit(0 if any(hit(x) for x in arr) else 1)
' "$array_key" "$needle"
}

# Assert that a JSON array field does NOT contain a value.
# Usage: assert_json_array_excludes "$output" "skipped_secret_files" ".env.example"
assert_json_array_excludes() {
  local json="$1"
  local array_key="$2"
  local needle="$3"
  if assert_json_array_contains "$json" "$array_key" "$needle" 2>/dev/null; then
    echo "expected $array_key to exclude $needle, but it was present" >&2
    return 1
  fi
}

# Extract a top-level JSON field's value to stdout (for further bash use).
# Usage: count="$(json_field "$output" total_files)"
json_field() {
  local json="$1"
  local key="$2"
  printf '%s' "$json" | python3 -c "
import json, sys
d = json.load(sys.stdin)
print(d.get('$key'))
"
}

# Extract the length of a top-level JSON array.
# Usage: n="$(json_array_len "$output" languages)"
json_array_len() {
  local json="$1"
  local key="$2"
  printf '%s' "$json" | python3 -c "
import json, sys
d = json.load(sys.stdin)
print(len(d.get('$key', [])))
"
}
