#!/usr/bin/env bash
# Pick a workspace and the screen to move it to, using wofi.
# Waybar doesn't say which workspace button was clicked, so every workspace is
# listed, with the current one first. Focus follows the moved workspace.

# Right-clicking again closes the picker
pkill -x wofi && exit 0

outputs=$(swaymsg -t get_outputs -r | jq -c '[.[] | select(.active)]')
workspaces=$(swaymsg -t get_workspaces -r)

if [ "$(jq length <<<"$outputs")" -lt 2 ]; then
    notify-send "Move workspace" "Only one screen is connected"
    exit 0
fi

# One line per possible move: label <TAB> workspace <TAB> output
moves=$(jq -rn --argjson outputs "$outputs" --argjson workspaces "$workspaces" '
    def screen: (if .name | startswith("eDP") then "Laptop" else .model end
                 | gsub("[&<>]"; "")) + " (\(.name))";
    $workspaces | sort_by(.focused | not) | .[] as $ws
    | $outputs[] | select(.name != $ws.output)
    | ["\($ws.name)\(if $ws.focused then " (current)" else "" end)  →  \(screen)", $ws.name, .name]
    | @tsv')

choice=$(cut -f1 <<<"$moves" |
    wofi --dmenu --prompt "Move workspace to screen" --cache-file /dev/null \
        --style "$HOME/.config/wofi/menu.css" --width 500 --height 400)
[ -n "$choice" ] || exit 0

IFS=$'\t' read -r workspace output < <(
    awk -F'\t' -v choice="$choice" '$1 == choice { print $2 "\t" $3; exit }' <<<"$moves")
[ -n "$output" ] || exit 0

swaymsg "workspace --no-auto-back-and-forth \"$workspace\"; move workspace to output \"$output\"" ||
    notify-send "Move workspace" "Could not move workspace $workspace to $output"
