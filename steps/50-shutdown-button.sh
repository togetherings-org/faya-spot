# A shutdown button (plans#22). Sourced by install.sh. Off unless the settings turn it on:
# FAYA_SHUTDOWN_BUTTON=yes, with the button's pin in FAYA_SHUTDOWN_BUTTON_PIN (17 if unset).
#
# A button between the pin and ground shuts the Pi down cleanly, so people don't have to pull
# the plug. It uses Raspberry Pi OS's own gpio-shutdown setting; no program runs. Our setting
# lives in our own file, /boot/firmware/faya-spot.txt, which one line at the end of
# /boot/firmware/config.txt includes. It takes effect after the next restart.
#
# It's off unless turned on, because it needs a button, and because a board that already uses
# the pin could shut the box down. Which pin (see README):
# - 17 (pin 11, ground on pin 9 or 14): free on most boards. Shutdown only.
# - 16 (pin 36, ground on pin 34): the safest if a small screen uses 17.
# - 3 (pin 5, ground on pin 6): the same button also starts the Pi again, but only without any
#   I2C board (clock, battery board), which shares this pin.
# shellcheck shell=bash

echo "Shutdown button:"
button_file=/boot/firmware/faya-spot.txt
boot_config="$FAYA_ROOT/boot/firmware/config.txt"
include_marker="# faya-spot: our settings (github.com/togetherings-org/faya-spot)"

# remove_include: take our two lines out of config.txt. True (0) when it changed it.
remove_include() {
    [[ -f $boot_config ]] && grep -qxF "$include_marker" "$boot_config" || return 1
    # Our block is the marker, "[all]", and the include line, written together below.
    sed -i "/^$(printf '%s' "$include_marker" | sed 's/[][\/.*^$]/\\&/g')\$/,/^include faya-spot\.txt\$/d" "$boot_config"
    echo "  removed our lines from /boot/firmware/config.txt"
    FAYA_CHANGED=$((FAYA_CHANGED + 1))
}

button_pin="${FAYA_SHUTDOWN_BUTTON_PIN:-17}"
if [[ ${FAYA_SHUTDOWN_BUTTON:-no} == yes ]]; then
    if [[ ! -f $boot_config ]]; then
        echo "  skipped: /boot/firmware/config.txt isn't here (not a Raspberry Pi?)" >&2
    elif [[ ! $button_pin =~ ^[0-9]+$ ]] || (( button_pin < 2 || button_pin > 27 )); then
        echo "FAYA_SHUTDOWN_BUTTON_PIN must be a GPIO number from 2 to 27, not '$button_pin'." >&2
        exit 1
    else
        button_changed=0
        if put_file "$button_file" 644 <<EOF
# faya-spot (github.com/togetherings-org/faya-spot): written by install.sh, don't edit.
# A button between GPIO $button_pin and ground shuts the Pi down cleanly (plans#22).
dtoverlay=gpio-shutdown,gpio_pin=$button_pin
EOF
        then
            button_changed=1
        fi
        if ! grep -qxF "include faya-spot.txt" "$boot_config"; then
            # Start on a new line if the file doesn't end with one.
            if [[ -s $boot_config && -n $(tail -c 1 "$boot_config") ]]; then echo >> "$boot_config"; fi
            printf '%s\n[all]\ninclude faya-spot.txt\n' "$include_marker" >> "$boot_config"
            echo "  added our include line to /boot/firmware/config.txt"
            FAYA_CHANGED=$((FAYA_CHANGED + 1))
            button_changed=1
        fi
        if [[ $button_changed -eq 1 ]]; then
            echo "  on GPIO $button_pin: restart the Pi for the button to work"
        else
            echo "  up to date (GPIO $button_pin)"
        fi
    fi
else
    removed=0
    remove_include && removed=1
    remove_file "$button_file" && removed=1
    if [[ $removed -eq 1 ]]; then
        echo "  restart the Pi for this to take effect"
    else
        echo "  turned off"
    fi
fi
