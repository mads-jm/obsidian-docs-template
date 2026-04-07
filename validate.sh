#!/usr/bin/env bash
set -euo pipefail

# validate.sh — Obsidian Documentation Vault Validator
#
# Assesses a project's documentation state against the obsidian-docs-template
# canonical structure. Produces structured output for LLM-assisted migration.
#
# Usage:
#   ./validate.sh <project-root>
#   ./validate.sh D:/dev/mads/pour
#   ./validate.sh .                    # current directory

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/common.sh"

# --- Input validation ---

PROJECT_ROOT="${1:-.}"

if [[ ! -d "$PROJECT_ROOT" ]]; then
    echo "ERROR: Directory not found: $PROJECT_ROOT"
    exit 1
fi

PROJECT_ROOT="$(cd "$PROJECT_ROOT" && pwd)"

# --- Locate vault ---

echo "============================================"
echo "  OBSIDIAN DOCS VAULT VALIDATION REPORT"
echo "============================================"
echo ""
echo "Project root: $PROJECT_ROOT"
echo "Scan date:    $(date +%Y-%m-%d)"
echo ""

# ── Section 1: Vault detection ──

echo "── 1. VAULT DETECTION ──"
echo ""
if ! find_vault "$PROJECT_ROOT"; then
    echo "STATUS: NO VAULT FOUND"
    echo ""
    echo "No directory with .obsidian/ found under project root."
    echo "This project has no Obsidian documentation vault."
    echo ""
    echo "MIGRATION ACTION: Copy template vault into project root."
    echo ""
    echo "============================================"
    echo "  RESULT: NO VAULT — FRESH SETUP NEEDED"
    echo "============================================"
    exit 0
fi

echo "Vault found:  $VAULT_NAME"
echo "Vault path:   $VAULT_DIR"

if [[ "$VAULT_NAME" =~ ^.+\ -\ docs$ ]]; then
    echo "Name format:  PASS (matches '{Project} - docs' convention)"
else
    echo "Name format:  WARN — expected '{Project} - docs', got '$VAULT_NAME'"
fi
echo ""

# ── Section 2: Directory structure ──

echo "── 2. DIRECTORY STRUCTURE ──"
echo ""

check_dirs

for dir in "${EXPECTED_DIRS[@]}"; do
    if in_array "$dir" "${PRESENT_DIRS[@]}"; then
        echo "  [PASS] $dir/ ($(md_count "$VAULT_DIR/$dir") md files)"
    else
        echo "  [MISS] $dir/"
    fi
done

echo ""
echo "  Non-canonical directories:"
if [[ ${#NON_CANONICAL[@]} -gt 0 ]]; then
    for dirname in "${NON_CANONICAL[@]}"; do
        echo "    [EXTRA] $dirname/ ($(md_count "$VAULT_DIR/$dirname") md files) — may need renaming/migration"
    done
else
    echo "    (none)"
fi
echo ""

# ── Section 3: Index files (00 index/) ──

echo "── 3. INDEX FILES (00 index/) ──"
echo ""

check_index_files

if [[ -d "$VAULT_DIR/00 index" ]]; then
    for f in "${EXPECTED_INDEX_FILES[@]}"; do
        if in_array "$f" "${PRESENT_INDEX[@]}"; then
            echo "  [PASS] $f"
        else
            echo "  [MISS] $f"
        fi
    done

    echo ""
    echo "  Extra index files:"
    if [[ ${#EXTRA_INDEX[@]} -gt 0 ]]; then
        for f in "${EXTRA_INDEX[@]}"; do
            echo "    [EXTRA] $f"
        done
    else
        echo "    (none)"
    fi

    echo ""
    echo "  Base files (.base views):"
    check_base_files
    for f in "${EXPECTED_BASE_FILES[@]}"; do
        if in_array "$f" "${PRESENT_BASE[@]}"; then
            echo "  [PASS] $f"
        else
            echo "  [MISS] $f"
        fi
    done

    echo ""
    echo "  Kanban boards:"
    check_kanban_files
    for f in "${EXPECTED_KANBAN_FILES[@]}"; do
        if in_array "$f" "${PRESENT_KANBAN[@]}"; then
            echo "  [PASS] $f"
        else
            echo "  [MISS] $f"
        fi
    done
else
    echo "  00 index/ directory does not exist."
fi
echo ""

# ── Section 4: Root vault files ──

echo "── 4. ROOT VAULT FILES ──"
echo ""
for f in "${EXPECTED_ROOT_FILES[@]}"; do
    if [[ -f "$VAULT_DIR/$f" ]]; then
        echo "  [PASS] $f"
    else
        echo "  [MISS] $f"
    fi
done
echo ""

# ── Section 5: Plugins ──

echo "── 5. COMMUNITY PLUGINS ──"
echo ""

check_plugins

for p in "${EXPECTED_PLUGINS[@]}"; do
    if in_array "$p" "${PRESENT_PLUGINS[@]}"; then
        echo "  [PASS] $p"
    else
        echo "  [MISS] $p"
    fi
done

echo ""
echo "  Extra plugins (project-specific):"
if [[ ${#EXTRA_PLUGINS[@]} -gt 0 ]]; then
    for p in "${EXTRA_PLUGINS[@]}"; do
        echo "    [EXTRA] $p"
    done
else
    echo "    (none)"
fi
echo ""

# ── Section 6: Export configuration ──

echo "── 6. WEBPAGE-HTML-EXPORT CONFIG ──"
echo ""

if check_export_config; then
    echo "  Export path:          $EXPORT_PATH"
    echo "  Site name:            $SITE_NAME"
    echo "  Export preset:        $EXPORT_PRESET"
    echo "  Only export modified: $ONLY_MODIFIED"
    echo "  Delete old files:     $DELETE_OLD"

    EXPECTED_EXPORT="$PROJECT_ROOT/docs"
    EXPORT_NORM=$(echo "$EXPORT_PATH" | sed 's|\\\\|/|g; s|\\|/|g')
    EXPECTED_NORM=$(echo "$EXPECTED_EXPORT" | sed 's|\\|/|g')
    if [[ "$EXPORT_NORM" == "$EXPECTED_NORM" ]]; then
        echo "  Export path target:   PASS (points to project docs/)"
    else
        echo "  Export path target:   WARN — expected '$EXPECTED_NORM', got '$EXPORT_NORM'"
    fi
else
    echo "  webpage-html-export config not found."
fi
echo ""

# ── Section 7: GitHub Pages readiness ──

echo "── 7. GITHUB PAGES READINESS ──"
echo ""

if [[ -d "$PROJECT_ROOT/docs" ]]; then
    html_count=$(find "$PROJECT_ROOT/docs" -name '*.html' 2>/dev/null | wc -l)
    echo "  [PASS] docs/ directory exists ($html_count html files)"
else
    echo "  [MISS] docs/ directory — no GitHub Pages output"
fi

if [[ -f "$PROJECT_ROOT/CNAME" ]]; then
    echo "  [PASS] Root CNAME: $(cat "$PROJECT_ROOT/CNAME")"
elif [[ -f "$PROJECT_ROOT/docs/CNAME" ]]; then
    echo "  [PASS] docs/CNAME: $(cat "$PROJECT_ROOT/docs/CNAME")"
else
    echo "  [MISS] No CNAME file found"
fi

if [[ -f "$VAULT_DIR/CNAME" ]]; then
    echo "  [PASS] Vault CNAME: $(cat "$VAULT_DIR/CNAME")"
else
    echo "  [MISS] No vault CNAME (won't be copied to docs/ on export)"
fi
echo ""

# ── Section 8: Content inventory ──

echo "── 8. CONTENT INVENTORY ──"
echo ""

count_content

echo "  Markdown files:  $TOTAL_MD"
echo "  YAML files:      $TOTAL_YAML"
echo "  Image files:     $TOTAL_IMG"
echo ""

echo "  Per-directory file counts:"
while IFS= read -r d; do
    dirname="$(basename "$d")"
    if [[ "$dirname" == ".obsidian" || "$dirname" == "$(basename "$VAULT_DIR")" ]]; then
        continue
    fi
    count=$(find "$d" -name '*.md' | wc -l)
    if [[ $count -gt 0 ]]; then
        echo "    $dirname/: $count"
    fi
done < <(find "$VAULT_DIR" -maxdepth 1 -type d | sort)
echo ""

# ── Section 9: Obsidian config checks ──

echo "── 9. OBSIDIAN CONFIG ──"
echo ""

check_snippets

echo "  CSS snippets: ${#PRESENT_SNIPPETS[@]} present, ${#MISSING_SNIPPETS[@]} missing"
for s in "${PRESENT_SNIPPETS[@]}"; do
    echo "    [PASS] $s"
done
for s in "${MISSING_SNIPPETS[@]}"; do
    echo "    [MISS] $s"
done

if [[ -f "$VAULT_DIR/.obsidian/graph.json" ]]; then
    color_groups=$(grep -c '"query"' "$VAULT_DIR/.obsidian/graph.json" || echo "0")
    echo "  Graph color groups: $color_groups"
else
    echo "  Graph config: not found"
fi

echo "  Runtime state files:"
for wf in workspace.json workspaces.json bookmarks.json; do
    if [[ -f "$VAULT_DIR/.obsidian/$wf" ]]; then
        echo "    [WARN] $wf exists (should be gitignored)"
    fi
done
echo ""

# ── Section 10: Migration summary ──

echo "============================================"
echo "  MIGRATION SUMMARY"
echo "============================================"
echo ""

ACTIONS=()

if [[ ${#MISSING_DIRS[@]} -gt 0 ]]; then
    ACTIONS+=("Create missing directories: ${MISSING_DIRS[*]}")
fi

if [[ ${#NON_CANONICAL[@]} -gt 0 ]]; then
    ACTIONS+=("Evaluate non-canonical directories for renaming: ${NON_CANONICAL[*]}")
fi

if [[ ${#MISSING_INDEX[@]} -gt 0 ]]; then
    ACTIONS+=("Create missing index files in 00 index/: ${MISSING_INDEX[*]}")
fi

if [[ ${#EXTRA_INDEX[@]} -gt 0 ]]; then
    ACTIONS+=("Review extra index files (may be project-specific): ${EXTRA_INDEX[*]}")
fi

if [[ ${#MISSING_PLUGINS[@]} -gt 0 ]]; then
    ACTIONS+=("Install missing plugins: ${MISSING_PLUGINS[*]}")
fi

if [[ ${#EXTRA_PLUGINS[@]} -gt 0 ]]; then
    ACTIONS+=("Review extra plugins (keep if project-specific): ${EXTRA_PLUGINS[*]}")
fi

if [[ ${#MISSING_BASE[@]} -gt 0 ]]; then
    ACTIONS+=("Create missing base files in 00 index/: ${MISSING_BASE[*]}")
fi

if [[ ${#MISSING_KANBAN[@]} -gt 0 ]]; then
    ACTIONS+=("Create missing kanban boards in 00 index/: ${MISSING_KANBAN[*]}")
fi

if [[ ${#MISSING_SNIPPETS[@]} -gt 0 ]]; then
    ACTIONS+=("Install missing CSS snippets: ${MISSING_SNIPPETS[*]}")
fi

if [[ ! -d "$PROJECT_ROOT/docs" ]]; then
    ACTIONS+=("Create docs/ directory for GitHub Pages output")
fi

if [[ ${#ACTIONS[@]} -eq 0 ]]; then
    echo "  No migration actions needed. Vault matches template structure."
else
    for i in "${!ACTIONS[@]}"; do
        echo "  $((i+1)). ${ACTIONS[$i]}"
    done
fi
echo ""
echo "============================================"
