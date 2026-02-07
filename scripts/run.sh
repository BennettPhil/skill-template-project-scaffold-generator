#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./scripts/run.sh --type <cli|web-api|library> --language <node|python|go> --name <project-name> [options]

Options:
  --output <path>       Output directory (default: ./<name>)
  --dry-run             Print scaffold plan and exit
  --format <text|json>  Output format for dry-run (default: text)
  --minimal             Exclude CI/license/contributing/editor config files
  --force               Overwrite non-empty output directory
  -h, --help            Show this help
EOF
}

die() {
  echo "$1" >&2
  exit "${2:-1}"
}

TYPE=""
LANGUAGE=""
NAME=""
OUTPUT=""
DRY_RUN=0
FORMAT="text"
MINIMAL=0
FORCE=0

while [ $# -gt 0 ]; do
  case "$1" in
    --type)
      [ $# -ge 2 ] || die "Missing value for --type" 2
      TYPE="$2"
      shift 2
      ;;
    --language)
      [ $# -ge 2 ] || die "Missing value for --language" 2
      LANGUAGE="$2"
      shift 2
      ;;
    --name)
      [ $# -ge 2 ] || die "Missing value for --name" 2
      NAME="$2"
      shift 2
      ;;
    --output)
      [ $# -ge 2 ] || die "Missing value for --output" 2
      OUTPUT="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --format)
      [ $# -ge 2 ] || die "Missing value for --format" 2
      FORMAT="$2"
      shift 2
      ;;
    --minimal)
      MINIMAL=1
      shift
      ;;
    --force)
      FORCE=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

[ -n "$TYPE" ] || die "Missing required flag: --type" 1
[ -n "$LANGUAGE" ] || die "Missing required flag: --language" 1
[ -n "$NAME" ] || die "Missing required flag: --name" 1

case "$TYPE" in
  cli|web-api|library) ;;
  *) die "Unsupported project type: $TYPE (supported: cli, web-api, library)" 1 ;;
esac

case "$LANGUAGE" in
  node|python|go) ;;
  *) die "Unsupported language: $LANGUAGE (supported: node, python, go)" 1 ;;
esac

case "$FORMAT" in
  text|json) ;;
  *) die "Unsupported format: $FORMAT (supported: text, json)" 1 ;;
esac

if [ -z "$OUTPUT" ]; then
  OUTPUT="./$NAME"
fi

pkg_name="$(echo "$NAME" | tr '-' '_' | tr '[:upper:]' '[:lower:]')"

files=()
files+=("README.md")
case "$LANGUAGE" in
  node) files+=("package.json") ;;
  python) files+=("pyproject.toml") ;;
  go) files+=("go.mod") ;;
esac

case "$TYPE:$LANGUAGE" in
  cli:python) files+=("src/${pkg_name}/__init__.py" "src/${pkg_name}/cli.py") ;;
  cli:node) files+=("src/index.js" "bin/${NAME}.js") ;;
  cli:go) files+=("cmd/${NAME}/main.go" "internal/app/app.go") ;;
  web-api:python) files+=("src/${pkg_name}/app.py" "src/${pkg_name}/routes.py") ;;
  web-api:node) files+=("src/server.js" "src/routes/index.js") ;;
  web-api:go) files+=("cmd/server/main.go" "internal/http/router.go") ;;
  library:python) files+=("src/${pkg_name}/__init__.py") ;;
  library:node) files+=("src/index.js") ;;
  library:go) files+=("pkg/${pkg_name}/${pkg_name}.go" "pkg/${pkg_name}/doc.go") ;;
esac

case "$LANGUAGE" in
  node) files+=("tests/test_smoke.js") ;;
  python) files+=("tests/test_smoke.py") ;;
  go) files+=("tests/test_smoke.go") ;;
esac

files+=(".gitignore")
if [ "$MINIMAL" -eq 0 ]; then
  files+=(".github/workflows/ci.yml" "LICENSE" "CONTRIBUTING.md" ".editorconfig")
fi

print_text() {
  echo "Scaffold plan"
  echo "name: $NAME"
  echo "type: $TYPE"
  echo "language: $LANGUAGE"
  echo "output: $OUTPUT"
  echo "files:"
  for f in "${files[@]}"; do
    echo "- $f"
  done
}

print_json() {
  printf '{"name":"%s","type":"%s","language":"%s","output":"%s","dry_run":true,"files":[' "$NAME" "$TYPE" "$LANGUAGE" "$OUTPUT"
  for i in "${!files[@]}"; do
    [ "$i" -eq 0 ] || printf ','
    printf '"%s"' "${files[$i]}"
  done
  printf ']}\n'
}

if [ "$DRY_RUN" -eq 1 ]; then
  if [ "$FORMAT" = "json" ]; then
    print_json
  else
    print_text
  fi
  exit 0
fi

if [ -d "$OUTPUT" ]; then
  if [ "$(find "$OUTPUT" -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ')" -gt 0 ] && [ "$FORCE" -eq 0 ]; then
    die "Output directory exists and is not empty: $OUTPUT (use --force)" 1
  fi
else
  mkdir -p "$OUTPUT"
fi

write_file() {
  local rel="$1"
  local path="$OUTPUT/$rel"
  mkdir -p "$(dirname "$path")"
  case "$rel" in
    README.md) printf "# %s\n\nGenerated scaffold.\n" "$NAME" >"$path" ;;
    package.json) printf "{\n  \"name\": \"%s\"\n}\n" "$NAME" >"$path" ;;
    pyproject.toml) printf "[project]\nname = \"%s\"\n" "$NAME" >"$path" ;;
    go.mod) printf "module %s\n\ngo 1.22\n" "$NAME" >"$path" ;;
    .gitignore) printf ".DS_Store\nbuild/\n" >"$path" ;;
    .github/workflows/ci.yml) printf "name: ci\non: [push]\n" >"$path" ;;
    LICENSE) printf "Apache-2.0\n" >"$path" ;;
    CONTRIBUTING.md) printf "# Contributing\n" >"$path" ;;
    .editorconfig) printf "root = true\n" >"$path" ;;
    *) printf "generated\n" >"$path" ;;
  esac
}

for f in "${files[@]}"; do
  write_file "$f"
done

echo "Created project scaffold"
echo "path: $OUTPUT"
echo "files_written: ${#files[@]}"
