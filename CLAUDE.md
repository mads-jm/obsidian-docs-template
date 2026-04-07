# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Repo Is

A reusable template for Obsidian-based project documentation. It provides a canonical vault structure, shell scripts for setup/validation/migration, and a full plugin bootstrap. Downstream projects copy this template, run `setup.sh`, and get a ready-to-use Obsidian vault that publishes to GitHub Pages.

## Key Scripts

All scripts require Bash (Git Bash on Windows). No build system, no tests, no linter.

- `setup.sh` — one-time parameterization of the template for a new project (renames vault dir, sets CNAME, replaces placeholders, configures export path)
- `validate.sh <project-root>` — read-only audit of a vault against canonical structure, outputs `[PASS]`/`[MISS]`/`[WARN]`/`[EXTRA]` tags
- `migrate.sh <project-root> [--dry-run|--yes]` — additive-only structural alignment (never deletes or renames existing content)
- `lib/common.sh` — shared definitions sourced by validate and migrate; **this is the single source of truth** for canonical structure

## Architecture

The critical relationship: `lib/common.sh` defines arrays (`EXPECTED_DIRS`, `EXPECTED_INDEX_FILES`, `EXPECTED_PLUGINS`, `EXPECTED_SNIPPETS`, `EXPECTED_BASE_FILES`) that both `validate.sh` and `migrate.sh` consume. When extending the template (adding a directory, plugin, or index file), update `common.sh` first — both scripts pick up changes automatically.

`common.sh` also provides checker functions (`check_dirs`, `check_index_files`, `check_plugins`, etc.) that populate result arrays (`MISSING_*`, `PRESENT_*`, `NON_CANONICAL`). The scripts iterate these arrays for reporting and action.

Index `.md` files live in their respective content directories (e.g. `01 concepts/CONCEPTS.md`), not in `00 index/`. The `INDEX_FILE_DIR` associative array in `common.sh` maps each index filename to its target directory. `00 index/` only houses `.base` view files and `BACKLOG.kanban.md`.

## Extending the Template

To add a new canonical directory:
1. Add to `EXPECTED_DIRS` in `lib/common.sh`
2. Create the directory in `TEMPLATE - docs/` (use `.gitkeep` only if it has no index file)
3. Add an index entry to `EXPECTED_INDEX_FILES`, `INDEX_FILE_DIR`, `INDEX_STUB_HEADING`, and `INDEX_STUB_DESC` maps
4. Create the index `.md` file in the content directory (e.g. `TEMPLATE - docs/01 concepts/CONCEPTS.md`)
5. Optionally add a `.base` file to `EXPECTED_BASE_FILES` and create it in `TEMPLATE - docs/00 index/`
6. Add a color group in `.obsidian/graph.json`
7. Add an icon assignment in `.obsidian/plugins/obsidian-icon-folder/data.json`

To add a new canonical plugin:
1. Add to `EXPECTED_PLUGINS` in `lib/common.sh`
2. Copy the plugin directory into `TEMPLATE - docs/.obsidian/plugins/`
3. Add to `TEMPLATE - docs/.obsidian/community-plugins.json`

## Windows / Path Handling

This repo is developed on Windows with Git Bash. Scripts use `pwd -W` (Windows absolute path) with fallback to `pwd`. The export path in `webpage-html-export/data.json` uses double-backslash JSON encoding (`D:\\dev\\mads\\...`). Be aware of this when modifying path-handling logic in `setup.sh`.

## Things to Never Do

- Don't edit plugin `main.js` or `styles.css` files — these are upstream plugin bundles, committed as bootstraps
- Don't make `migrate.sh` delete or rename existing user content — it is additive-only by design
- Don't modify `validate.sh` to auto-fix anything — it is strictly read-only
