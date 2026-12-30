<div align="center">
  <h1>Arch Linux Post-Install</h1>
  <p>A small, idempotent bootstrap for packages, Zsh, memory and power tuning, and automatic Btrfs snapshots.</p>

  ![Arch Linux](https://img.shields.io/badge/Arch-1793D1?logo=archlinux&logoColor=fff)
  ![Bash](https://img.shields.io/badge/Bash-4EAA25?logo=gnubash&logoColor=fff)
  ![Zsh](https://img.shields.io/badge/Zsh-F15A24)
  ![Paru](https://img.shields.io/badge/AUR-Paru-1793D1)
  ![Snapper](https://img.shields.io/badge/Snapper-Btrfs-5A67D8)
  ![Limine](https://img.shields.io/badge/Limine-7C3AED)
  ![License](https://img.shields.io/github/license/kristyancarvalho/arch-post-install-scripts)
</div>

## Requirements

- Arch Linux with a Btrfs root filesystem
- Snapper and Limine installed during the Arch installation
- A normal user with `sudo` access and an internet connection

## Installation

```bash
git clone https://github.com/kristyancarvalho/arch-post-install-scripts.git
cd arch-post-install-scripts
./install.sh
```

## Usage

Optionally edit the package lists, then run `./install.sh`. It is safe to run again.

## Package lists

- `packages/pacman.txt` contains official repository packages, one per line.
- `packages/aur.txt` contains packages installed through Paru, one per line.

## Memory and swap

- zram compressed with zstd, as large as the RAM, used first.
- An 8 GiB swapfile in a `/swap` subvolume as a fallback, unless `/etc/fstab` already has disk swap or less than 18 GiB are free. The subvolume stays out of the root snapshots, and the swapfile does not provide hibernation.
- `vm.swappiness=180`, `page-cluster=0` and watermark settings suited to zram, with zswap off.
- earlyoom, which prefers to end browser processes and leaves the compositor, shell and audio services alone.

The new zram size applies after a reboot.

## Power saving

The installer detects the hardware and applies only what it needs:

- NVIDIA runtime power management, with a udev rule that lets the `wheel` group switch it.
- On Intel and NVIDIA laptops with no display on the NVIDIA card, `~/.config/uwsm/env-hyprland` keeps Hyprland on the Intel GPU. Remove that line before plugging a monitor into an NVIDIA output.
- `power-profiles-daemon`, the Intel split lock setting, and a udev rule that makes the RAPL energy counters readable by every user. Those counters are a known side channel; delete `99-powercap.rules` if that matters to you.
- Atomsk Shell power saver commands, merged into `~/.config/atomsk/user.json` when it exists. The NVIDIA card may suspend only while power saver is on.

## Snapshots

The installer enables timeline cleanup, Pacman pre/post snapshots, and repository-owned Limine synchronization. It detects the mounted FAT boot filesystem and the active Limine 12 configuration, preserves existing entries, and manages only the `Snapshots (Atomsk generated)` menu, and replaces a menu generated under the earlier `Hyprism` name.

Run `snaplimine` to create a writable manual snapshot and synchronize the available snapshots with Limine. Run `snaplimine sync` to synchronize without creating a snapshot.

## License

[MIT](LICENSE)
