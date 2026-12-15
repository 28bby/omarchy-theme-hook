#!/bin/bash

# Dynamic full-palette theme extension generator for Chromium-based browsers
# (Google Chrome, Chromium, Brave, Vivaldi).
# Generates an unpacked Chrome Theme (manifest.json) from the active Omarchy
# colors.toml palette at ~/.config/omarchy/chrome-theme/ so every UI surface
# (tab bar, toolbar, active/inactive tabs, bookmarks, omnibox, icons, NTP)
# reflects the real theme colors instead of Material You's single seed color.

set -euo pipefail

# Standalone fallbacks when invoked directly outside theme-set
if ! declare -F success >/dev/null 2>&1; then
    success() { printf '[SUCCESS] %s\n' "$*"; }
    warning() { printf '[WARNING] %s\n' "$*" >&2; }
    error() { printf '[ERROR] %s\n' "$*" >&2; exit 1; }
    skipped() { printf '[SKIPPED] %s not found. Skipping..\n' "$*"; exit 0; }
    require_restart() { :; }
fi

has_chromium_browser=false
for bin in google-chrome-stable google-chrome chromium brave brave-browser vivaldi vivaldi-stable; do
    if command -v "$bin" >/dev/null 2>&1; then
        has_chromium_browser=true
        break
    fi
done
if [[ "$has_chromium_browser" == false ]]; then
    for cfg_dir in \
        "${XDG_CONFIG_HOME:-$HOME/.config}/google-chrome" \
        "${XDG_CONFIG_HOME:-$HOME/.config}/chromium" \
        "${XDG_CONFIG_HOME:-$HOME/.config}/BraveSoftware/Brave-Browser" \
        "${XDG_CONFIG_HOME:-$HOME/.config}/vivaldi"; do
        if [[ -d "$cfg_dir" ]]; then
            has_chromium_browser=true
            break
        fi
    done
fi

if [[ "$has_chromium_browser" == false ]]; then
    skipped "Chrome/Chromium"
fi

theme_dir="${omarchy_theme_dir:-$HOME/.local/state/omarchy/current/theme}"
[[ -d "$theme_dir" ]] || theme_dir="$HOME/.config/omarchy/current/theme"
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

strip_hash() {
    local v="${1#\#}"
    printf '%s' "${v,,}"
}

hex_luminance() {
    local hex="${1#\#}"
    local r=$((16#${hex:0:2}))
    local g=$((16#${hex:2:2}))
    local b=$((16#${hex:4:2}))
    printf '%d' $(( (r * 299 + g * 587 + b * 114) / 1000 ))
}

shade_hex() {
    local hex="${1#\#}"
    local delta="$2"
    local r=$((16#${hex:0:2} + delta))
    local g=$((16#${hex:2:2} + delta))
    local b=$((16#${hex:4:2} + delta))
    (( r < 0 )) && r=0; (( r > 255 )) && r=255
    (( g < 0 )) && g=0; (( g > 255 )) && g=255
    (( b < 0 )) && b=0; (( b > 255 )) && b=255
    printf '%02x%02x%02x' "$r" "$g" "$b"
}

mix_hex() {
    local c1="${1#\#}"
    local c2="${2#\#}"
    local pct="$3"
    local inv=$((100 - pct))
    local r=$(( (16#${c1:0:2} * pct + 16#${c2:0:2} * inv) / 100 ))
    local g=$(( (16#${c1:2:2} * pct + 16#${c2:2:2} * inv) / 100 ))
    local b=$(( (16#${c1:4:2} * pct + 16#${c2:4:2} * inv) / 100 ))
    (( r < 0 )) && r=0; (( r > 255 )) && r=255
    (( g < 0 )) && g=0; (( g > 255 )) && g=255
    (( b < 0 )) && b=0; (( b > 255 )) && b=255
    printf '%02x%02x%02x' "$r" "$g" "$b"
}

hex_to_rgb_json() {
    local hex="${1#\#}"
    printf '[%d, %d, %d]' "$((16#${hex:0:2}))" "$((16#${hex:2:2}))" "$((16#${hex:4:2}))"
}

pick_contrast_color() {
    local bg="$1"
    local min_diff="$2"
    shift 2
    local bg_lum cand cand_lum diff
    bg_lum=$(hex_luminance "$bg")
    for cand in "$@"; do
        cand=$(strip_hash "$cand")
        [[ "$cand" =~ ^[0-9a-f]{6}$ ]] || continue
        cand_lum=$(hex_luminance "$cand")
        diff=$(( cand_lum - bg_lum ))
        (( diff < 0 )) && diff=$((-diff))
        if (( diff >= min_diff )); then
            printf '%s' "$cand"
            return 0
        fi
    done
    printf '%s' "$(strip_hash "${!#}")"
}

# Resolve palette from theme-set environment or colors.toml fallback
c_bg=$(strip_hash "${primary_background:-$(extract_color background bg color0 || printf '1a1b26')}")
c_fg=$(strip_hash "${primary_foreground:-$(extract_color foreground fg color7 || printf 'a9b1d6')}")

bg_lum=$(hex_luminance "$c_bg")
fg_lum=$(hex_luminance "$c_fg")
is_light=false
(( bg_lum > fg_lum )) && is_light=true

if [[ "$is_light" == true ]]; then
    default_dark_bg=$(shade_hex "$c_bg" -14)
    default_darker_bg=$(shade_hex "$c_bg" -24)
    default_lighter_bg=$(shade_hex "$c_bg" 12)
    default_muted=$(shade_hex "$c_bg" -45)
    default_bright_fg=$(shade_hex "$c_fg" -18)
    default_dark_fg=$(shade_hex "$c_fg" 55)
else
    default_dark_bg=$(shade_hex "$c_bg" -10)
    default_darker_bg=$(shade_hex "$c_bg" -18)
    default_lighter_bg=$(shade_hex "$c_bg" 14)
    default_muted=$(shade_hex "$c_bg" 42)
    default_bright_fg=$(shade_hex "$c_fg" 24)
    default_dark_fg=$(shade_hex "$c_fg" -60)
fi

c_dark_bg=$(strip_hash "${theme_dark_bg:-$(extract_color dark_background || printf '%s' "$default_dark_bg")}")
c_darker_bg=$(strip_hash "${theme_darker_bg:-$(extract_color darker_background || printf '%s' "$default_darker_bg")}")
c_lighter_bg=$(strip_hash "${theme_lighter_bg:-$(extract_color lighter_background || printf '%s' "$default_lighter_bg")}")
c_selection=$(strip_hash "${theme_selection:-${selection_background:-$(extract_color selection selection_background || printf '%s' "$c_lighter_bg")}}")
c_muted=$(strip_hash "${theme_muted:-$(extract_color muted color8 || printf '%s' "$default_muted")}")
c_bright_fg=$(strip_hash "${theme_bright_fg:-$(extract_color bright_foreground color15 || printf '%s' "$default_bright_fg")}")
c_light_fg=$(strip_hash "${theme_light_fg:-$(extract_color light_foreground || printf '%s' "$c_bright_fg")}")
c_dark_fg=$(strip_hash "${theme_dark_fg:-$(extract_color dark_foreground || printf '%s' "$default_dark_fg")}")

c_accent=$(strip_hash "${theme_accent:-$(extract_color accent blue color4 || printf '7aa2f7')}")
c_blue=$(strip_hash "${normal_blue:-$(extract_color blue color4 || printf '%s' "$c_accent")}")
c_bright_blue=$(strip_hash "${bright_blue:-$(extract_color bright_blue color12 || printf '%s' "$c_blue")}")
c_green=$(strip_hash "${normal_green:-$(extract_color green color2 || printf '9ece6a')}")
c_bright_green=$(strip_hash "${bright_green:-$(extract_color bright_green color10 || printf '%s' "$c_green")}")
c_cyan=$(strip_hash "${normal_cyan:-$(extract_color cyan color6 || printf '449dab')}")
c_bright_cyan=$(strip_hash "${bright_cyan:-$(extract_color bright_cyan color14 || printf '%s' "$c_cyan")}")
c_magenta=$(strip_hash "${normal_magenta:-$(extract_color magenta color5 || printf 'ad8ee6')}")
c_bright_magenta=$(strip_hash "${bright_magenta:-$(extract_color bright_magenta color13 || printf '%s' "$c_magenta")}")
c_yellow=$(strip_hash "${normal_yellow:-$(extract_color yellow color3 || printf 'e0af68')}")
c_bright_yellow=$(strip_hash "${bright_yellow:-$(extract_color bright_yellow color11 || printf '%s' "$c_yellow")}")

# Cohesive Teams/Omarchy-inspired mapping: layered surface depth (dark frame ->
# elevated active tab/toolbar -> sunken omnibox), crisp neutral foreground for
# primary text, and a tight 2-accent hierarchy (accent blue icons + purple bookmarks/accents).
c_frame="$c_darker_bg"
c_ntp_bg="$c_bg"

if [[ "$is_light" == true ]]; then
    c_frame_inactive="$c_dark_bg"
    c_bg_tab="$c_dark_bg"
    c_toolbar="$c_bg"
    c_omnibox="$c_lighter_bg"
    c_incognito_frame=$(mix_hex "$c_magenta" "$c_darker_bg" 24)
    c_incognito_inactive=$(mix_hex "$c_magenta" "$c_darker_bg" 14)
    c_button_bg=$(mix_hex "$c_magenta" "$c_selection" 22)
    c_ntp_hdr=$(mix_hex "$c_magenta" "$c_lighter_bg" 16)
    c_tab_bg_text="$c_fg"
    c_tab_bg_text_inactive=$(mix_hex "$c_fg" "$c_frame_inactive" 65)
    c_separator=$(mix_hex "$c_magenta" "$c_muted" 45)
    c_bookmark_text=$(pick_contrast_color "$c_toolbar" 70 "$c_magenta" "$c_bright_magenta" "$c_fg")
    ntp_logo_alt=0
else
    c_frame_inactive="$c_darker_bg"
    c_bg_tab="$c_bg"
    c_toolbar="$c_lighter_bg"
    c_omnibox="$c_dark_bg"
    c_incognito_frame=$(mix_hex "$c_magenta" "$c_darker_bg" 30)
    c_incognito_inactive=$(mix_hex "$c_magenta" "$c_darker_bg" 16)
    c_button_bg=$(mix_hex "$c_magenta" "$c_selection" 28)
    c_ntp_hdr=$(mix_hex "$c_magenta" "$c_lighter_bg" 22)
    c_tab_bg_text="$c_fg"
    c_tab_bg_text_inactive=$(mix_hex "$c_fg" "$c_dark_fg" 55)
    c_separator=$(mix_hex "$c_magenta" "$c_muted" 45)
    c_bookmark_text=$(pick_contrast_color "$c_toolbar" 70 "$c_bright_magenta" "$c_magenta" "$c_bright_fg" "$c_fg")
    ntp_logo_alt=1
fi

c_toolbar_icon=$(pick_contrast_color "$c_toolbar" 65 "$c_accent" "$c_bright_blue" "$c_blue" "$c_bright_fg")
c_tab_text=$(pick_contrast_color "$c_toolbar" 85 "$c_bright_fg" "$c_light_fg" "$c_fg")
c_omnibox_text=$(pick_contrast_color "$c_omnibox" 85 "$c_bright_fg" "$c_light_fg" "$c_fg")
c_toolbar_text=$(pick_contrast_color "$c_toolbar" 85 "$c_bright_fg" "$c_light_fg" "$c_fg")
c_ntp_text=$(pick_contrast_color "$c_ntp_bg" 85 "$c_bright_fg" "$c_light_fg" "$c_fg")
c_ntp_link=$(pick_contrast_color "$c_ntp_bg" 65 "$c_accent" "$c_bright_blue" "$c_blue" "$c_bright_fg")

# Resolve active theme name for display in chrome://extensions
theme_name="Omarchy"
for name_file in "$HOME/.local/state/omarchy/current/theme.name" "$HOME/.config/omarchy/current/theme.name"; do
    if [[ -f "$name_file" ]]; then
        raw_name=$(<"$name_file")
        if [[ -n "$raw_name" ]]; then
            theme_name="Omarchy ($raw_name)"
            break
        fi
    fi
done
if [[ "$theme_name" == "Omarchy" && -L "$HOME/.config/omarchy/current/theme" ]]; then
    raw_name=$(basename "$(readlink -f "$HOME/.config/omarchy/current/theme")")
    [[ -n "$raw_name" ]] && theme_name="Omarchy ($raw_name)"
fi

# Valid Chrome 4-part dotted version (each segment 0..65535, no leading zeros)
ext_version=$(printf '1.%d.%d.%d' "$((10#$(date +%m%d)))" "$((10#$(date +%H%M)))" "$((10#$(date +%S)))")

ext_dir="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/chrome-theme"
mkdir -p "$ext_dir"
# Remove Chrome's compiled theme cache so Chrome rebuilds it from the updated
# manifest.json automatically on restart (without needing "Load unpacked" again)
rm -f "$ext_dir/Cached Theme.pak"
manifest_file="$ext_dir/manifest.json"

cat > "$manifest_file" << JSONEOF
{
  "manifest_version": 3,
  "name": "${theme_name}",
  "version": "${ext_version}",
  "description": "Dynamic full-palette Omarchy theme generated from colors.toml",
  "theme": {
    "colors": {
      "frame": $(hex_to_rgb_json "$c_frame"),
      "frame_inactive": $(hex_to_rgb_json "$c_frame_inactive"),
      "frame_incognito": $(hex_to_rgb_json "$c_incognito_frame"),
      "frame_incognito_inactive": $(hex_to_rgb_json "$c_incognito_inactive"),
      "background_tab": $(hex_to_rgb_json "$c_bg_tab"),
      "background_tab_inactive": $(hex_to_rgb_json "$c_frame_inactive"),
      "background_tab_incognito": $(hex_to_rgb_json "$c_incognito_frame"),
      "background_tab_incognito_inactive": $(hex_to_rgb_json "$c_incognito_inactive"),
      "toolbar": $(hex_to_rgb_json "$c_toolbar"),
      "toolbar_text": $(hex_to_rgb_json "$c_toolbar_text"),
      "toolbar_button_icon": $(hex_to_rgb_json "$c_toolbar_icon"),
      "toolbar_field_separator": $(hex_to_rgb_json "$c_separator"),
      "tab_text": $(hex_to_rgb_json "$c_tab_text"),
      "tab_background_text": $(hex_to_rgb_json "$c_tab_bg_text"),
      "tab_background_text_inactive": $(hex_to_rgb_json "$c_tab_bg_text_inactive"),
      "tab_background_text_incognito": $(hex_to_rgb_json "$c_tab_bg_text"),
      "tab_background_text_incognito_inactive": $(hex_to_rgb_json "$c_tab_bg_text_inactive"),
      "bookmark_text": $(hex_to_rgb_json "$c_bookmark_text"),
      "omnibox_background": $(hex_to_rgb_json "$c_omnibox"),
      "omnibox_text": $(hex_to_rgb_json "$c_omnibox_text"),
      "button_background": $(hex_to_rgb_json "$c_button_bg"),
      "window_control_background": $(hex_to_rgb_json "$c_frame"),
      "ntp_background": $(hex_to_rgb_json "$c_ntp_bg"),
      "ntp_text": $(hex_to_rgb_json "$c_ntp_text"),
      "ntp_link": $(hex_to_rgb_json "$c_ntp_link"),
      "ntp_header": $(hex_to_rgb_json "$c_ntp_hdr")
    },
    "properties": {
      "ntp_background_alignment": "center",
      "ntp_logo_alternate": ${ntp_logo_alt}
    }
  }
}
JSONEOF

# Mirror into the current Omarchy theme folder if writable
if [[ -d "$theme_dir" && -w "$theme_dir" ]]; then
    mkdir -p "$theme_dir/chrome-theme"
    cp -f "$manifest_file" "$theme_dir/chrome-theme/manifest.json"
fi

# Warn if a managed BrowserThemeColor policy is active for an installed browser (it overrides theme extensions)
if { command -v google-chrome-stable >/dev/null 2>&1 || command -v google-chrome >/dev/null 2>&1; } \
    && [[ -f /etc/opt/chrome/policies/managed/color.json ]] \
    && grep -q '"BrowserThemeColor"' /etc/opt/chrome/policies/managed/color.json 2>/dev/null; then
    warning "Managed policy /etc/opt/chrome/policies/managed/color.json sets BrowserThemeColor, which overrides Chrome theme extensions. Remove it to let the Omarchy Chrome theme take effect."
fi
if command -v chromium >/dev/null 2>&1 \
    && [[ -f /etc/chromium/policies/managed/color.json ]] \
    && grep -q '"BrowserThemeColor"' /etc/chromium/policies/managed/color.json 2>/dev/null; then
    warning "Managed policy /etc/chromium/policies/managed/color.json sets BrowserThemeColor, which overrides Chromium theme extensions. Remove it to let the Omarchy Chrome theme take effect."
fi

# Notify user to reload/restart running Chromium browsers to pick up updated manifest.json colors
for proc_name in chrome chromium brave vivaldi-bin; do
    if pgrep -x "$proc_name" >/dev/null 2>&1; then
        require_restart "$proc_name"
    fi
done

success "Chrome/Chromium theme extension updated ($ext_dir)!"
exit 0
