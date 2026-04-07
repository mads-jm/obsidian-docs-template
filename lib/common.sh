#!/usr/bin/env bash
# lib/common.sh — Shared definitions and helpers for obsidian-docs-template tools
#
# Source this file from validate.sh and migrate.sh:
#   SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
#   source "$SCRIPT_DIR/lib/common.sh"
#
# Provides:
#   - Canonical structure definitions (dirs, index files, plugins, etc.)
#   - find_vault()        — locate the vault directory in a project root
#   - check_dirs()        — populate MISSING_DIRS, PRESENT_DIRS, NON_CANONICAL
#   - check_index_files() — populate MISSING_INDEX, PRESENT_INDEX
#   - check_base_files()  — populate MISSING_BASE, PRESENT_BASE
#   - check_plugins()     — populate MISSING_PLUGINS, PRESENT_PLUGINS, EXTRA_PLUGINS
#   - check_snippets()    — populate MISSING_SNIPPETS, PRESENT_SNIPPETS
#   - check_export_config() — populate export config variables
#   - Index stub generator: generate_index_stub()

# ── Canonical structure definitions ──

EXPECTED_DIRS=(
    "00 index"
    "01 concepts"
    "02 references"
    "03 guides"
    "04 architecture"
    "04 architecture/adr"
    "05 notes"
    "06 reports"
    "07 stories"
    "08 specs"
    "09 milestones"
    "10 PRs"
    "99 meta"
    "99 meta/00 templates"
)

EXPECTED_INDEX_FILES=(
    "ARCHITECTURE.md"
    "ADR.md"
    "CONCEPTS.md"
    "GUIDES.md"
    "NOTES.md"
    "REFERENCES.md"
    "SPECS.md"
    "STORIES.md"
    "PRS.md"
)

# Map: index filename → target directory (relative to vault root)
declare -A INDEX_FILE_DIR
INDEX_FILE_DIR=(
    ["ARCHITECTURE.md"]="04 architecture"
    ["ADR.md"]="04 architecture/adr"
    ["CONCEPTS.md"]="01 concepts"
    ["GUIDES.md"]="03 guides"
    ["NOTES.md"]="05 notes"
    ["REFERENCES.md"]="02 references"
    ["SPECS.md"]="08 specs"
    ["STORIES.md"]="07 stories"
    ["PRS.md"]="10 PRs"
)

# Map: index filename → heading and description for stub generation
declare -A INDEX_STUB_HEADING
INDEX_STUB_HEADING=(
    ["ARCHITECTURE.md"]="Architecture"
    ["ADR.md"]="Architecture Decision Records"
    ["CONCEPTS.md"]="Concepts"
    ["GUIDES.md"]="Guides"
    ["NOTES.md"]="Notes"
    ["REFERENCES.md"]="References"
    ["SPECS.md"]="Specs"
    ["STORIES.md"]="Stories"
    ["PRS.md"]="Pull Requests"
)

declare -A INDEX_STUB_DESC
INDEX_STUB_DESC=(
    ["ARCHITECTURE.md"]="Architecture design documents and system overview."
    ["ADR.md"]="Chronological log of significant architectural decisions."
    ["CONCEPTS.md"]="Atomic concept notes — durable, reusable knowledge about technologies and patterns used in this project."
    ["GUIDES.md"]="Developer workflow and implementation guides."
    ["NOTES.md"]="Fleeting development notes and working drafts. These may be promoted to concepts, guides, or specs as they mature."
    ["REFERENCES.md"]="Library API references and external documentation relevant to this project."
    ["SPECS.md"]="Feature and component specifications."
    ["STORIES.md"]="Vision documents, project narratives, and manifestos."
    ["PRS.md"]="PR history and merge records."
)

# Base files — paired with select index files for structured Obsidian browsing
# Not all indexes get a .base; ARCHITECTURE and STORIES stay .md-only
EXPECTED_BASE_FILES=(
    "CONCEPTS.base"
    "ADR.base"
    "GUIDES.base"
    "NOTES.base"
    "REFERENCES.base"
    "SPECS.base"
    "PRS.base"
)

# Kanban boards — project work tracking in 00 index/
EXPECTED_KANBAN_FILES=(
    "BACKLOG.kanban.md"
)

EXPECTED_PLUGINS=(
    "automatic-table-of-contents"
    "obsidian-git"
    "tag-wrangler"
    "templater-obsidian"
    "obsidian-icon-folder"
    "obsidian-linter"
    "webpage-html-export"
    "url-into-selection"
    "obsidian-plantuml"
    "obsidian-reading-time"
    "note-refactor-obsidian"
    "obsidian-paste-image-rename"
    "obsidian-kanban"
)

EXPECTED_ROOT_FILES=(
    "index.md"
    "README.md"
    "CNAME"
)

EXPECTED_SNIPPETS=(
    "Colored Sidebar Items.css"
    "CyanVoxel's General Tweaks.css"
)

# ── Resolve template root (where lib/ lives) ──

# TEMPLATE_ROOT is the obsidian-docs-template repo root
# Callers set SCRIPT_DIR before sourcing; we derive from lib/'s parent
TEMPLATE_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# ── Vault finder ──

# Sets VAULT_DIR and VAULT_NAME, or leaves them empty if no vault found.
# Usage: find_vault "/path/to/project"
find_vault() {
    local project_root="$1"
    VAULT_DIR=""
    VAULT_NAME=""
    for d in "$project_root"/*; do
        if [[ -d "$d" && -d "$d/.obsidian" ]]; then
            VAULT_DIR="$d"
            VAULT_NAME="$(basename "$d")"
            return 0
        fi
    done
    return 1
}

# ── Array membership helper ──

in_array() {
    local needle="$1"; shift
    for item in "$@"; do
        [[ "$item" == "$needle" ]] && return 0
    done
    return 1
}

# ── Directory structure checker ──

# Populates: MISSING_DIRS, PRESENT_DIRS, NON_CANONICAL
check_dirs() {
    MISSING_DIRS=()
    PRESENT_DIRS=()
    NON_CANONICAL=()

    for dir in "${EXPECTED_DIRS[@]}"; do
        if [[ -d "$VAULT_DIR/$dir" ]]; then
            PRESENT_DIRS+=("$dir")
        else
            MISSING_DIRS+=("$dir")
        fi
    done

    # Find numbered dirs not in the canonical set
    while IFS= read -r d; do
        local dirname
        dirname="$(basename "$d")"
        if [[ "$dirname" =~ ^[0-9] ]] && ! in_array "$dirname" "${EXPECTED_DIRS[@]}"; then
            NON_CANONICAL+=("$dirname")
        fi
    done < <(find "$VAULT_DIR" -maxdepth 1 -type d | sort)
}

# ── Index files checker ──

# Populates: MISSING_INDEX, PRESENT_INDEX
# Each index file is checked in its canonical directory per INDEX_FILE_DIR.
check_index_files() {
    MISSING_INDEX=()
    PRESENT_INDEX=()

    for f in "${EXPECTED_INDEX_FILES[@]}"; do
        local dir="${INDEX_FILE_DIR[$f]}"
        if [[ -f "$VAULT_DIR/$dir/$f" ]]; then
            PRESENT_INDEX+=("$f")
        else
            MISSING_INDEX+=("$f")
        fi
    done
}

# ── Plugin checker ──

# Populates: MISSING_PLUGINS, PRESENT_PLUGINS, EXTRA_PLUGINS
check_plugins() {
    local plugins_dir="$VAULT_DIR/.obsidian/plugins"
    MISSING_PLUGINS=()
    PRESENT_PLUGINS=()
    EXTRA_PLUGINS=()

    for p in "${EXPECTED_PLUGINS[@]}"; do
        if [[ -d "$plugins_dir/$p" ]]; then
            PRESENT_PLUGINS+=("$p")
        else
            MISSING_PLUGINS+=("$p")
        fi
    done

    if [[ -d "$plugins_dir" ]]; then
        while IFS= read -r d; do
            local pname
            pname="$(basename "$d")"
            if ! in_array "$pname" "${EXPECTED_PLUGINS[@]}"; then
                EXTRA_PLUGINS+=("$pname")
            fi
        done < <(find "$plugins_dir" -maxdepth 1 -type d -not -path "$plugins_dir" | sort)
    fi
}

# ── Snippet checker ──

# Populates: MISSING_SNIPPETS, PRESENT_SNIPPETS
check_snippets() {
    local snippets_dir="$VAULT_DIR/.obsidian/snippets"
    MISSING_SNIPPETS=()
    PRESENT_SNIPPETS=()

    for s in "${EXPECTED_SNIPPETS[@]}"; do
        if [[ -f "$snippets_dir/$s" ]]; then
            PRESENT_SNIPPETS+=("$s")
        else
            MISSING_SNIPPETS+=("$s")
        fi
    done
}

# ── Base files checker ──

# Populates: MISSING_BASE, PRESENT_BASE
check_base_files() {
    MISSING_BASE=()
    PRESENT_BASE=()

    if [[ ! -d "$VAULT_DIR/00 index" ]]; then
        MISSING_BASE=("${EXPECTED_BASE_FILES[@]}")
        return
    fi

    for f in "${EXPECTED_BASE_FILES[@]}"; do
        if [[ -f "$VAULT_DIR/00 index/$f" ]]; then
            PRESENT_BASE+=("$f")
        else
            MISSING_BASE+=("$f")
        fi
    done
}

# ── Kanban files checker ──

# Populates: MISSING_KANBAN, PRESENT_KANBAN
check_kanban_files() {
    MISSING_KANBAN=()
    PRESENT_KANBAN=()

    if [[ ! -d "$VAULT_DIR/00 index" ]]; then
        MISSING_KANBAN=("${EXPECTED_KANBAN_FILES[@]}")
        return
    fi

    for f in "${EXPECTED_KANBAN_FILES[@]}"; do
        if [[ -f "$VAULT_DIR/00 index/$f" ]]; then
            PRESENT_KANBAN+=("$f")
        else
            MISSING_KANBAN+=("$f")
        fi
    done
}

# ── Export config reader ──

# Populates: EXPORT_PATH, SITE_NAME, EXPORT_PRESET, ONLY_MODIFIED, DELETE_OLD
check_export_config() {
    local config="$VAULT_DIR/.obsidian/plugins/webpage-html-export/data.json"
    EXPORT_PATH=""; SITE_NAME=""; EXPORT_PRESET=""; ONLY_MODIFIED=""; DELETE_OLD=""

    if [[ ! -f "$config" ]]; then
        return 1
    fi

    EXPORT_PATH=$(grep -o '"exportPath"[[:space:]]*:[[:space:]]*"[^"]*"' "$config" | sed 's/.*: *"//;s/"$//' || true)
    SITE_NAME=$(grep -o '"siteName"[[:space:]]*:[[:space:]]*"[^"]*"' "$config" | sed 's/.*: *"//;s/"$//' || true)
    EXPORT_PRESET=$(grep -o '"exportPreset"[[:space:]]*:[[:space:]]*"[^"]*"' "$config" | sed 's/.*: *"//;s/"$//' || true)
    ONLY_MODIFIED=$(grep -o '"onlyExportModified"[[:space:]]*:[[:space:]]*[a-z]*' "$config" | sed 's/.*: *//' || true)
    DELETE_OLD=$(grep -o '"deleteOldFiles"[[:space:]]*:[[:space:]]*[a-z]*' "$config" | sed 's/.*: *//' || true)
}

# ── Index stub generator ──

# Writes a stub index file to the given path.
# Usage: generate_index_stub "ARCHITECTURE.md" "/path/to/vault/00 index/ARCHITECTURE.md"
generate_index_stub() {
    local filename="$1"
    local target_path="$2"
    local heading="${INDEX_STUB_HEADING[$filename]:-$filename}"
    local desc="${INDEX_STUB_DESC[$filename]:-}"

    cat > "$target_path" <<EOF
---
tags:
  - index
---

# ${heading}

${desc}
EOF
}

# ── Content inventory ──

# Populates: TOTAL_MD, TOTAL_YAML, TOTAL_IMG
count_content() {
    TOTAL_MD=$(find "$VAULT_DIR" -name '*.md' -not -path '*/.obsidian/*' | wc -l)
    TOTAL_YAML=$(find "$VAULT_DIR" \( -name '*.yaml' -o -name '*.yml' \) -not -path '*/.obsidian/*' | wc -l)
    TOTAL_IMG=$(find "$VAULT_DIR" \( -name '*.png' -o -name '*.jpg' -o -name '*.svg' -o -name '*.gif' \) -not -path '*/.obsidian/*' | wc -l)
}

# ── File count for a directory ──

md_count() {
    find "$1" -maxdepth 1 -name '*.md' 2>/dev/null | wc -l
}
