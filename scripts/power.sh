#!/usr/bin/env bash

set -euo pipefail

if (( EUID == 0 )); then
    printf '%s\n' 'Run this script as a normal user, not as root.' >&2
    exit 1
fi

if (( $# != 1 )); then
    printf '%s\n' 'Repository root argument is required.' >&2
    exit 1
fi

root_dir="$1"
# shellcheck source=scripts/lib.sh
source "$root_dir/scripts/lib.sh"

sysfs="${SYSFS_ROOT:-/sys}"
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"

find_gpu() {
    local vendor="$1" device
    for device in "$sysfs"/bus/pci/devices/*; do
        [[ -r "$device/vendor" && -r "$device/class" ]] || continue
        if [[ "$(<"$device/vendor")" == "$vendor" && "$(<"$device/class")" == 0x03* ]]; then
            printf '%s\n' "${device##*/}"
            return 0
        fi
    done
    return 1
}

# True when any connector of a card with this vendor has a display attached.
drives_display() {
    local vendor="$1" card connector
    for card in "$sysfs"/class/drm/card*; do
        [[ -r "$card/device/vendor" && "$(<"$card/device/vendor")" == "$vendor" ]] || continue
        for connector in "$card"-*; do
            [[ -r "$connector/status" && "$(<"$connector/status")" == connected ]] && return 0
        done
    done
    return 1
}

# Keep Hyprland on the Intel GPU so that an idle NVIDIA card can suspend.
pin_compositor_to_intel() {
    local target="$config_home/uwsm/env-hyprland"
    if drives_display 0x10de; then
        printf '%s\n' 'A display is connected to the NVIDIA card; Hyprland keeps using both GPUs.'
        return 0
    fi
    if [[ -f "$target" ]] && grep -q 'AQ_DRM_DEVICES' "$target"; then
        return 0
    fi
    mkdir -p -- "$config_home/uwsm"
    printf '%s\n' '[ -e /dev/dri/intel-igpu ] && export AQ_DRM_DEVICES=/dev/dri/intel-igpu' >> "$target"
}

configure_power_saver() {
    local nvidia="$1" target="$config_home/atomsk/user.json" path='' merged

    if [[ ! -f "$target" ]]; then
        printf '%s\n' 'Atomsk Shell is not configured yet; run this script again after installing it to add the power saver commands.'
        return 0
    fi

    [[ -n "$nvidia" ]] && path="/sys/bus/pci/devices/$nvidia"
    merged="$(jq --indent 2 --arg nvidia "$path" -f "$root_dir/system/power-saver.jq" "$target")"

    if [[ "$merged" == "$(jq --indent 2 . "$target")" ]]; then
        return 0
    fi
    [[ -e "$target.atomsk-backup" ]] || cp -L -- "$target" "$target.atomsk-backup"
    # Written in place because user.json is usually a symlink into the Atomsk installation.
    printf '%s\n' "$merged" > "$target"
}

require_command jq 'jq is required.'
require_command powerprofilesctl 'power-profiles-daemon is required.'

sudo install -d -m 0755 /etc/udev/rules.d /etc/modprobe.d /etc/sysctl.d

if find_gpu 0x8086 >/dev/null; then
    install_root_file "$root_dir/system/99-powercap.rules" /etc/udev/rules.d/99-powercap.rules 0644
    install_root_file "$root_dir/system/99-splitlock.conf" /etc/sysctl.d/99-splitlock.conf 0644
    sudo sysctl --quiet --load /etc/sysctl.d/99-splitlock.conf || true
fi

nvidia="$(find_gpu 0x10de || true)"
if [[ -n "$nvidia" ]]; then
    install_root_file "$root_dir/system/80-nvidia-pm.rules" /etc/udev/rules.d/80-nvidia-pm.rules 0644
    install_root_file "$root_dir/system/nvidia-pm.conf" /etc/modprobe.d/nvidia-pm.conf 0644
    if [[ " $(id -nG) " != *' wheel '* ]]; then
        printf '%s\n' "$(id -un) is not in the wheel group; the power saver will not be able to suspend the NVIDIA card." >&2
    fi
    if find_gpu 0x8086 >/dev/null; then
        pin_compositor_to_intel
    fi
fi

sudo udevadm control --reload
enable_unit power-profiles-daemon.service
configure_power_saver "$nvidia"

printf '%s\n' 'Power saving configured. GPU changes apply after a reboot.'
