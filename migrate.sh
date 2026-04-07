#!/usr/bin/env bash
set -euo pipefail

# migrate.sh — Obsidian Documentation Vault Migrator
#
# Brings an existing project vault into alignment with the obsidian-docs-template
# canonical structure. Creates missing directories, index stubs, installs plugins
# and snippets from the template.
#
# Usage:
#   ./migrate.sh <project-root>              # interactive (prompts before changes)
#   ./migrate.sh <project-root> --dry-run     # show what would change, don't touch anything
#   ./migrate.sh <project-root> --yes         # apply all changes without prompting
#
# This script never deletes or renames existing files/directories.
# Non-canonical directories are reported but left untouched — rename manually.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/common.sh"

# --- Argument parsing ---

PROJECT_ROOT="${1:-.}"
MODE="${2:-interactive}"  # --dry-run, --yes, or interactive

PROJECT_ROOT="$(cd "$PROJECT_ROOT" && pwd)"

if [[ ! -d "$PROJECT_ROOT" ]]; then
    echo "ERROR: Directory not found: $PROJECT_ROOT" >&2
    exit 1
fi

DRY_RUN=false
AUTO_YES=false
case "$MODE" in
    --dry-run) DRY_RUN=true ;;
    --yes)     AUTO_YES=true ;;
    interactive) ;;
    *)
        echo "ERROR: Unknown flag '$MODE'. Use --dry-run or --yes." >&2
        exit 1
        ;;
esac

# --- Helpers ---

# Prompt for confirmation. Returns 0 (yes) or 1 (no).
# In --yes mode, always returns 0. In --dry-run mode, always returns 1.
confirm() {
    local prompt="$1"
    if $DRY_RUN; then return 1; fi
    if $AUTO_YES; then return 0; fi
    read -rp "$prompt [Y/n]: " answer
    [[ "${answer:-Y}" =~ ^[Yy]$ ]]
}

CHANGES_MADE=0
CHANGES_SKIPPED=0

applied() {
    ((CHANGES_MADE++)) || true
}

skipped() {
    ((CHANGES_SKIPPED++)) || true
}

# --- Locate vault ---

echo "============================================"
echo "  OBSIDIAN DOCS VAULT MIGRATION"
echo "============================================"
echo ""
echo "Project root:  $PROJECT_ROOT"
echo "Template root: $TEMPLATE_ROOT"
echo "Mode:          $(if $DRY_RUN; then echo "DRY RUN"; elif $AUTO_YES; then echo "AUTO (--yes)"; else echo "INTERACTIVE"; fi)"
echo ""

if ! find_vault "$PROJECT_ROOT"; then
    echo "No vault found under project root."
    echo ""
    echo "This project needs a fresh vault. Use setup.sh instead:"
    echo "  cp -r \"$TEMPLATE_ROOT/TEMPLATE - docs\" \"$PROJECT_ROOT/{Project} - docs\""
    echo "  Then run setup.sh from within the project."
    exit 1
fi

echo "Vault: $VAULT_NAME ($VAULT_DIR)"
echo ""

# --- Run all checks ---

check_dirs
check_index_files
check_plugins
check_snippets
check_base_files

# ── 1. Create missing directories ──

echo "── 1. DIRECTORIES ──"
echo ""

if [[ ${#MISSING_DIRS[@]} -eq 0 ]]; then
    echo "  All canonical directories present."
else
    for dir in "${MISSING_DIRS[@]}"; do
        if $DRY_RUN; then
            echo "  [DRY RUN] Would create: $dir/"
            skipped
        elif confirm "  Create $dir/?"; then
            mkdir -p "$VAULT_DIR/$dir"
            # Add .gitkeep for leaf dirs that have no child dir and no canonical index file
            has_child=false
            for other in "${EXPECTED_DIRS[@]}"; do
                if [[ "$other" == "$dir/"* ]]; then
                    has_child=true
                    break
                fi
            done
            has_index=false
            for idx_file in "${!INDEX_FILE_DIR[@]}"; do
                if [[ "${INDEX_FILE_DIR[$idx_file]}" == "$dir" ]]; then
                    has_index=true
                    break
                fi
            done
            if ! $has_child && ! $has_index; then
                touch "$VAULT_DIR/$dir/.gitkeep"
            fi
            echo "    Created: $dir/"
            applied
        else
            echo "    Skipped: $dir/"
            skipped
        fi
    done
fi

if [[ ${#NON_CANONICAL[@]} -gt 0 ]]; then
    echo ""
    echo "  Non-canonical directories (manual review needed):"
    for dirname in "${NON_CANONICAL[@]}"; do
        echo "    [EXTRA] $dirname/ ($(md_count "$VAULT_DIR/$dirname") md files)"
    done
    echo "  These are not auto-migrated. Rename or move manually if needed."
fi
echo ""

# ── 2. Create missing index files ──

echo "── 2. INDEX FILES ──"
echo ""

if [[ ${#MISSING_INDEX[@]} -eq 0 ]]; then
    echo "  All canonical index files present."
else
    for f in "${MISSING_INDEX[@]}"; do
        local_dir="${INDEX_FILE_DIR[$f]}"
        target="$VAULT_DIR/$local_dir/$f"
        if $DRY_RUN; then
            echo "  [DRY RUN] Would create: $local_dir/$f"
            skipped
        elif confirm "  Create $local_dir/$f?"; then
            mkdir -p "$VAULT_DIR/$local_dir"
            generate_index_stub "$f" "$target"
            echo "    Created: $local_dir/$f"
            applied
        else
            echo "    Skipped: $local_dir/$f"
            skipped
        fi
    done
fi
echo ""

# ── 2b. Create missing base files ──

echo "── 2b. BASE FILES ──"
echo ""

check_base_files

if [[ ${#MISSING_BASE[@]} -eq 0 ]]; then
    echo "  All canonical base files present."
else
    TEMPLATE_INDEX="$TEMPLATE_ROOT/TEMPLATE - docs/00 index"
    for f in "${MISSING_BASE[@]}"; do
        src="$TEMPLATE_INDEX/$f"
        target="$VAULT_DIR/00 index/$f"
        if [[ ! -f "$src" ]]; then
            echo "  WARNING: Base file '$f' not found in template. Skipping."
            skipped
            continue
        fi
        if $DRY_RUN; then
            echo "  [DRY RUN] Would create: 00 index/$f"
            skipped
        elif confirm "  Create 00 index/$f?"; then
            cp "$src" "$target"
            echo "    Created: 00 index/$f"
            applied
        else
            echo "    Skipped: 00 index/$f"
            skipped
        fi
    done
fi
echo ""

# ── 2c. Create missing kanban boards ──

echo "── 2c. KANBAN BOARDS ──"
echo ""

check_kanban_files

if [[ ${#MISSING_KANBAN[@]} -eq 0 ]]; then
    echo "  All canonical kanban boards present."
else
    TEMPLATE_INDEX="$TEMPLATE_ROOT/TEMPLATE - docs/00 index"
    for f in "${MISSING_KANBAN[@]}"; do
        src="$TEMPLATE_INDEX/$f"
        target="$VAULT_DIR/00 index/$f"
        if [[ ! -f "$src" ]]; then
            echo "  WARNING: Kanban board '$f' not found in template. Skipping."
            skipped
            continue
        fi
        if $DRY_RUN; then
            echo "  [DRY RUN] Would create: 00 index/$f"
            skipped
        elif confirm "  Create 00 index/$f?"; then
            cp "$src" "$target"
            echo "    Created: 00 index/$f"
            applied
        else
            echo "    Skipped: 00 index/$f"
            skipped
        fi
    done
fi
echo ""

# ── 3. Install missing plugins ──

echo "── 3. PLUGINS ──"
echo ""

TEMPLATE_VAULT="$TEMPLATE_ROOT/TEMPLATE - docs"
TEMPLATE_PLUGINS="$TEMPLATE_VAULT/.obsidian/plugins"
TARGET_PLUGINS="$VAULT_DIR/.obsidian/plugins"

if [[ ${#MISSING_PLUGINS[@]} -eq 0 ]]; then
    echo "  All canonical plugins installed."
else
    if [[ ! -d "$TEMPLATE_PLUGINS" ]]; then
        echo "  WARNING: Template plugins directory not found at $TEMPLATE_PLUGINS"
        echo "  Cannot install missing plugins. Copy them manually."
    else
        for p in "${MISSING_PLUGINS[@]}"; do
            src="$TEMPLATE_PLUGINS/$p"
            dst="$TARGET_PLUGINS/$p"
            if [[ ! -d "$src" ]]; then
                echo "  WARNING: Plugin '$p' not found in template. Skipping."
                skipped
                continue
            fi
            if $DRY_RUN; then
                echo "  [DRY RUN] Would install plugin: $p"
                skipped
            elif confirm "  Install plugin $p?"; then
                mkdir -p "$dst"
                cp -r "$src"/* "$dst"/
                echo "    Installed: $p"
                applied
            else
                echo "    Skipped: $p"
                skipped
            fi
        done
    fi

    # Update community-plugins.json to include new plugins
    COMMUNITY_JSON="$VAULT_DIR/.obsidian/community-plugins.json"
    if [[ -f "$COMMUNITY_JSON" ]] && ! $DRY_RUN; then
        # Read current list, add missing, write back
        # Only add plugins that were actually installed (exist in target dir)
        needs_update=false
        for p in "${MISSING_PLUGINS[@]}"; do
            if [[ -d "$TARGET_PLUGINS/$p" ]] && ! grep -q "\"$p\"" "$COMMUNITY_JSON"; then
                needs_update=true
                break
            fi
        done

        if $needs_update; then
            echo ""
            echo "  Updating community-plugins.json..."
            # Build the new list: existing + newly installed
            new_list="["
            first=true
            # Existing plugins
            while IFS= read -r line; do
                plugin=$(echo "$line" | sed 's/.*"\(.*\)".*/\1/')
                if [[ -n "$plugin" && "$plugin" != "[" && "$plugin" != "]" ]]; then
                    if ! $first; then new_list+=","; fi
                    new_list+=$'\n  "'"$plugin"'"'
                    first=false
                fi
            done < <(grep '"' "$COMMUNITY_JSON")
            # New plugins
            for p in "${MISSING_PLUGINS[@]}"; do
                if [[ -d "$TARGET_PLUGINS/$p" ]] && ! grep -q "\"$p\"" "$COMMUNITY_JSON"; then
                    if ! $first; then new_list+=","; fi
                    new_list+=$'\n  "'"$p"'"'
                    first=false
                fi
            done
            new_list+=$'\n]'
            echo "$new_list" > "$COMMUNITY_JSON"
            echo "    Updated community-plugins.json"
        fi
    elif $DRY_RUN && [[ ${#MISSING_PLUGINS[@]} -gt 0 ]]; then
        echo "  [DRY RUN] Would update community-plugins.json"
    fi
fi
echo ""

# ── 4. Install missing CSS snippets ──

echo "── 4. CSS SNIPPETS ──"
echo ""

TEMPLATE_SNIPPETS="$TEMPLATE_VAULT/.obsidian/snippets"
TARGET_SNIPPETS="$VAULT_DIR/.obsidian/snippets"

if [[ ${#MISSING_SNIPPETS[@]} -eq 0 ]]; then
    echo "  All canonical snippets present."
else
    mkdir -p "$TARGET_SNIPPETS" 2>/dev/null || true
    for s in "${MISSING_SNIPPETS[@]}"; do
        src="$TEMPLATE_SNIPPETS/$s"
        dst="$TARGET_SNIPPETS/$s"
        if [[ ! -f "$src" ]]; then
            echo "  WARNING: Snippet '$s' not found in template. Skipping."
            skipped
            continue
        fi
        if $DRY_RUN; then
            echo "  [DRY RUN] Would install snippet: $s"
            skipped
        elif confirm "  Install snippet '$s'?"; then
            cp "$src" "$dst"
            echo "    Installed: $s"
            applied
        else
            echo "    Skipped: $s"
            skipped
        fi
    done
fi
echo ""

# ── 5. GitHub Pages structure ──

echo "── 5. GITHUB PAGES ──"
echo ""

if [[ -d "$PROJECT_ROOT/docs" ]]; then
    echo "  docs/ directory already exists."
else
    if $DRY_RUN; then
        echo "  [DRY RUN] Would create: docs/"
        skipped
    elif confirm "  Create docs/ directory for GitHub Pages output?"; then
        mkdir -p "$PROJECT_ROOT/docs"
        touch "$PROJECT_ROOT/docs/.gitkeep"
        echo "    Created: docs/"
        applied
    else
        echo "    Skipped: docs/"
        skipped
    fi
fi
echo ""

# ── 6. Graph config ──

echo "── 6. GRAPH CONFIG ──"
echo ""

GRAPH_JSON="$VAULT_DIR/.obsidian/graph.json"
TEMPLATE_GRAPH="$TEMPLATE_VAULT/.obsidian/graph.json"

if [[ -f "$GRAPH_JSON" ]]; then
    current_groups=$(grep -c '"query"' "$GRAPH_JSON" || echo "0")
    template_groups=$(grep -c '"query"' "$TEMPLATE_GRAPH" || echo "0")

    if [[ "$current_groups" -lt "$template_groups" ]]; then
        echo "  Graph has $current_groups color groups (template has $template_groups)."
        echo "  New directories may not have graph colors assigned."
        if $DRY_RUN; then
            echo "  [DRY RUN] Would offer to replace graph.json"
            skipped
        elif confirm "  Replace graph.json with template version? (keeps all dir colors)"; then
            cp "$TEMPLATE_GRAPH" "$GRAPH_JSON"
            echo "    Replaced: graph.json"
            applied
        else
            echo "    Skipped: graph.json (add color groups manually)"
            skipped
        fi
    else
        echo "  Graph config has $current_groups color groups (>= template's $template_groups). OK."
    fi
else
    if $DRY_RUN; then
        echo "  [DRY RUN] Would install graph.json from template"
        skipped
    elif confirm "  No graph.json found. Install from template?"; then
        cp "$TEMPLATE_GRAPH" "$GRAPH_JSON"
        echo "    Installed: graph.json"
        applied
    else
        echo "    Skipped: graph.json"
        skipped
    fi
fi
echo ""

# ── 7. Icon folder config ──

echo "── 7. FOLDER ICONS ──"
echo ""

ICON_JSON="$VAULT_DIR/.obsidian/plugins/obsidian-icon-folder/data.json"
TEMPLATE_ICON_JSON="$TEMPLATE_VAULT/.obsidian/plugins/obsidian-icon-folder/data.json"

if [[ -f "$ICON_JSON" && -f "$TEMPLATE_ICON_JSON" ]]; then
    # Check if any canonical directories are missing icon assignments
    missing_icons=()
    for dir in "${EXPECTED_DIRS[@]}"; do
        # Only check top-level dirs (not subdirs like 04 architecture/adr)
        if [[ "$dir" == */* ]]; then continue; fi
        if ! grep -q "\"$dir\"" "$ICON_JSON"; then
            missing_icons+=("$dir")
        fi
    done

    if [[ ${#missing_icons[@]} -gt 0 ]]; then
        echo "  Missing icon assignments: ${missing_icons[*]}"
        if $DRY_RUN; then
            echo "  [DRY RUN] Would replace icon-folder/data.json with template version"
            skipped
        elif confirm "  Replace icon-folder config with template version?"; then
            cp "$TEMPLATE_ICON_JSON" "$ICON_JSON"
            echo "    Replaced: obsidian-icon-folder/data.json"
            applied
        else
            echo "    Skipped: icon config"
            skipped
        fi
    else
        echo "  All directories have icon assignments."
    fi
elif [[ ! -f "$ICON_JSON" && -f "$TEMPLATE_ICON_JSON" && -d "$(dirname "$ICON_JSON")" ]]; then
    if $DRY_RUN; then
        echo "  [DRY RUN] Would install icon-folder/data.json from template"
        skipped
    elif confirm "  No icon config found. Install from template?"; then
        cp "$TEMPLATE_ICON_JSON" "$ICON_JSON"
        echo "    Installed: obsidian-icon-folder/data.json"
        applied
    else
        echo "    Skipped: icon config"
        skipped
    fi
else
    echo "  Icon folder plugin not installed or template missing. Skipping."
fi
echo ""

# ── Summary ──

echo "============================================"
echo "  MIGRATION COMPLETE"
echo "============================================"
echo ""
if $DRY_RUN; then
    echo "  Dry run — no changes were made."
    echo "  $CHANGES_SKIPPED items would be changed."
else
    echo "  Applied: $CHANGES_MADE changes"
    echo "  Skipped: $CHANGES_SKIPPED items"
fi

if [[ ${#NON_CANONICAL[@]} -gt 0 ]]; then
    echo ""
    echo "  MANUAL ACTION REQUIRED:"
    echo "  Non-canonical directories need manual review:"
    for dirname in "${NON_CANONICAL[@]}"; do
        echo "    - $dirname/ → decide: rename, merge into canonical dir, or keep as-is"
    done
fi

echo ""
echo "  Run validate.sh to verify the final state:"
echo "    $SCRIPT_DIR/validate.sh $PROJECT_ROOT"
echo ""
echo "============================================"
