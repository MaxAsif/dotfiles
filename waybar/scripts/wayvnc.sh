#!/usr/bin/env bash
# Show and control wayvnc from waybar.
#   wayvnc.sh          print the status as JSON, again on every wayvnc event
#   wayvnc.sh switch   stream the next screen
#   wayvnc.sh toggle   start or stop wayvnc, asking first if someone is connected
# Set WAYVNCCTL_SOCKET to control an instance on a non-default socket.

ctl() {
    wayvncctl ${WAYVNCCTL_SOCKET:+--socket="$WAYVNCCTL_SOCKET"} "$@" 2>/dev/null
}

is_running() {
    ctl version >/dev/null
}

status() {
    local clients outputs
    if ! clients=$(ctl --json client-list) || ! outputs=$(ctl --json output-list); then
        echo '{"text":"","alt":"stopped","class":"stopped","tooltip":"VNC: stopped\nRight click to start"}'
        return
    fi
    # Tooltips are Pango markup, so names are escaped with @html
    jq -cn --argjson clients "$clients" --argjson outputs "$outputs" '
        ($clients | length) as $count
        | (if $count > 0 then "connected" else "running" end) as $state
        | ([$outputs[] | select(.captured) | .name] | first // "no screen") as $screen
        | {
            text: (if $count > 0 then " \($count)" else "" end),
            alt: $state,
            class: $state,
            tooltip: ([
                "VNC: streaming \($screen | @html)",
                (if $count == 0 then "Nobody connected" else "Connected:" end),
                ($clients[] | "  \(.username // "unknown" | @html) from \(.address // "unknown" | @html)"),
                "Left click to switch screen, right click to stop"
            ] | join("\n"))
        }'
}

listen() {
    # Waits for wayvnc and reconnects by itself when it restarts
    exec {events}< <(exec wayvncctl ${WAYVNCCTL_SOCKET:+--socket="$WAYVNCCTL_SOCKET"} \
        --json --wait --reconnect event-receive 2>/dev/null)
    listener=$!
}

watch() {
    local events listener rc
    trap 'kill "$listener" 2>/dev/null' EXIT
    trap 'exit 0' TERM INT HUP
    trap '' PIPE
    listen

    # Events only trigger a refresh. Printing fails once waybar is gone, which
    # ends the watcher. The timeout makes that happen even without events.
    while status 2>/dev/null; do
        read -r -t 30 -u "$events" _
        rc=$?
        if [ "$rc" -eq 0 ]; then
            # Let wayvnc finish updating its lists, and skip the rest of a burst
            sleep 0.2
            while read -r -t 0.01 -u "$events" _; do :; done
        elif [ "$rc" -le 128 ]; then
            # The listener quits if a killed wayvnc left its socket behind
            exec {events}<&-
            sleep 5
            listen
        fi
    done
}

switch() {
    if ! is_running; then
        notify-send "VNC" "wayvnc is not running"
    elif [ "$(ctl --json output-list | jq length)" -lt 2 ]; then
        notify-send "VNC" "Only one screen is connected"
    else
        ctl output-cycle >/dev/null || notify-send "VNC" "Could not switch screen"
    fi
}

toggle() {
    # Right-clicking again closes the confirmation
    pkill -x wofi && exit 0

    if ! is_running; then
        # Started by sway so that it doesn't depend on waybar
        swaymsg exec wayvnc >/dev/null
        for _ in {1..10}; do
            sleep 0.3
            is_running && return
        done
        notify-send "VNC" "Could not start wayvnc"
        return
    fi

    local count choice
    count=$(ctl --json client-list | jq length)
    if [ "${count:-0}" -gt 0 ]; then
        choice=$(printf '%s\n' "Cancel" "Stop VNC" |
            wofi --dmenu --prompt "Stop VNC? Connected clients: $count" --cache-file /dev/null \
                --style "$HOME/.config/wofi/menu.css" --width 500 --height 200)
        [ "$choice" = "Stop VNC" ] || return
    fi
    ctl wayvnc-exit >/dev/null || notify-send "VNC" "Could not stop wayvnc"
}

case "$1" in
    switch) switch ;;
    toggle) toggle ;;
    *) watch ;;
esac
