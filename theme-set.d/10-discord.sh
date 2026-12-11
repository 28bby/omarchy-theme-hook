#!/bin/bash

theme_dir="${omarchy_theme_dir:-$HOME/.config/omarchy/current/theme}"
output_file="$theme_dir/vencord.theme.css"
possible_paths=(
    "$HOME/.config/Vencord/themes"
    "$HOME/.config/vesktop/themes"
    "$HOME/.config/Equicord/themes"
    "$HOME/.config/equibop/themes"
    "/var/lib/flatpak/app/com.discordapp.Discord/themes"
    "/var/lib/flatpak/app/dev.vencord.Vesktop/themes"
    "/var/lib/flatpak/app/io.github.equicord.equibop/themes"
    "$HOME/.var/app/dev.vencord.Vesktop/config/vesktop/themes"
    "$HOME/.var/app/io.github.equicord.equibop/config/equibop/themes"
)

found_paths=()
for path in "${possible_paths[@]}"; do
    if [[ -d "$path" ]]; then
        found_paths+=("$path")
    fi
done

if [[ ${#found_paths[@]} -eq 0 ]]; then
    skipped "Discord"
fi

# Helper to read keys from colors.toml when executed standalone outside theme-set
colors_file="$theme_dir/colors.toml"
[[ -f "$colors_file" ]] || colors_file="$HOME/.local/state/omarchy/current/theme/colors.toml"
[[ -f "$colors_file" ]] || colors_file="$HOME/.config/omarchy/current/theme/colors.toml"

extract_color() {
    local key val
    [[ -f "$colors_file" ]] || return 1
    for key in "$@"; do
        val=$(awk -F'=' -v color="$key" '
            {
                k = $1
                gsub(/^[[:space:]"'\'']+|[[:space:]"'\'']+$/, "", k)
                if (k == color && match($0, /#([0-9a-fA-F]{6})/)) {
                    print substr($0, RSTART + 1, 6)
                    exit
                }
            }
        ' "$colors_file")
        if [[ -n "$val" ]]; then
            printf '%s\n' "$val"
            return 0
        fi
    done
    return 1
}

if [[ -z "${primary_background:-}" || -z "${primary_foreground:-}" ]]; then
    if [[ ! -f "$colors_file" ]]; then
        error "colors.toml not found for Discord theme"
    fi
    primary_foreground=$(extract_color "foreground" "fg" "color7" || true)
    primary_background=$(extract_color "background" "bg" "color0" || true)
    normal_black=$(extract_color "color0" "background" "bg" || true)
    normal_red=$(extract_color "color1" "red" || true)
    normal_green=$(extract_color "color2" "green" || true)
    normal_yellow=$(extract_color "color3" "yellow" || true)
    normal_blue=$(extract_color "color4" "blue" "accent" || true)
    normal_magenta=$(extract_color "color5" "magenta" "purple" || true)
    normal_cyan=$(extract_color "color6" "cyan" || true)
    normal_white=$(extract_color "color7" "light_foreground" "foreground" || true)
    bright_black=$(extract_color "color8" "muted" "dark_foreground" || true)
    bright_red=$(extract_color "color9" "bright_red" "red" || true)
    bright_green=$(extract_color "color10" "bright_green" "green" || true)
    bright_yellow=$(extract_color "color11" "bright_yellow" "yellow" || true)
    bright_blue=$(extract_color "color12" "bright_blue" "blue" "accent" || true)
    bright_magenta=$(extract_color "color13" "bright_magenta" "magenta" "purple" || true)
    bright_cyan=$(extract_color "color14" "bright_cyan" "cyan" || true)
    bright_white=$(extract_color "color15" "bright_foreground" "foreground" || true)
fi

# Reuse Omarchy 4 semantic palette exported by theme-set, falling back to colors.toml
theme_accent="${theme_accent:-$(extract_color "accent" || true)}"
theme_orange="${theme_orange:-$(extract_color "orange" "bright_yellow" "yellow" || true)}"
theme_darker_bg="${theme_darker_background:-$(extract_color "darker_background" "darker_bg" || true)}"
theme_dark_bg="${theme_dark_background:-$(extract_color "dark_background" "dark_bg" || true)}"
theme_lighter_bg="${theme_lighter_background:-$(extract_color "lighter_background" "lighter_bg" || true)}"
theme_selection="${theme_selection:-$(extract_color "selection" "selection_background" || true)}"
theme_muted="${theme_muted:-$(extract_color "muted" || true)}"
theme_dark_fg="${theme_dark_foreground:-$(extract_color "dark_foreground" "dark_fg" || true)}"
theme_light_fg="${theme_light_foreground:-$(extract_color "light_foreground" "light_fg" || true)}"
theme_bright_fg="${theme_bright_foreground:-$(extract_color "bright_foreground" "bright_fg" || true)}"

# Safe fallbacks
normal_red="${normal_red:-$primary_foreground}"
normal_green="${normal_green:-$primary_foreground}"
normal_yellow="${normal_yellow:-$primary_foreground}"
normal_blue="${normal_blue:-$primary_foreground}"
normal_magenta="${normal_magenta:-$normal_blue}"
normal_cyan="${normal_cyan:-$normal_blue}"
bright_red="${bright_red:-$normal_red}"
bright_green="${bright_green:-$normal_green}"
bright_yellow="${bright_yellow:-$normal_yellow}"
bright_blue="${bright_blue:-$normal_blue}"
bright_magenta="${bright_magenta:-$normal_magenta}"
bright_cyan="${bright_cyan:-$normal_cyan}"
bright_white="${bright_white:-$primary_foreground}"
theme_accent="${theme_accent:-$normal_blue}"
theme_orange="${theme_orange:-$normal_yellow}"

clamp_channel() {
    local v=$1
    (( v < 0 )) && v=0
    (( v > 255 )) && v=255
    printf '%d' "$v"
}

shade_hex() {
    local hex=$1 delta=$2 r g b
    r=$(clamp_channel $(( 16#${hex:0:2} + delta )))
    g=$(clamp_channel $(( 16#${hex:2:2} + delta )))
    b=$(clamp_channel $(( 16#${hex:4:2} + delta )))
    printf '%02x%02x%02x' "$r" "$g" "$b"
}

luminance() {
    local hex=$1
    echo $(( (16#${hex:0:2} * 299 + 16#${hex:2:2} * 587 + 16#${hex:4:2} * 114) / 1000 ))
}

hex_to_rgb() {
    local hex="${1#\#}"
    printf '%d, %d, %d' $((16#${hex:0:2})) $((16#${hex:2:2})) $((16#${hex:4:2}))
}

bg_lum=$(luminance "$primary_background")
fg_lum=$(luminance "$primary_foreground")
brand_lum=$(luminance "$theme_accent")
light_file="$theme_dir/light.mode"

c_bg_base="#${primary_background}"

if [[ "${theme_mode:-}" == "light" || -f "$light_file" || ( -z "${theme_mode:-}" && bg_lum -ge 128 ) ]]; then
    is_light=1
    c_bg_lowest="#${theme_darker_bg:-$(shade_hex "$primary_background" -18)}"
    c_bg_lower="#${theme_dark_bg:-$(shade_hex "$primary_background" -10)}"
    c_bg_raised="#${theme_lighter_bg:-$(shade_hex "$primary_background" 8)}"
    c_bg_high="#${theme_selection:-${selection_background:-$(shade_hex "$primary_background" -16)}}"
    c_stroke="#${theme_muted:-$(shade_hex "$primary_background" -28)}"
    c_fg_bright="#${primary_foreground}"
    c_fg_main="#${theme_light_fg:-$primary_foreground}"
    c_fg_muted="#${theme_dark_fg:-$(shade_hex "$primary_foreground" 65)}"
else
    is_light=0
    c_bg_lowest="#${theme_darker_bg:-$(shade_hex "$primary_background" -12)}"
    c_bg_lower="#${theme_dark_bg:-$(shade_hex "$primary_background" -6)}"
    c_bg_raised="#${theme_lighter_bg:-$(shade_hex "$primary_background" 12)}"
    c_bg_high="#${theme_selection:-${selection_background:-$(shade_hex "$primary_background" 22)}}"
    c_stroke="#${theme_muted:-${bright_black:-$(shade_hex "$primary_background" 38)}}"
    c_fg_bright="#${theme_bright_fg:-$bright_white}"
    c_fg_main="#${primary_foreground}"
    c_fg_muted="#${theme_dark_fg:-$(shade_hex "$primary_foreground" -55)}"
fi

c_bg_highest="color-mix(in srgb, ${c_bg_high} 65%, ${c_stroke})"
c_fg_secondary="color-mix(in srgb, ${c_fg_main} 78%, ${c_fg_muted})"
c_border_faint="color-mix(in srgb, ${c_stroke} 42%, ${c_bg_base})"
c_border_subtle="color-mix(in srgb, ${c_stroke} 62%, ${c_bg_base})"
c_border_strong="${c_stroke}"

# High-contrast text on bright brand accent vs darker brand surfaces
if (( bg_lum < fg_lum )); then
    darkest_color="#${primary_background}"
    lightest_color="#${primary_foreground}"
else
    darkest_color="#${primary_foreground}"
    lightest_color="#${primary_background}"
fi

if (( brand_lum >= 128 )); then
    c_on_brand="$darkest_color"
else
    c_on_brand="$lightest_color"
fi

c_brand="#${theme_accent}"
c_brand_rgb=$(hex_to_rgb "$theme_accent")
c_brand_hover="color-mix(in srgb, ${c_brand} 82%, ${lightest_color})"
c_brand_active="color-mix(in srgb, ${c_brand} 78%, ${darkest_color})"
c_brand_soft="color-mix(in srgb, ${c_brand} 16%, transparent)"
c_brand_soft_hover="color-mix(in srgb, ${c_brand} 24%, transparent)"

create_dynamic_theme() {
    mkdir -p "$(dirname "$output_file")"
    cat > "$output_file" << EOF
/**
 * @name Match System (Omarchy)
 * @author @bypass_ & Omarchy Theme Hook
 * @version 2.0.0
 * @description Dynamically matches your full Omarchy palette across Discord & Vesktop (Visual Refresh compatible).
 **/
/* Omarchy theme for Discord/Vencord — auto-generated */

:root,
.theme-dark,
.theme-darker,
.theme-midnight,
.theme-light,
.visual-refresh {
    /* ── Omarchy semantic palette ── */
    --om-bg-lowest: ${c_bg_lowest};
    --om-bg-lower: ${c_bg_lower};
    --om-bg-base: ${c_bg_base};
    --om-bg-raised: ${c_bg_raised};
    --om-bg-high: ${c_bg_high};
    --om-bg-highest: ${c_bg_highest};

    --om-fg-bright: ${c_fg_bright};
    --om-fg-main: ${c_fg_main};
    --om-fg-secondary: ${c_fg_secondary};
    --om-fg-muted: ${c_fg_muted};

    --om-border-faint: ${c_border_faint};
    --om-border-subtle: ${c_border_subtle};
    --om-border-strong: ${c_border_strong};

    --om-brand: ${c_brand};
    --om-brand-hover: ${c_brand_hover};
    --om-brand-active: ${c_brand_active};
    --om-on-brand: ${c_on_brand};

    --om-red: #${normal_red};
    --om-bright-red: #${bright_red};
    --om-orange: #${theme_orange};
    --om-yellow: #${normal_yellow};
    --om-bright-yellow: #${bright_yellow};
    --om-green: #${normal_green};
    --om-bright-green: #${bright_green};
    --om-cyan: #${normal_cyan};
    --om-bright-cyan: #${bright_cyan};
    --om-blue: #${normal_blue};
    --om-bright-blue: #${bright_blue};
    --om-magenta: #${normal_magenta};
    --om-bright-magenta: #${bright_magenta};

    /* ── Layered backgrounds (Visual Refresh + classic Discord tokens) ── */
    --background-base-lowest: var(--om-bg-lowest) !important;
    --background-base-lower: var(--om-bg-lower) !important;
    --background-base-low: var(--om-bg-base) !important;
    --background-base-tertiary: var(--om-bg-lowest) !important;
    --bg-base-primary: var(--om-bg-base) !important;
    --bg-base-secondary: var(--om-bg-lower) !important;
    --bg-base-tertiary: var(--om-bg-lowest) !important;

    --background-primary: var(--om-bg-base) !important;
    --background-secondary: var(--om-bg-lower) !important;
    --background-secondary-alt: var(--om-bg-lowest) !important;
    --background-tertiary: var(--om-bg-lowest) !important;
    --home-background: var(--om-bg-base) !important;
    --chat-background-default: var(--om-bg-base) !important;
    --theme-base-color: var(--om-bg-base) !important;

    --background-surface-high: var(--om-bg-raised) !important;
    --background-surface-higher: var(--om-bg-high) !important;
    --background-surface-highest: var(--om-bg-highest) !important;
    --bg-surface-raised: var(--om-bg-raised) !important;
    --bg-surface-overlay: var(--om-bg-lower) !important;
    --background-floating: var(--om-bg-raised) !important;
    --card-primary-bg: var(--om-bg-raised) !important;
    --card-background-default: var(--om-bg-raised) !important;
    --activity-card-background: var(--om-bg-raised) !important;
    --modal-background: var(--om-bg-base) !important;
    --modal-footer-background: var(--om-bg-lower) !important;
    --user-profile-overlay-background: var(--om-bg-lower) !important;

    --channeltextarea-background: var(--om-bg-raised) !important;
    --input-background: var(--om-bg-raised) !important;
    --input-border: var(--om-border-subtle) !important;
    --deprecated-text-input-bg: var(--om-bg-raised) !important;
    --deprecated-text-input-border: var(--om-border-subtle) !important;
    --background-code: var(--om-bg-lower) !important;
    --background-nested-floating: var(--om-bg-lower) !important;

    /* ── Interactive hover / active / selected states ── */
    --background-modifier-hover: color-mix(in srgb, var(--om-bg-high) 65%, transparent) !important;
    --background-modifier-active: var(--om-bg-high) !important;
    --background-modifier-selected: color-mix(in srgb, var(--om-brand) 18%, var(--om-bg-raised)) !important;
    --background-modifier-accent: var(--om-border-faint) !important;
    --background-mod-subtle: color-mix(in srgb, var(--om-bg-raised) 70%, transparent) !important;
    --background-mod-normal: var(--om-bg-high) !important;
    --background-mod-strong: var(--om-bg-highest) !important;
    --bg-mod-faint: color-mix(in srgb, var(--om-bg-raised) 50%, transparent) !important;
    --bg-mod-subtle: color-mix(in srgb, var(--om-bg-raised) 78%, transparent) !important;
    --bg-mod-strong: var(--om-bg-high) !important;
    --background-accent: var(--om-bg-high) !important;
    --background-message-hover: color-mix(in srgb, var(--om-bg-raised) 55%, transparent) !important;
    --background-message-highlight: color-mix(in srgb, var(--om-brand) 14%, transparent) !important;
    --background-message-highlight-hover: color-mix(in srgb, var(--om-brand) 20%, transparent) !important;
    --background-mentioned: color-mix(in srgb, var(--om-yellow) 11%, transparent) !important;
    --background-mentioned-hover: color-mix(in srgb, var(--om-yellow) 17%, transparent) !important;
    --info-warning-foreground: var(--om-yellow) !important;

    --border-faint: var(--om-border-faint) !important;
    --border-subtle: var(--om-border-subtle) !important;
    --border-normal: var(--om-border-strong) !important;
    --border-strong: var(--om-border-strong) !important;

    /* ── Text hierarchy (clear separation instead of flat white) ── */
    --header-primary: var(--om-fg-bright) !important;
    --header-secondary: var(--om-fg-secondary) !important;
    --text-default: var(--om-fg-main) !important;
    --text-normal: var(--om-fg-main) !important;
    --text-primary: var(--om-fg-bright) !important;
    --text-secondary: var(--om-fg-secondary) !important;
    --text-tertiary: var(--om-fg-muted) !important;
    --text-muted: var(--om-fg-muted) !important;
    --text-subtle: var(--om-fg-muted) !important;
    --chat-text-muted: var(--om-fg-muted) !important;
    --input-placeholder-text: var(--om-fg-muted) !important;
    --channel-text-area-placeholder: var(--om-fg-muted) !important;
    --textbox-markdown-syntax: var(--om-fg-muted) !important;

    --channels-default: var(--om-fg-secondary) !important;
    --channel-icon: var(--om-cyan) !important;
    --icon-muted: var(--om-fg-muted) !important;
    --interactive-normal: var(--om-fg-secondary) !important;
    --interactive-hover: var(--om-fg-bright) !important;
    --interactive-active: var(--om-fg-bright) !important;
    --interactive-muted: var(--om-fg-muted) !important;

    /* ── Semantic accents (brand blue, cyan links, yellow mentions, green/orange/red status) ── */
    --brand-260: var(--om-bright-blue) !important;
    --brand-360: var(--om-brand) !important;
    --brand-400: var(--om-brand) !important;
    --brand-430: var(--om-brand) !important;
    --brand-500: var(--om-brand) !important;
    --brand-500-rgb: ${c_brand_rgb} !important;
    --brand-530: var(--om-brand-hover) !important;
    --brand-560: var(--om-brand-hover) !important;
    --brand-600: var(--om-brand-active) !important;
    --brand-05a: color-mix(in srgb, var(--om-brand) 8%, transparent) !important;
    --brand-10a: color-mix(in srgb, var(--om-brand) 14%, transparent) !important;
    --brand-15a: color-mix(in srgb, var(--om-brand) 20%, transparent) !important;
    --bg-brand: var(--om-brand) !important;
    --blurple-50: var(--om-brand) !important;
    --control-brand-foreground: var(--om-brand) !important;
    --control-brand-foreground-new: var(--om-brand) !important;
    --text-brand: var(--om-brand) !important;

    --text-link: var(--om-bright-cyan) !important;
    --text-link-low-saturation: var(--om-cyan) !important;
    --mention-foreground: var(--om-bright-yellow) !important;
    --mention-background: color-mix(in srgb, var(--om-bright-yellow) 16%, transparent) !important;
    --message-reacted-background: ${c_brand_soft} !important;
    --message-reacted-text: var(--om-bright-blue) !important;

    --text-positive: var(--om-green) !important;
    --text-feedback-positive: var(--om-green) !important;
    --text-feedback-success: var(--om-bright-green) !important;
    --text-warning: var(--om-yellow) !important;
    --text-feedback-warning: var(--om-orange) !important;
    --text-danger: var(--om-red) !important;
    --text-negative: var(--om-red) !important;
    --text-feedback-negative: var(--om-bright-red) !important;

    --status-positive: var(--om-green) !important;
    --status-positive-background: var(--om-green) !important;
    --status-positive-text: var(--om-on-brand) !important;
    --status-success: var(--om-green) !important;
    --status-warning: var(--om-yellow) !important;
    --status-warning-background: var(--om-yellow) !important;
    --status-warning-text: var(--om-on-brand) !important;
    --status-danger: var(--om-red) !important;
    --status-danger-background: var(--om-red) !important;
    --status-danger-text: var(--om-on-brand) !important;
    --status-negative: var(--om-red) !important;
    --badge-notification-background: var(--om-red) !important;

    --green-300: var(--om-bright-green) !important;
    --green-330: var(--om-green) !important;
    --green-360: var(--om-green) !important;
    --yellow-300: var(--om-bright-yellow) !important;
    --yellow-360: var(--om-yellow) !important;
    --teal-430: var(--om-cyan) !important;
    --red: var(--om-red) !important;
    --red-400: var(--om-red) !important;
    --red-460: var(--om-red) !important;
    --red-500: var(--om-red) !important;
    --red-630: var(--om-bright-red) !important;

    /* ── Buttons, controls & notices ── */
    --button-filled-brand-background: var(--om-brand) !important;
    --button-filled-brand-background-hover: var(--om-brand-hover) !important;
    --button-filled-brand-background-active: var(--om-brand-active) !important;
    --button-filled-brand-text: var(--om-on-brand) !important;
    --button-filled-brand-text-hover: var(--om-on-brand) !important;
    --control-background-primary-default: var(--om-brand) !important;
    --control-text-primary-default: var(--om-on-brand) !important;

    --button-secondary-background: var(--om-bg-high) !important;
    --button-secondary-background-hover: var(--om-bg-highest) !important;
    --button-secondary-background-disabled: var(--om-bg-raised) !important;
    --button-secondary-text: var(--om-fg-bright) !important;
    --redesign-button-secondary-background: var(--om-bg-high) !important;

    --button-positive-background: var(--om-green) !important;
    --button-positive-background-hover: var(--om-bright-green) !important;
    --button-outline-positive-border: var(--om-green) !important;
    --button-danger-background: var(--om-red) !important;
    --button-danger-background-hover: var(--om-bright-red) !important;
    --button-outline-danger-border-hover: var(--om-red) !important;

    --checkbox-background-checked: var(--om-brand) !important;
    --checkbox-border-checked: var(--om-brand) !important;
    --checkbox-background-default: var(--om-bg-raised) !important;
    --checkbox-border-default: var(--om-border-strong) !important;
    --redesign-input-control-selected: var(--om-green) !important;

    --menu-item-default-hover-bg: var(--om-bg-high) !important;
    --menu-item-danger-hover-bg: var(--om-red) !important;
    --menu-item-danger-active-bg: var(--om-bright-red) !important;
    --notice-background-positive: var(--om-green) !important;
    --notice-text-positive: var(--om-on-brand) !important;
    --notice-background-warning: var(--om-yellow) !important;
    --notice-text-warning: var(--om-on-brand) !important;
    --notice-background-negative: var(--om-red) !important;
    --notice-text-negative: var(--om-on-brand) !important;
    --polls-victor-fill: var(--om-green) !important;

    /* ── ANSI terminal colors inside code blocks ── */
    --ansi-black: var(--om-bg-lower) !important;
    --ansi-red: var(--om-red) !important;
    --ansi-green: var(--om-green) !important;
    --ansi-yellow: var(--om-yellow) !important;
    --ansi-blue: var(--om-blue) !important;
    --ansi-magenta: var(--om-magenta) !important;
    --ansi-cyan: var(--om-cyan) !important;
    --ansi-white: var(--om-fg-main) !important;
    --ansi-bright-black: var(--om-fg-muted) !important;
    --ansi-bright-red: var(--om-bright-red) !important;
    --ansi-bright-green: var(--om-bright-green) !important;
    --ansi-bright-yellow: var(--om-bright-yellow) !important;
    --ansi-bright-blue: var(--om-bright-blue) !important;
    --ansi-bright-magenta: var(--om-bright-magenta) !important;
    --ansi-bright-cyan: var(--om-bright-cyan) !important;
    --ansi-bright-white: var(--om-fg-bright) !important;

    /* ── Scrollbars ── */
    --scrollbar-auto-thumb: var(--om-border-strong) !important;
    --scrollbar-auto-track: transparent !important;
    --scrollbar-thin-thumb: var(--om-border-subtle) !important;
    --scrollbar-thin-track: transparent !important;
}

/* ── Selection ── */
::selection {
    background-color: var(--om-brand) !important;
    color: var(--om-on-brand) !important;
}

/* ── Layered panels & chrome (Visual Refresh safe attribute selectors) ── */
nav[class*="guilds_"] {
    background-color: var(--om-bg-lowest) !important;
}
div[class*="sidebar_"],
div[class*="sidebarList_"],
nav[class*="container_"][aria-label*="channel" i],
nav[class*="privateChannels_"],
aside[class*="membersWrap_"],
div[class*="members_"] {
    background-color: var(--om-bg-lower) !important;
}
section[class*="panels_"] {
    background-color: var(--om-bg-lowest) !important;
    border-top: 1px solid var(--om-border-faint) !important;
}
main[class*="chatContent_"],
div[class*="chat_"] {
    background-color: var(--om-bg-base) !important;
}
section[class*="title_"][aria-label*="header" i] {
    background-color: var(--om-bg-base) !important;
    border-bottom: 1px solid var(--om-border-faint) !important;
}

/* ── Sidebar categories, channels, timestamps & dividers (rich palette accents) ── */
h2[class*="name_"][class*="container_"],
div[class*="name_"][class*="overflow_"][class*="category"],
span[class*="headerText_"] {
    color: var(--om-bright-cyan) !important;
}
li[class*="containerDefault_"] a[class*="link_"]:hover,
div[class*="interactive_"]:hover {
    background-color: var(--background-modifier-hover) !important;
}
li[class*="modeSelected_"] div[class*="linkTop_"],
li[class*="modeSelected_"] a[class*="link_"],
a[class*="selected_"][class*="link_"] {
    background-color: var(--background-modifier-selected) !important;
}
li[class*="modeSelected_"] div[class*="name_"],
li[class*="modeUnreadImportant_"] div[class*="name_"] {
    color: var(--om-fg-bright) !important;
}
div[class*="unread_"][class*="unreadImportant_"] {
    background-color: var(--om-brand) !important;
}

/* Message timestamps, date dividers & default uncolored usernames */
span[class*="timestamp_"] time,
span[class*="timestampInline_"] time {
    color: color-mix(in srgb, var(--om-yellow) 85%, var(--om-fg-muted)) !important;
}
div[class*="hasContent_"][class*="divider_"] span[class*="content_"] {
    color: var(--om-yellow) !important;
    background-color: var(--om-bg-base) !important;
}
div[class*="isUnread_"][class*="divider_"] {
    border-color: var(--om-red) !important;
}
span[class*="unreadPill_"] {
    background-color: var(--om-red) !important;
    color: var(--om-on-brand) !important;
}
span[class*="unreadPillCapStroke_"] {
    color: var(--om-red) !important;
    fill: var(--om-red) !important;
}
span[class*="username_"]:not([style*="color"]) {
    color: var(--om-bright-magenta) !important;
}

/* Message links, mentions, reactions & embeds */
div[class*="messageContent_"] a {
    color: var(--om-bright-cyan) !important;
}
span[class*="mention"]:not([class*="mentioned"]),
.mention {
    color: var(--om-bright-yellow) !important;
    background-color: color-mix(in srgb, var(--om-bright-yellow) 16%, transparent) !important;
}
.mention:hover {
    color: var(--om-on-brand) !important;
    background-color: var(--om-bright-yellow) !important;
}
div[class*="reaction_"] {
    background-color: var(--om-bg-raised) !important;
    border-color: var(--om-border-faint) !important;
}
div[class*="reactionMe_"] {
    background-color: ${c_brand_soft} !important;
    border-color: var(--om-brand) !important;
}
div[class*="reactionMe_"] div[class*="reactionCount_"] {
    color: var(--om-bright-blue) !important;
}
article[class*="embedFull_"] {
    background-color: var(--om-bg-raised) !important;
    border-left-color: var(--om-magenta);
}
div[class*="blockquoteDivider_"] {
    background-color: var(--om-green) !important;
}

/* Compose bar & search input */
div[class*="channelTextArea_"] div[class*="scrollableContainer_"] {
    background-color: var(--om-bg-raised) !important;
    border: 1px solid var(--om-border-faint) !important;
}
div[class*="channelTextArea_"] div[class*="scrollableContainer_"]:focus-within {
    border-color: var(--om-brand) !important;
}
div[class*="searchBar_"] {
    background-color: var(--om-bg-raised) !important;
    border: 1px solid var(--om-border-faint) !important;
}
div[class*="searchBar_"]:focus-within {
    border-color: var(--om-brand) !important;
}

/* Unread notification badges & voice bars */
div[class*="numberBadge_"] {
    background-color: var(--om-red) !important;
    color: var(--om-on-brand) !important;
}
div[class*="voiceBar_"] div[class*="barText_"] {
    color: var(--om-green) !important;
}
div[class*="mentionsBar_"] div[class*="barText_"] {
    color: var(--om-fg-bright) !important;
}
div[class*="newMessagesBar_"] {
    background-color: var(--om-brand) !important;
}
div[class*="newMessagesBar_"],
div[class*="newMessagesBar_"] button {
    color: var(--om-on-brand) !important;
}

/* Popouts, menus, autocomplete & tooltips */
div[class*="autocomplete_"],
div[class*="menu_"][role="menu"],
div[class*="popout_"],
div[class*="tooltip_"] {
    border-color: var(--om-border-subtle) !important;
}

/* ── Inline code & full Highlight.js syntax palette ── */
code.inline,
div[class*="markup_"] code.inline {
    background-color: var(--om-bg-lower) !important;
    color: var(--om-green) !important;
    border: 1px solid var(--om-border-faint) !important;
}
pre code.hljs {
    background-color: var(--om-bg-lower) !important;
    color: var(--om-fg-main) !important;
    border: 1px solid var(--om-border-faint) !important;
}
.hljs-comment,
.hljs-quote,
.hljs-meta {
    color: var(--om-fg-muted) !important;
    font-style: italic;
}
.hljs-keyword,
.hljs-selector-tag,
.hljs-operator {
    color: var(--om-bright-magenta) !important;
}
.hljs-string,
.hljs-regexp,
.hljs-addition,
.hljs-selector-pseudo,
.hljs-section {
    color: var(--om-green) !important;
}
.hljs-number,
.hljs-literal,
.hljs-built_in,
.hljs-builtin-name,
.hljs-type {
    color: var(--om-orange) !important;
}
.hljs-title,
.hljs-title\.function_,
.hljs-function {
    color: var(--om-blue) !important;
}
.hljs-title\.class_,
.hljs-class,
.hljs-subst,
.hljs-symbol {
    color: var(--om-bright-cyan) !important;
}
.hljs-attr,
.hljs-attribute,
.hljs-selector-class,
.hljs-selector-id {
    color: var(--om-yellow) !important;
}
.hljs-variable,
.hljs-template-variable,
.hljs-tag,
.hljs-name,
.hljs-deletion {
    color: var(--om-red) !important;
}
.hljs-params {
    color: var(--om-fg-bright) !important;
}

/* ── Status icons recolor ── */
svg[fill^="#d83a42"], rect[fill^="#d83a42"], path[fill^="#d83a42"],
svg[fill^="#d83a41"], rect[fill^="#d83a41"], path[fill^="#d83a41"],
svg[fill^="#f23f42"], rect[fill^="#f23f42"], path[fill^="#f23f42"] {
    fill: var(--om-red) !important;
}
svg[fill^="#ca9654"], rect[fill^="#ca9654"], path[fill^="#ca9654"],
svg[fill^="#cc954c"], rect[fill^="#cc954c"], path[fill^="#cc954c"],
svg[fill^="#f0b232"], rect[fill^="#f0b232"], path[fill^="#f0b232"] {
    fill: var(--om-yellow) !important;
}
path[fill^="#43a25a"], svg[fill^="#43a25a"], rect[fill^="#43a25a"],
path[fill^="#40a258"], svg[fill^="#40a258"], rect[fill^="#40a258"],
path[fill^="#23a55a"], svg[fill^="#23a55a"], rect[fill^="#23a55a"] {
    fill: var(--om-green) !important;
}
svg[fill^="#83838b"], rect[fill^="#83838b"], path[fill^="#83838b"],
svg[fill^="#82838b"], rect[fill^="#82838b"], path[fill^="#82838b"],
svg[fill^="#80848e"], rect[fill^="#80848e"], path[fill^="#80848e"] {
    fill: var(--om-fg-muted) !important;
}

* {
    text-rendering: optimizeLegibility !important;
}
EOF
}

deploy_theme() {
    for path in "${found_paths[@]}"; do
        rm -f "$path/vencord.theme.css"
        cp -f "$output_file" "$path/vencord.theme.css"

        for file in "$path"/*; do
            if [[ -f "$file" ]]; then
                touch "$file"
            fi
        done
    done
}

# Respect a hand-crafted vencord.theme.css shipped by an Omarchy theme,
# while always regenerating our own auto-generated file when the hook updates.
if [[ -f "$output_file" ]] && ! grep -qE "Match System|omarchy-discord\.theme\.css|Omarchy theme for Discord/Vencord — auto-generated" "$output_file" 2>/dev/null; then
    deploy_theme
else
    create_dynamic_theme
    deploy_theme
fi

success "Discord theme updated!"
exit 0
