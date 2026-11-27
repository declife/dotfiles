#!/bin/sh

choice=$(printf '%s\n' 取消 锁屏 注销 重启 关机 |
             rofi -dmenu -no-custom -selected-row 0 \
                  -theme-str 'mainbox { children: [ listview ]; } listview { lines: 5; }'
      ) || exit 0

case "$choice" in
    锁屏) exec hyprlock ;;
    注销) exec hyprctl dispatch 'hl.dsp.exit()' ;;
    重启) exec systemctl reboot ;;
    关机) exec systemctl poweroff ;;
esac
