#!/bin/bash

set -e

use_local=false
no_wait=false
for arg in "$@"; do
    case "$arg" in
        --local)
            use_local=true
            ;;
        --no-wait)
            no_wait=true
            ;;
        -h|--help)
            echo "Usage: install.sh [--local] [--no-wait]"
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            echo "Usage: install.sh [--local] [--no-wait]" >&2
            exit 1
            ;;
    esac
done

# Auto-detect local repository when executed from a checkout (not piped via curl | bash)
script_dir=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    if [[ -f "$script_dir/thctl" && -f "$script_dir/theme-set" && -d "$script_dir/theme-set.d" ]]; then
        use_local=true
    fi
fi

# Install prerequisites
if ! pacman -Qi "adw-gtk-theme" &>/dev/null; then
    gum style --border normal --border-foreground 6 --padding "1 2" \
    "\"adw-gtk-theme\" is required to theme GTK applications."

    if gum confirm "Would you like to install \"adw-gtk-theme\"?"; then
        sudo pacman -S adw-gtk-theme
    fi
fi

tmp_clone_dir=""
cleanup() {
    if [[ -n "$tmp_clone_dir" && -d "$tmp_clone_dir" ]]; then
        rm -rf "$tmp_clone_dir"
    fi
}
trap cleanup EXIT

if [[ "$use_local" == true ]]; then
    source_dir="${script_dir:-$PWD}"
    if [[ ! -f "$source_dir/thctl" || ! -f "$source_dir/theme-set" || ! -d "$source_dir/theme-set.d" ]]; then
        echo "Error: local repository files not found in $source_dir" >&2
        exit 1
    fi
    echo -e "Installing theme hook from local directory ($source_dir).."
else
    tmp_clone_dir=$(mktemp -d)
    echo -e "Downloading theme hook.."
    git clone --depth 1 https://github.com/imbypass/omarchy-theme-hook.git "$tmp_clone_dir" > /dev/null 2>&1
    source_dir="$tmp_clone_dir"
fi

# Remove any old update alias or legacy thctl location
rm -rf "$HOME/.local/share/omarchy/bin/theme-hook-update" "$HOME/.local/share/omarchy/bin/thctl" > /dev/null 2>&1 || true

# Install thctl into ~/.local/bin so it survives Omarchy 4+ upgrades and stays on PATH
mkdir -p "$HOME/.local/bin"
cp -f "$source_dir/thctl" "$HOME/.local/bin/thctl"
chmod +x "$HOME/.local/bin/thctl"

# Copy theme-set hook to Omarchy hooks directory
mkdir -p "$HOME/.config/omarchy/hooks"
cp -f "$source_dir/theme-set" "$HOME/.config/omarchy/hooks/theme-set"

# Record any currently disabled hooklettes (from theme-hook.d and legacy theme-set.d)
# so updates and migrations preserve their disabled state
hooks_dir="$HOME/.config/omarchy/hooks/theme-hook.d"
legacy_hooks_dir="$HOME/.config/omarchy/hooks/theme-set.d"
declare -A disabled_hooks=()
for dir in "$legacy_hooks_dir" "$hooks_dir"; do
    if [[ -d "$dir" ]]; then
        for existing_hook in "$dir"/*.sh; do
            [[ -f "$existing_hook" ]] || continue
            if [[ ! -x "$existing_hook" ]]; then
                hook_name=$(basename "$existing_hook" .sh)
                hook_name=${hook_name#*-}
                disabled_hooks["$hook_name"]=1
            fi
        done
    fi
done

# Remove legacy hooklettes from theme-set.d/ so Omarchy 4's omarchy-hook
# does not double-execute them without helper functions
if [[ -d "$legacy_hooks_dir" ]]; then
    for old_hook in "$source_dir/theme-set.d"/*; do
        rm -f "$legacy_hooks_dir/$(basename "$old_hook")"
    done
    rmdir "$legacy_hooks_dir" 2>/dev/null || true
fi

# Create theme hook directory and copy scripts and helper libraries
mkdir -p "$hooks_dir"
cp -f "$source_dir/theme-set.d"/* "$hooks_dir/"

# Remember local checkout path so 'thctl update' stays on the local repo
source_marker="$HOME/.config/omarchy/hooks/.theme-hook-source"
if [[ "$use_local" == true ]]; then
    printf '%s\n' "$source_dir" > "$source_marker"
else
    rm -f "$source_marker"
fi

# Update permissions, keeping previously disabled hooklettes disabled
chmod +x "$HOME/.config/omarchy/hooks/theme-set"
chmod +x "$hooks_dir"/*.sh
if (( ${#disabled_hooks[@]} > 0 )); then
    for installed_hook in "$hooks_dir"/*.sh; do
        [[ -f "$installed_hook" ]] || continue
        hook_name=$(basename "$installed_hook" .sh)
        hook_name=${hook_name#*-}
        if [[ -n "${disabled_hooks[$hook_name]:-}" ]]; then
            chmod -x "$installed_hook"
        fi
    done
fi

# Update Omarchy theme
echo "Running theme hook.."
omarchy-hook theme-set

if [[ "$no_wait" != true ]]; then
    omarchy-show-done
fi
