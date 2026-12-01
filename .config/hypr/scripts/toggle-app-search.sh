#!/bin/sh
pidfile="${XDG_RUNTIME_DIR:?}/hypr-rofi-app-search.pid"
if [ -s "$pidfile" ] && pkill -TERM -u "$(id -u)" -F "$pidfile" -x rofi; then
    exit 0
fi

exec rofi -pid "$pidfile" -show drun -show-icons
