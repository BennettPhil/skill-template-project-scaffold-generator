#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUN="$SCRIPT_DIR/run.sh"

PASS=0
FAIL=0
TOTAL=0

pass() { PASS=$((PASS + 1)); TOTAL=$((TOTAL + 1)); echo "  PASS: $1"; }
fail() { FAIL=$((FAIL + 1)); TOTAL=$((TOTAL + 1)); echo "  FAIL: $1 -- $2"; }

assert_eq() {
  local description="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    pass "$description"
  else
    fail "$description" "expected '$expected', got '$actual'"
  fi
}

assert_exit_code() {
  local description="$1" expected_code="$2"
  shift 2
  set +e
  "$@" >/dev/null 2>&1
  local actual_code=$?
  set -e
  if [ "$expected_code" -eq "$actual_code" ]; then
    pass "$description"
  else
    fail "$description" "expected exit code $expected_code, got $actual_code"
  fi
}

assert_cmd_contains() {
  local description="$1" needle="$2"
  shift 2
  set +e
  local out
  out="$("$@" 2>&1)"
  local code=$?
  set -e
  if [ $code -ne 0 ] && [ $code -ne 1 ] && [ $code -ne 2 ]; then
    fail "$description" "unexpected exit code $code: $out"
    return
  fi
  if echo "$out" | grep -Fq "$needle"; then
    pass "$description"
  else
    fail "$description" "output does not contain '$needle': $out"
  fi
}

assert_contains_text() {
  local description="$1" needle="$2" haystack="$3"
  if echo "$haystack" | grep -Fq -- "$needle"; then
    pass "$description"
  else
    fail "$description" "output does not contain '$needle': $haystack"
  fi
}

echo "Running tests for: template-project-scaffold-generator"
echo "================================"

TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT

echo ""
echo "Happy path:"

expected_plan=$'Scaffold plan\nname: demo-cli\ntype: cli\nlanguage: python\noutput: ./demo-cli\nfiles:\n- README.md\n- pyproject.toml\n- src/demo_cli/__init__.py\n- src/demo_cli/cli.py\n- tests/test_smoke.py\n- .gitignore\n- .github/workflows/ci.yml\n- LICENSE\n- CONTRIBUTING.md\n- .editorconfig'
actual_plan="$(cd "$TMPDIR" && "$RUN" --type cli --language python --name demo-cli --dry-run)"
assert_eq "prints expected dry-run plan for python cli" "$expected_plan" "$actual_plan"

actual_create="$(cd "$TMPDIR" && "$RUN" --type web-api --language node --name orders-api --output ./orders-api --force)"
expected_create=$'Created project scaffold\npath: ./orders-api\nfiles_written: 10'
assert_eq "creates node web-api scaffold with expected summary" "$expected_create" "$actual_create"

echo ""
echo "Edge cases:"

actual_minimal="$(cd "$TMPDIR" && "$RUN" --type library --language go --name mini-kit --dry-run --minimal)"
assert_contains_text "minimal mode includes gitignore in output" "- .gitignore" "$actual_minimal"
if echo "$actual_minimal" | grep -Fq ".github/workflows/ci.yml"; then
  fail "minimal mode excludes ci workflow" "unexpected ci workflow in output"
else
  pass "minimal mode excludes ci workflow"
fi

actual_json="$(cd "$TMPDIR" && "$RUN" --type cli --language node --name rel-tool --dry-run --format json)"
assert_contains_text "json format includes language field" "\"language\":\"node\"" "$actual_json"

echo ""
echo "Error cases:"

assert_exit_code \
  "fails with missing required args" \
  1 \
  "$RUN" --type cli --language node

assert_exit_code \
  "fails for unsupported language" \
  1 \
  "$RUN" --type cli --language ruby --name bad

mkdir -p "$TMPDIR/existing"
echo "occupied" >"$TMPDIR/existing/file.txt"
assert_exit_code \
  "fails when output exists without force" \
  1 \
  bash -lc "cd '$TMPDIR' && '$RUN' --type library --language go --name collision --output ./existing"

assert_cmd_contains \
  "prints explicit collision message" \
  "Output directory exists and is not empty" \
  bash -lc "cd '$TMPDIR' && '$RUN' --type library --language go --name collision --output ./existing"

assert_exit_code \
  "fails with usage error for unknown argument" \
  2 \
  "$RUN" --wat

echo ""
echo "================================"
echo "Results: $PASS passed, $FAIL failed, $TOTAL total"
[ "$FAIL" -eq 0 ] || exit 1
