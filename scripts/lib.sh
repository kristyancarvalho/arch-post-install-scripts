#!/usr/bin/env bash

require_command() {
    local command_name="$1"
    local message="$2"
    if ! command -v "$command_name" >/dev/null 2>&1; then
        printf '%s\n' "$message" >&2
        exit 1
    fi
}

replace_root_file() {
    local target="$1" temp_file="$2" mode="$3" backup
    if sudo test -e "$target" && sudo cmp -s -- "$target" "$temp_file"; then
        sudo rm -f -- "$temp_file"
        return 0
    fi
    if sudo test -e "$target"; then
        backup="$target.atomsk-backup"
        if sudo test -e "$target.hyprism-backup"; then
            backup="$target.hyprism-backup"
        fi
        if ! sudo test -e "$backup"; then
            sudo cp -a -- "$target" "$backup"
        fi
    fi
    sudo chown root:root "$temp_file"
    sudo chmod "$mode" "$temp_file"
    sudo mv -f -- "$temp_file" "$target"
}

install_root_file() {
    local source="$1" target="$2" mode="$3" temp_file
    temp_file="$(sudo mktemp "$(dirname "$target")/.arch-post-install.XXXXXX")"
    sudo install -m "$mode" "$source" "$temp_file"
    replace_root_file "$target" "$temp_file" "$mode"
}

enable_unit() {
    local unit="$1"
    if ! systemctl cat "$unit" >/dev/null 2>&1; then
        printf '%s\n' "Required systemd unit $unit is not installed." >&2
        return 1
    fi
    sudo systemctl enable --now "$unit"
}
