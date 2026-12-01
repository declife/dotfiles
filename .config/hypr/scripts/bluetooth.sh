#!/bin/sh

export LC_ALL=C

if [ -z "${ROFI_RETV+x}" ]; then
    theme_file="$(dirname "$(realpath "$0")")/themes/bluetooth.rasi"

    if [ ! -r "$theme_file" ]; then
        printf 'Cannot read Rofi theme: %s\n' "$theme_file" >&2
        exit 1
    fi

    exec rofi -show bluetooth \
        -show-icons \
        -modes "bluetooth:sh \"$(realpath "$0")\"" \
        -theme-str "$(cat "$theme_file")"
fi

is_powered() {
    bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'
}

notify() {
    if command -v notify-send >/dev/null 2>&1; then
        notify-send Bluetooth "$1" >/dev/null 2>&1
    fi
}

run_bt() {
    if ! timeout 20s bluetoothctl "$@" >/dev/null 2>&1; then
        notify "Operation failed: $*"
        return 1
    fi
}

option() { printf '\000%s\037%s\n' "$1" "$2"; }
row() {
    printf '%s\000info\037%s\037icon\037%s\n' \
        "$1" "$2" "${3:-bluetooth}"
}
disabled_row() { printf '%s\000nonselectable\037true\n' "$1"; }

status_header() {
    if is_powered; then
        option message '<span foreground="#98c379">ON</span>'
    else
        option message '<span foreground="#e06c75">OFF</span>'
    fi
}

device_icon() (
    kind=$(printf '%s\n' "$1" | sed -n 's/^[[:space:]]*Icon: //p')
    name=$(printf '%s\n' "$1" | sed -n 's/^[[:space:]]*Name: //p' | tr '[:upper:]' '[:lower:]')
    case "$name" in
        *wh-1000*|*headphone*|*headset*|*airpods*) printf 'audio-headphones'; return ;;
        *jbl*|*speaker*) printf 'audio-speakers'; return ;;
        *xbox*|*controller*|*gamepad*) printf 'input-gaming'; return ;;
    esac
    case "$kind" in
        audio-headphones|audio-headset) printf 'audio-headphones' ;;
        audio-card|audio-speakers) printf 'audio-speakers' ;;
        input-gaming) printf 'input-gaming' ;;
        input-keyboard) printf 'input-keyboard' ;;
        input-mouse) printf 'input-mouse' ;;
        phone) printf 'phone' ;;
        computer) printf 'computer' ;;
        *) printf 'bluetooth' ;;
    esac
)

show_devices() (
    status_header
    if ! is_powered; then
        disabled_row 'Bluetooth is disabled'
        return
    fi
    devices=$(bluetoothctl devices Paired 2>/dev/null)
    count=0
    while IFS=' ' read -r type mac name; do
        [ "$type" = Device ] || continue
        info=$(bluetoothctl info "$mac" 2>/dev/null)
        icon=$(device_icon "$info")
        if printf '%s\n' "$info" | grep -q 'Connected: yes'; then
            state=Connected
        else
            state=Disconnected
        fi
        row "$name  [$state]" "device:$mac" "$icon"
        count=$((count + 1))
    done <<DEVICES
$devices
DEVICES
    if [ "$count" -eq 0 ]; then
        disabled_row 'No paired devices'
    fi
)

show_device_menu() (
    status_header
    if bluetoothctl info "$1" 2>/dev/null | grep -q 'Connected: yes'; then
        row 'Disconnect' "disconnect:$1" network-offline
    else
        row 'Connect' "connect:$1" network-transmit-receive
    fi
    row 'Remove' "confirm:$1" edit-delete
    row 'Back' back go-previous
)

show_remove_menu() {
    status_header
    disabled_row 'Remove this device?'
    row 'No' "device:$1" dialog-cancel
    row 'Yes' "remove:$1" dialog-ok
}

scan_devices() (
    if ! is_powered; then
        show_devices
        return
    fi

    bluetoothctl --timeout 5 scan on >/dev/null 2>&1
    # bluetoothctl scan off >/dev/null 2>&1
    status_header
    devices=$(bluetoothctl devices 2>/dev/null)
    count=0
    while IFS=' ' read -r type mac name; do
        [ "$type" = Device ] || continue
        info=$(bluetoothctl info "$mac" 2>/dev/null)
        if printf '%s\n' "$info" | grep -q 'Paired: yes'; then
            continue
        fi
        row "$name" "pair:$mac" "$(device_icon "$info")"
        count=$((count + 1))
    done <<DEVICES
$devices
DEVICES
    if [ "$count" -eq 0 ]; then
        disabled_row 'No new devices found'
    fi
    row 'Back' back go-previous
)

option no-custom true
option use-hot-keys true
option keep-selection true
option new-selection 0

case "$ROFI_RETV" in
    10) scan_devices ;;
    11)
        if is_powered; then run_bt power off; else run_bt power on; fi
        show_devices
        ;;
    1)
        action=${ROFI_INFO%%:*}
        mac=${ROFI_INFO#*:}
        case "$action" in
            device) show_device_menu "$mac" ;;
            confirm) show_remove_menu "$mac" ;;
            connect|disconnect|remove)
                run_bt "$action" "$mac"
                show_devices
                ;;
            pair)
                run_bt --agent NoInputNoOutput pair "$mac"
                show_devices
                ;;
            *) show_devices ;;
        esac
        ;;
    *) show_devices ;;
esac
