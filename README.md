# Obsidian Documentation Template

A reusable template for project documentation using [Obsidian](https://obsidian.md) and GitHub Pages. Designed to be embedded inside project repositories.

## Philosophy

- **Zettelkasten-inspired** numbered directory structure for consistent knowledge organization
- **Obsidian as authoring environment** with full plugin ecosystem (graph view, linting, templates, git)
- **Manual HTML export** via the [Webpage HTML Export](https://github.com/KosmosisDire/obsidian-webpage-export) plugin — a deliberate human-in-the-loop step before publication
- **GitHub Pages** serves the exported HTML from the `docs/` directory
- **Template-driven consistency** — shared tools validate and migrate vaults to keep all projects aligned

## Prerequisites

- [Obsidian](https://obsidian.md) installed
- Git
- Bash (Git Bash on Windows)

## Repository Layout

```
obsidian-docs-template/
├── lib/
│   └── common.sh              # Shared definitions and helpers
├── ci/
│   └── persist-pr.yml         # PR conversation persistence workflow template
├── setup.sh                    # First-time vault parameterization
├── validate.sh                 # Read-only audit against canonical structure
├── migrate.sh                  # Apply structural fixes to existing vaults
├── TEMPLATE - docs/            # The template Obsidian vault
│   ├── .obsidian/              # Full plugin + config bootstrap (13 plugins)
│   ├── 00 index/               # Indexes (.md), views (.base), kanban board
│   ├── 01 concepts/ … 10 PRs/  # Numbered content directories
│   └── 99 meta/               # Templates and vault maintenance
├── docs/                       # GitHub Pages output skeleton
└── README.md
```

---

## Scripts

### `setup.sh` — First-Time Vault Setup

Parameterizes the template vault for a new project. Run this once after copying the template into a project repository.

**When to use:**
- Bootstrapping documentation for a brand-new project
- You've just copied or cloned this template into a project repo and need to personalize it

**What it does:**
1. Renames `TEMPLATE - docs/` → `{ProjectName} - docs/`
2. Sets the CNAME files (vault + docs/) to your custom domain
3. Replaces `{{PROJECT_NAME}}`, `{{SITE_NAME}}`, `{{DATE}}` placeholders in `index.md` and vault `README.md`
4. Configures `webpage-html-export` with the correct absolute export path and site name
5. Optionally self-deletes after completion

**Usage:**

```bash
# Interactive — prompts for each value
./setup.sh

# CLI arguments — PROJECT_NAME, SITE_NAME (optional), DOMAIN (optional)
./setup.sh "pour" "pour docs" "pour.madigan.app"

# Minimal — site name defaults to "{name} docs", no custom domain
./setup.sh "MyProject"
```

**Parameters:**

| Parameter | Required | Default | Example |
|-----------|----------|---------|---------|
| `PROJECT_NAME` | Yes | — | `pour`, `WhatNext` |
| `SITE_NAME` | No | `{PROJECT_NAME} docs` | `pour docs` |
| `DOMAIN` | No | _(none — removes CNAME files)_ | `pour.madigan.app` |

**Safety:**
- If the rename succeeds but a later step fails, the script rolls back the directory name automatically
- Sed metacharacters in project names (`&`, `|`, `\`) are escaped to prevent corruption

**After running:**
1. Open `{ProjectName} - docs/` as a vault in Obsidian
2. Obsidian will auto-update the bootstrapped plugins on first launch
3. Verify the export path in Obsidian → Settings → Webpage HTML Export → Export Path
4. Configure GitHub Pages to serve from the `docs/` directory

---

### `validate.sh` — Vault Audit

Read-only assessment of a project's documentation vault against the canonical template structure. Produces structured output designed for both humans and LLMs.

**When to use:**
- Before migrating an existing project to the template structure
- After running `migrate.sh` to verify the result
- As a periodic health check on any project's documentation
- When an LLM needs to understand a vault's current state before making changes

**What it checks (10 sections):**

| Section | Checks |
|---------|--------|
| 1. Vault Detection | Locates `.obsidian/` directory, validates `{Project} - docs` naming convention |
| 2. Directory Structure | All 14 canonical directories present, flags non-canonical numbered dirs |
| 3. Index Files | All 9 `.md` index files, 7 `.base` views, and 1 kanban board in `00 index/`, flags extras |
| 4. Root Vault Files | `index.md`, `README.md`, `CNAME` |
| 5. Community Plugins | All 13 canonical plugins installed, flags extras |
| 6. Export Config | Export path, site name, preset, incremental settings, path target validation |
| 7. GitHub Pages Readiness | `docs/` directory, root CNAME, vault CNAME |
| 8. Content Inventory | Total markdown/YAML/image counts, per-directory breakdown |
| 9. Obsidian Config | CSS snippets, graph color groups, runtime state files that should be gitignored |
| 10. Migration Summary | Numbered action list of everything that needs fixing |

**Usage:**

```bash
# Validate a specific project
./validate.sh D:/dev/mads/pour

# Validate the current directory
./validate.sh .
./validate.sh
```

**Output format:** Each check produces `[PASS]`, `[MISS]`, `[WARN]`, or `[EXTRA]` tags. The final Migration Summary section lists concrete actions needed, which can be fed directly to `migrate.sh` or used by an LLM to plan migration steps.

**Example output (abbreviated):**

```
── 2. DIRECTORY STRUCTURE ──

  [PASS] 00 index/ (5 md files)
  [PASS] 01 concepts/ (2 md files)
  [MISS] 10 PRs/

  Non-canonical directories:
    [EXTRA] 09 PRs/ (12 md files) — may need renaming/migration

============================================
  MIGRATION SUMMARY
============================================

  1. Create missing directories: 10 PRs
  2. Evaluate non-canonical directories for renaming: 09 PRs
  3. Create missing index files in 00 index/: ADR.md PRS.md
```

---

### `migrate.sh` — Apply Structural Fixes

Brings an existing project vault into alignment with the canonical template structure. Additive only — never deletes or renames existing content.

**When to use:**
- After reviewing `validate.sh` output and deciding to align a vault
- When the template evolves (new directories, plugins, snippets) and existing projects need updating
- When an LLM is assisting with vault migration and needs a safe, auditable tool

**What it does (8 sections):**

| Section | Action |
|---------|--------|
| 1. Directories | Creates missing canonical directories with `.gitkeep` files |
| 2. Index Files | Generates stub `.md` index files from templates (frontmatter + heading + description) |
| 2b. Base Files | Copies missing `.base` view files from the template for structured Obsidian browsing |
| 2c. Kanban Boards | Copies missing `.kanban.md` board files from the template |
| 3. Plugins | Copies missing plugin directories from the template, updates `community-plugins.json` |
| 4. CSS Snippets | Copies missing snippet files from the template |
| 5. GitHub Pages | Creates `docs/` directory with `.gitkeep` if absent |
| 6. Graph Config | Replaces `graph.json` if it's missing color groups for new directories |
| 7. Folder Icons | Replaces `obsidian-icon-folder/data.json` if directories lack icon assignments |

**Usage:**

```bash
# Interactive — prompts before each change (default)
./migrate.sh D:/dev/mads/pour

# Dry run — show what would change, touch nothing
./migrate.sh D:/dev/mads/whatnext --dry-run

# Auto-apply — accept all changes without prompting
./migrate.sh D:/dev/mads/pour --yes
```

**Modes:**

| Flag | Behavior |
|------|----------|
| _(none)_ | Interactive — prompts `[Y/n]` before each change |
| `--dry-run` | Preview only — lists all changes with `[DRY RUN]` prefix, modifies nothing |
| `--yes` | Auto-apply — performs all changes without prompting |

**Safety guarantees:**
- **Additive only** — never deletes files, directories, or content
- **Non-canonical directories are untouched** — flagged in output for manual review (e.g., `09 PRs/` needing rename to `10 PRs/`)
- **Existing files are never overwritten** — only missing items are created
- **Plugin installs update the registry** — `community-plugins.json` is extended, not replaced
- **Graph and icon configs are replaced wholesale** — because partial merging of JSON color groups is fragile; the template version contains all canonical entries

**Typical workflow:**

```bash
# 1. See what's needed
./validate.sh D:/dev/mads/pour

# 2. Preview the changes
./migrate.sh D:/dev/mads/pour --dry-run

# 3. Apply interactively
./migrate.sh D:/dev/mads/pour

# 4. Handle manual items (non-canonical dirs, extra plugins)
#    e.g., mv "09 PRs" "10 PRs" and update internal links

# 5. Verify
./validate.sh D:/dev/mads/pour
```

---

### `lib/common.sh` — Shared Library

Not invoked directly. Sourced by `validate.sh` and `migrate.sh` to share canonical definitions and check functions.

**What it provides:**

| Category | Contents |
|----------|----------|
| **Definitions** | `EXPECTED_DIRS`, `EXPECTED_INDEX_FILES`, `EXPECTED_PLUGINS`, `EXPECTED_SNIPPETS`, `EXPECTED_ROOT_FILES` |
| **Index stub data** | `INDEX_STUB_HEADING` and `INDEX_STUB_DESC` maps for generating index file content |
| **Vault finder** | `find_vault <project-root>` — locates the `.obsidian/` directory, sets `VAULT_DIR` and `VAULT_NAME` |
| **Checkers** | `check_dirs`, `check_index_files`, `check_plugins`, `check_snippets`, `check_export_config`, `count_content` — populate result arrays (`MISSING_*`, `PRESENT_*`, `EXTRA_*`) |
| **Generators** | `generate_index_stub <filename> <target-path>` — writes a stub index file with frontmatter, heading, and description |
| **Helpers** | `in_array`, `md_count` |

**Extending the template:** When adding a new canonical directory or plugin, update the arrays in `lib/common.sh`. Both `validate.sh` and `migrate.sh` will automatically pick up the change.

---

## Directory Structure

| # | Directory | Purpose |
|---|-----------|---------|
| 00 | `index/` | Navigation hub — index files linking into each category |
| 01 | `concepts/` | Atomic concept notes — durable, reusable knowledge |
| 02 | `references/` | API references and external documentation |
| 03 | `guides/` | Developer workflow and implementation guides |
| 04 | `architecture/` | Architecture design docs and ADRs (`adr/` subfolder) |
| 05 | `notes/` | Fleeting development notes and working drafts |
| 06 | `reports/` | Sprint reports and progress snapshots |
| 07 | `stories/` | Vision documents and project narratives |
| 08 | `specs/` | Feature and component specifications |
| 09 | `milestones/` | Release and milestone summaries |
| 10 | `PRs/` | Pull request history |
| 99 | `meta/` | Note templates and vault maintenance |

## Index Files and Base Views

Each category in `00 index/` has a markdown index file (`.md`) for LLM navigation and wiki-style linking. Select categories also have a paired Obsidian Base file (`.base`) that provides structured table views with sorting, grouping, and filtering.

| Index | `.md` | `.base` | Base views |
|-------|:-----:|:-------:|------------|
| ARCHITECTURE | yes | — | _(small set, navigated via links)_ |
| ADR | yes | yes | All ADRs, By Status, Chronological |
| CONCEPTS | yes | yes | All Concepts, By Tag, Recently Modified |
| GUIDES | yes | yes | All Guides, By Tag, Recently Modified |
| NOTES | yes | yes | Recent First, By Status, By Tag |
| REFERENCES | yes | yes | All References, By Tag |
| SPECS | yes | yes | All Specs, By Status, By Tag |
| STORIES | yes | — | _(small set, narrative docs)_ |
| PRS | yes | yes | Recent First, By Tag |

**Status-aware views** (ADR, NOTES, SPECS) group by a `status` frontmatter property. To use these views, add a `status` field to your note frontmatter:

```yaml
---
status: draft        # or: approved, implemented, superseded, active, archived
tags: []
---
```

The `.md` index remains the canonical entrypoint for LLMs and cross-vault linking. The `.base` file is a complementary browsing tool within Obsidian's UI.

## Kanban Board

`00 index/BACKLOG.kanban.md` is the master project board, powered by the [Obsidian Kanban](https://github.com/mgmeyers/obsidian-kanban) plugin. It provides visual work tracking directly in the vault, potentially replacing GitHub Issues as the primary task management tool.

**Lanes**: Inbox → Scoping → Ready → In Progress → In Review → Done

**Card conventions:**
- Cards wikilink to their associated note: `- [ ] [[audio-acquisition-service]] #spec @{2026-04-15}`
- Tags on cards mirror the linked note's category for filtering
- Dates use Kanban `@{YYYY-MM-DD}` syntax for deadlines
- The linked note holds all rich content; the card is a pointer + status

**Kanban lanes vs frontmatter status:** These are related but distinct. Kanban lanes track *workflow stage* (where is this task?). Frontmatter `status` tracks *document maturity* (draft, approved, implemented). When a card moves to Done, manually update the linked note's `status` field.

## PR Conversation Persistence

When Kanban replaces GitHub Issues, PR reviews become the primary venue for design discussions. The template includes a GitHub Actions workflow that captures the **full PR conversation** on merge — not just the PR body.

**Setup:**
1. Copy `ci/persist-pr.yml` to your project's `.github/workflows/persist-pr.yml`
2. Ensure your vault directory follows the `{Project} - docs` naming convention (auto-detected)
3. Or set the `VAULT_DIR` env var in the workflow to override

**What gets captured:**
- PR metadata (number, author, branch, labels, merge date)
- PR description/body
- Review decisions (approved, changes requested) with reviewer comments
- Discussion comments (chronological, with timestamps)
- Code review comments (grouped by file, with diff context and reply threads)

**Output format:** Markdown files in `10 PRs/pr-{number}-{slug}.md` with structured frontmatter queryable by Bases:

```yaml
---
tags: [history/pr]
pr: 42
date merged: 2026-04-05
author: jmadigan
reviewers: reviewer1, reviewer2
review-result: approved
comment-count: 7
github: https://github.com/owner/repo/pull/42
---
```

The `PRS.base` view provides table views: Recent First, By Reviewer, By Review Result, and By Tag.

## Included Plugins

| Plugin | Purpose |
|--------|---------|
| webpage-html-export | Export vault to static HTML for GitHub Pages |
| obsidian-git | Git integration (commit, pull, push from within Obsidian) |
| obsidian-linter | Markdown standardization (heading case, YAML timestamps, tag migration) |
| templater-obsidian | Template variable substitution for new notes |
| automatic-table-of-contents | Auto-generated TOCs |
| obsidian-plantuml | PlantUML diagram rendering |
| obsidian-icon-folder | Custom folder icons in the file explorer |
| obsidian-kanban | Kanban board for visual work tracking |
| tag-wrangler | Tag management and bulk operations |
| note-refactor-obsidian | Split and refactor notes |
| obsidian-paste-image-rename | Auto-rename pasted images |
| obsidian-reading-time | Reading time estimates |
| url-into-selection | Convert selected text into markdown links |

Plugins are committed as bootstraps. Obsidian will auto-update them on launch.

## Publishing Workflow

1. **Write documentation** in the Obsidian vault
2. **Export** — trigger the Webpage HTML Export plugin (`Ctrl/Cmd+P` → "Export")
3. **Review** — check the generated HTML locally if desired
4. **Commit** — commit the generated `docs/` directory
5. **Push** — GitHub Pages serves the updated site

## Customization

- **Add/remove directories** — follow the numbered prefix convention, then update `lib/common.sh` arrays
- **Graph colors** — edit `.obsidian/graph.json` to add color groups for new directories
- **Linter rules** — edit `.obsidian/plugins/obsidian-linter/data.json`
- **Export settings** — modify in Obsidian's plugin settings or edit `webpage-html-export/data.json`
- **CSS snippets** — add `.css` files to `.obsidian/snippets/` and enable in Appearance settings
