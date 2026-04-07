#!/usr/bin/env bash
set -euo pipefail

# Obsidian Documentation Template Setup
# Parameterizes the template vault for a specific project.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# --- Helpers ---

# Escape sed replacement string metacharacters (& \ |)
sed_escape() {
    printf '%s' "$1" | sed -e 's/[&\\/|]/\\&/g'
}

replace_in_file() {
    local file="$1"
    local placeholder="$2"
    local value
    value="$(sed_escape "$3")"
    if [[ -f "$file" ]]; then
        sed -i "s|${placeholder}|${value}|g" "$file"
    fi
}

# --- Collect parameters ---

if [[ $# -ge 1 ]]; then
    PROJECT_NAME="$1"
    SITE_NAME="${2:-${PROJECT_NAME} docs}"
    DOMAIN="${3:-}"
else
    read -rp "Project name (e.g., pour, WhatNext): " PROJECT_NAME
    read -rp "Site name [${PROJECT_NAME} docs]: " SITE_NAME
    SITE_NAME="${SITE_NAME:-${PROJECT_NAME} docs}"
    read -rp "Custom domain (e.g., pour.madigan.app, or leave blank): " DOMAIN
fi

if [[ -z "$PROJECT_NAME" ]]; then
    echo "Error: PROJECT_NAME is required." >&2
    exit 1
fi

VAULT_DIR="${PROJECT_NAME} - docs"
EXPORT_PATH="$(cd "$SCRIPT_DIR" && pwd -W 2>/dev/null || pwd)/docs"
# Convert forward slashes to double backslashes for JSON on Windows
EXPORT_PATH_JSON=$(echo "$EXPORT_PATH" | sed 's|/|\\\\|g')

echo ""
echo "Configuration:"
echo "  Project:     $PROJECT_NAME"
echo "  Site name:   $SITE_NAME"
echo "  Domain:      ${DOMAIN:-<none>}"
echo "  Vault dir:   $VAULT_DIR"
echo "  Export path: $EXPORT_PATH"
echo ""

# --- Rename vault directory (with rollback on failure) ---

if [[ -d "TEMPLATE - docs" ]]; then
    mv "TEMPLATE - docs" "$VAULT_DIR"
    echo "Renamed vault directory to: $VAULT_DIR"
else
    echo "Error: 'TEMPLATE - docs' directory not found. Already set up?" >&2
    exit 1
fi

# If anything fails after rename, restore original directory name
trap 'echo "Error: setup failed. Restoring original directory name." >&2; mv "$VAULT_DIR" "TEMPLATE - docs" 2>/dev/null || true' ERR

# --- Replace placeholders ---

# CNAME files
if [[ -n "$DOMAIN" ]]; then
    echo "$DOMAIN" > "$VAULT_DIR/CNAME"
    echo "$DOMAIN" > "docs/CNAME"
    echo "Set CNAME to: $DOMAIN"
else
    rm -f "$VAULT_DIR/CNAME" "docs/CNAME"
    echo "No domain specified — removed CNAME files"
fi

# Vault content files
replace_in_file "$VAULT_DIR/index.md" "{{PROJECT_NAME}}" "$PROJECT_NAME"
replace_in_file "$VAULT_DIR/index.md" "{{DATE}}" "$(date +%Y-%m-%d)"
replace_in_file "$VAULT_DIR/README.md" "{{PROJECT_NAME}}" "$PROJECT_NAME"

# Webpage HTML Export config
EXPORT_CONFIG="$VAULT_DIR/.obsidian/plugins/webpage-html-export/data.json"
replace_in_file "$EXPORT_CONFIG" "{{EXPORT_PATH}}" "$EXPORT_PATH_JSON"
replace_in_file "$EXPORT_CONFIG" "{{SITE_NAME}}" "$SITE_NAME"

# Clear the ERR trap on success
trap - ERR

echo ""
echo "Setup complete."
echo ""
echo "Next steps:"
echo "  1. Open '$VAULT_DIR' as an Obsidian vault"
echo "  2. Obsidian will auto-update plugins on first launch"
if [[ -n "$DOMAIN" ]]; then
    echo "  3. Configure GitHub Pages to serve from docs/ with custom domain: $DOMAIN"
else
    echo "  3. Configure GitHub Pages to serve from docs/"
fi
echo "  4. To publish: use the Webpage HTML Export plugin in Obsidian, then commit docs/"
echo ""

# Self-delete
read -rp "Delete this setup script? [Y/n]: " DELETE_SELF
if [[ "${DELETE_SELF:-Y}" =~ ^[Yy]$ ]]; then
    rm -f "$0"
    echo "Cleaned up setup files."
fi
