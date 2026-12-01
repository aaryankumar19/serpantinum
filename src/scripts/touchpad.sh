#!/usr/bin/env bash

source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/caching.sh" 2>/dev/null || true

CONF="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/config/settings.lua"
SETTINGS_JSON="${XDG_CONFIG_HOME:-$HOME/.config}/serpantinum/settings.json"
ACTION="${1:-}"
VAL="${2:-}"

get_touchpad_names() {
    local names
    names=$(hyprctl devices -j 2>/dev/null | jq -r '[.mice[].name | select(test("touchpad"; "i"))] | unique | .[]' 2>/dev/null)
    if [[ -z "$names" ]]; then
        echo "elan1200:00-04f3:3087-touchpad"
    else
        echo "$names"
    fi
}

update_conf() {
    local key="$1"
    local val="$2"
    [[ -f "$CONF" ]] || return 0
    case "$key" in
        enabled)
            local dev
            while IFS= read -r dev; do
                [[ -z "$dev" ]] && continue
                if grep -q "name *= *\"$dev\"" "$CONF" 2>/dev/null; then
                    sed -i "/name *= *\"$dev\"/,/}/s/\(enabled *= *\)[a-z]*/\1$val/" "$CONF"
                else
                    cat <<EOF >> "$CONF"

hl.device({
    name = "$dev",
    enabled = $val,
})
EOF
                fi
            done < <(get_touchpad_names)
            ;;
        sensitivity)
            if grep -q "sensitivity *=" "$CONF" 2>/dev/null; then
                sed -i "s/\(sensitivity *= *\)[-0-9.]*/\1$val/" "$CONF"
            else
                sed -i "/accel_profile *=/a \    sensitivity = $val," "$CONF"
            fi
            ;;
        natural_scroll)
            if grep -q "natural_scroll *=" "$CONF" 2>/dev/null; then
                sed -i "s/\(natural_scroll *= *\)[a-z]*/\1$val/" "$CONF"
            fi
            ;;
        disable_while_typing)
            if grep -q "disable_while_typing *=" "$CONF" 2>/dev/null; then
                sed -i "s/\(disable_while_typing *= *\)[a-z]*/\1$val/" "$CONF"
            fi
            ;;
        accel_profile)
            if grep -q "accel_profile *=" "$CONF" 2>/dev/null; then
                sed -i "s/\(accel_profile *= *\)\"[^\"]*\"/\1\"$val\"/" "$CONF"
            fi
            ;;
    esac
}

case "$ACTION" in
    set-enabled)
        [[ -n "$VAL" ]] || exit 1
        update_conf "enabled" "$VAL"
        while IFS= read -r dev; do
            [[ -z "$dev" ]] && continue
            hyprctl eval "hl.device({ name = \"$dev\", enabled = $VAL })" 2>/dev/null || true
        done < <(get_touchpad_names)
        hyprctl reload 2>/dev/null || true

        if [ -f "$SETTINGS_JSON" ] && command -v jq >/dev/null 2>&1; then
            tmp=$(mktemp "${SETTINGS_JSON}.tmp.XXXXXX")
            jq --argjson en "$VAL" '.touchpad = ((.touchpad // {}) + {enabled: $en})' "$SETTINGS_JSON" > "$tmp" && mv "$tmp" "$SETTINGS_JSON"
        fi

        main_qml="${MAIN_QML:-$(find "$SERPANTINUM_DIR/quickshell" -type f \( -name "Shell.qml" -o -name "Bar.qml" \) 2>/dev/null | head -n 1)}"
        if [ -n "$main_qml" ]; then
            quickshell -p "$main_qml" ipc call osd displayToggle "touchpad" "$VAL" 2>/dev/null || true
        else
            quickshell ipc call osd displayToggle "touchpad" "$VAL" 2>/dev/null || true
        fi
        ;;
    toggle)
        cur="true"
        if [ -f "$SETTINGS_JSON" ] && command -v jq >/dev/null 2>&1; then
            cur=$(jq -r 'if .touchpad.enabled != null then .touchpad.enabled else true end' "$SETTINGS_JSON" 2>/dev/null)
        elif grep -q "enabled *= *false" "$CONF" 2>/dev/null; then
            cur="false"
        fi

        next="false"
        if [ "$cur" = "false" ]; then
            next="true"
        fi

        update_conf "enabled" "$next"
        while IFS= read -r dev; do
            [[ -z "$dev" ]] && continue
            hyprctl eval "hl.device({ name = \"$dev\", enabled = $next })" 2>/dev/null || true
        done < <(get_touchpad_names)

        if [ -f "$SETTINGS_JSON" ] && command -v jq >/dev/null 2>&1; then
            tmp=$(mktemp "${SETTINGS_JSON}.tmp.XXXXXX")
            jq --argjson en "$next" '.touchpad = ((.touchpad // {}) + {enabled: $en})' "$SETTINGS_JSON" > "$tmp" && mv "$tmp" "$SETTINGS_JSON"
        fi

        main_qml="${MAIN_QML:-$(find "$SERPANTINUM_DIR/quickshell" -type f \( -name "Shell.qml" -o -name "Bar.qml" \) 2>/dev/null | head -n 1)}"
        if [ -n "$main_qml" ]; then
            quickshell -p "$main_qml" ipc call osd displayToggle "touchpad" "$next" 2>/dev/null || true
        else
            quickshell ipc call osd displayToggle "touchpad" "$next" 2>/dev/null || true
        fi
        echo "$next"
        ;;
    set-speed|sensitivity)
        [[ -n "$VAL" ]] || exit 1
        update_conf "sensitivity" "$VAL"
        hyprctl eval "hl.config({ input = { sensitivity = $VAL } })" 2>/dev/null || true
        hyprctl reload 2>/dev/null || true
        ;;
    live-speed)
        [[ -n "$VAL" ]] || exit 1
        hyprctl eval "hl.config({ input = { sensitivity = $VAL } })" 2>/dev/null || true
        ;;
    set-natural-scroll)
        [[ -n "$VAL" ]] || exit 1
        update_conf "natural_scroll" "$VAL"
        hyprctl eval "hl.config({ input = { touchpad = { natural_scroll = $VAL } } })" 2>/dev/null || true
        hyprctl reload 2>/dev/null || true
        ;;
    set-disable-while-typing)
        [[ -n "$VAL" ]] || exit 1
        update_conf "disable_while_typing" "$VAL"
        hyprctl eval "hl.config({ input = { touchpad = { disable_while_typing = $VAL } } })" 2>/dev/null || true
        hyprctl reload 2>/dev/null || true
        ;;
    set-accel-profile)
        [[ -n "$VAL" ]] || exit 1
        update_conf "accel_profile" "$VAL"
        hyprctl eval "hl.config({ input = { accel_profile = \"$VAL\" } })" 2>/dev/null || true
        hyprctl reload 2>/dev/null || true
        ;;
    reset)
        update_conf "enabled" "true"
        update_conf "sensitivity" "0.0"
        update_conf "natural_scroll" "true"
        update_conf "disable_while_typing" "false"
        update_conf "accel_profile" "flat"
        while IFS= read -r dev; do
            [[ -z "$dev" ]] && continue
            hyprctl eval "hl.device({ name = \"$dev\", enabled = true })" 2>/dev/null || true
        done < <(get_touchpad_names)
        hyprctl eval "hl.config({ input = { sensitivity = 0.0, accel_profile = \"flat\", touchpad = { natural_scroll = true, disable_while_typing = false } } })" 2>/dev/null || true
        hyprctl reload 2>/dev/null || true
        ;;
    get)
        sens=$(hyprctl getoption input:sensitivity -j 2>/dev/null | jq -r '.float // 0.0' 2>/dev/null || echo "0.0")
        en="true"
        if [ -f "$SETTINGS_JSON" ] && command -v jq >/dev/null 2>&1; then
            en=$(jq -r 'if .touchpad.enabled != null then .touchpad.enabled else true end' "$SETTINGS_JSON" 2>/dev/null)
        elif grep -q "enabled *= *false" "$CONF" 2>/dev/null; then
            en="false"
        fi
        echo "{\"sensitivity\": $sens, \"enabled\": $en}"
        ;;
    *)
        echo "Usage: $0 {set-enabled <bool>|toggle|set-speed <val>|live-speed <val>|set-natural-scroll <bool>|set-disable-while-typing <bool>|set-accel-profile <profile>|reset|get}" >&2
        exit 1
        ;;
esac
