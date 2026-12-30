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

fstab="${FSTAB:-/etc/fstab}"
swap_dir="${SWAP_DIR:-/swap}"
swap_file="$swap_dir/swapfile"
swap_gib=8
reserved_gib=10

has_disk_swap() {
    awk '$1 !~ /^#/ && $3 == "swap" && $1 !~ /zram/ { found = 1 } END { exit !found }' "$fstab"
}

add_swap_entry() {
    local temp_file
    temp_file="$(sudo mktemp "$(dirname -- "$fstab")/.fstab.XXXXXX")"
    { cat -- "$fstab"; printf '\n%s none swap defaults,nofail,pri=10 0 0\n' "$swap_file"; } | sudo tee "$temp_file" >/dev/null
    replace_root_file "$fstab" "$temp_file" 0644
}

configure_swapfile() {
    local available

    if has_disk_swap; then
        printf '%s\n' "$fstab already has a disk swap entry; leaving it unchanged."
        return 0
    fi

    if [[ "$(findmnt -no FSTYPE --target /)" != btrfs ]]; then
        printf '%s\n' 'The root filesystem is not Btrfs; skipping the swapfile.'
        return 0
    fi

    if ! sudo test -e "$swap_file"; then
        available="$(df --output=avail -B1 / | tail -n 1)"
        if (( available < (swap_gib + reserved_gib) * 1024 * 1024 * 1024 )); then
            printf '%s\n' "Less than $(( swap_gib + reserved_gib )) GiB free on /; skipping the swapfile."
            return 0
        fi
        # A nested subvolume stays out of the root snapshots, which cannot contain an active swapfile.
        if ! sudo test -e "$swap_dir"; then
            sudo btrfs subvolume create "$swap_dir"
        elif ! sudo btrfs subvolume show "$swap_dir" >/dev/null 2>&1; then
            printf '%s\n' "$swap_dir exists and is not a Btrfs subvolume; skipping the swapfile." >&2
            return 0
        fi
        sudo btrfs filesystem mkswapfile --size "${swap_gib}g" --uuid clear "$swap_file"
    fi

    add_swap_entry
    sudo swapon --priority 10 "$swap_file"
}

require_command findmnt 'findmnt is required.'
require_command btrfs 'btrfs-progs is required.'
require_command earlyoom 'earlyoom is required.'

sudo install -d -m 0755 /etc/systemd /etc/sysctl.d /etc/tmpfiles.d /etc/default
install_root_file "$root_dir/system/zram-generator.conf" /etc/systemd/zram-generator.conf 0644
install_root_file "$root_dir/system/99-memory.conf" /etc/sysctl.d/99-memory.conf 0644
install_root_file "$root_dir/system/memory.tmpfiles.conf" /etc/tmpfiles.d/memory.conf 0644
install_root_file "$root_dir/system/earlyoom" /etc/default/earlyoom 0644

configure_swapfile

sudo systemctl daemon-reload
sudo sysctl --quiet --load /etc/sysctl.d/99-memory.conf
sudo systemd-tmpfiles --create /etc/tmpfiles.d/memory.conf
enable_unit earlyoom.service
sudo systemctl restart earlyoom.service

printf '%s\n' 'Memory and swap configured. The new zram size applies after a reboot.'
