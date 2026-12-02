#!/bin/sh

theme_file="$(dirname "$(realpath "$0")")/themes/time.rasi"
# 一次读取日期和时间，让两行使用同一个时刻。
stamp=$(date '+%m %d %u %H:%M') || exit 1
IFS=' ' read -r month day weekday clock <<EOF
$stamp
EOF

case "$weekday" in
    1) weekday=一 ;;
    2) weekday=二 ;;
    3) weekday=三 ;;
    4) weekday=四 ;;
    5) weekday=五 ;;
    6) weekday=六 ;;
    7) weekday=日 ;;
esac

lunar=$(guile calendar/lunar.scm)

export ROFICLOCKDATE="\"${month#0}月${day#0}日周${weekday}・${lunar}\""
export ROFICLOCKTIME="\"${clock}\""

# -theme-str "@import \"$theme_file\"" \

exec rofi -dmenu \
    -theme "$theme_file" \
    </dev/null
