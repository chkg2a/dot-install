# Restore the Arch laptop

Start with a bootable Arch Linux installation, working networking and graphics drivers, and a regular user with sudo. Enable multilib in /etc/pacman.conf for Steam, Wine and 32-bit packages. Keep both folders side by side in a permanent location because the configuration links point there.

Install Git first with `sudo pacman -S --needed git`. The installer downloads dotfiles from GitHub over HTTPS. Existing checkouts are reused so local changes are preserved.

```sh
git clone --depth 1 https://github.com/chkg2a/dot-install.git ~/dot-install
bash ~/dot-install/installer.sh
```

The default runs a full system upgrade and installs desktop.txt plus the laptop's explicit repository and foreign package snapshots in packages.txt and aur.txt. Foreign packages are attempted through yay. Review package prompts and AUR build scripts. Unavailable packages are reported at the end. Rerun after resolving failures. Use --desktop to skip the wider app lists. Use --check on a machine with build dependencies, Python and Zsh to test links, backups and compilation without installing anything.

The installer builds dwm-small into /usr/local/bin/dwm, uses Arch dmenu, enables NetworkManager and user MPD for the next boot, installs Oh My Zsh plugins, restores Lazy plugins and sets Zsh as the login shell. Reboot and sign in on tty1. Existing conflicting home files move to a private ~/dotfiles-backup-* directory. Inspect backups for private settings before discarding them.

The kernel, firmware, EFI, bootloader, disk layout, GPU packages, application accounts, device-specific services, SDK downloads and personal data remain machine-specific. Package versions follow Arch and AUR availability. Configure private exports in ~/.config/zsh-private.zsh with mode 600.
