#!/usr/bin/env bash
# Toggle a systemd-logind inhibitor that stops the lid switch from
# suspending/locking the machine when the laptop lid is closed.

PIDFILE="${XDG_RUNTIME_DIR:-/tmp}/waybar-lid-inhibit.pid"

is_active() {
    [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE" 2>/dev/null)" 2>/dev/null
}

status() {
    if is_active; then
        echo '{"alt":"activated","class":"activated","tooltip":"Lid inhibitor: ON - closing the lid will not sleep/lock"}'
    else
        echo '{"alt":"deactivated","class":"deactivated","tooltip":"Lid inhibitor: OFF - closing the lid will sleep/lock"}'
    fi
}
# icons are set in waybar config.jsonc format-icons

toggle() {
    if is_active; then
        kill "$(cat "$PIDFILE")" 2>/dev/null
        rm -f "$PIDFILE"
    else
        systemd-inhibit --what=handle-lid-switch \
            --who="waybar" \
            --why="User enabled lid inhibitor" \
            --mode=block \
            sleep infinity &
        disown
        echo $! > "$PIDFILE"
    fi
    pkill -RTMIN+8 waybar 2>/dev/null
}

case "$1" in
    toggle) toggle ;;
    *) status ;;
esac
