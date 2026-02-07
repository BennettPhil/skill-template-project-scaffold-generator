---
name: template-project-scaffold-generator
description: Generate language-aware project scaffolds from simple type/language templates.
version: 0.1.0
license: Apache-2.0
---

# Template Project Scaffold Generator

## Purpose

Create starter project structures for `cli`, `web-api`, and `library` projects across Node.js, Python, and Go from a single command.

## Contract

Behavioral guarantees defined by `scripts/test.sh`:

- Dry-run prints deterministic scaffold plans.
- Real generation writes expected files and reports `files_written`.
- `--minimal` excludes CI/license/contributing/editorconfig files.
- JSON mode includes structured metadata fields.
- Invalid arguments and unsupported options fail with non-zero exit codes and clear messages.

## Inputs

- Required:
  - `--type <cli|web-api|library>`
  - `--language <node|python|go>`
  - `--name <project-name>`
- Optional:
  - `--output <path>`
  - `--dry-run`
  - `--format <text|json>`
  - `--minimal`
  - `--force`

## Outputs

- Dry-run:
  - Human-readable plan or JSON descriptor.
- Generation:
  - Files/directories written to output path.
  - Summary lines:
    - `Created project scaffold`
    - `path: <output>`
    - `files_written: <count>`

## Error Handling

- Missing required flags: exit `1`
- Unknown argument: exit `2`
- Unsupported type/language/format: exit `1`
- Non-empty output directory without `--force`: exit `1`

## Testing

Run:

```bash
./scripts/test.sh
```

Expected:

- Happy path, edge-case, and error-case checks all pass.
- If a test fails, fix implementation first and re-run tests.
