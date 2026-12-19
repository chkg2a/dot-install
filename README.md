# Restore the Arch laptop

Start with a bootable Arch Linux installation, working networking and graphics drivers, and a regular user with sudo. Keep both folders side by side in a permanent location because the configuration links point there.

Install Git first with `sudo pacman -S --needed git`. The installer downloads dotfiles from GitHub over HTTPS. Existing checkouts are reused so local changes are preserved.

```sh
git clone --depth 1 https://github.com/chkg2a/dot-install.git ~/dot-install
bash ~/dot-install/installer.sh --list
bash ~/dot-install/installer.sh
```

## Package selection

Run `bash ~/dot-install/installer.sh --list` to preview the default requests without changing anything. Add `--desktop` to preview or install only the smaller desktop selection.

- Both modes install [desktop packages](desktop.txt), including Syncthing, plus yay and [four AUR packages](aur.txt). If no i3lock executable is available, the installer requests i3lock.
- The default adds [18 everyday utilities](packages.txt). Use `--desktop` to skip them.
- Syncthing is installed without enabling its service or copying device identities. Pair devices and select shared folders yourself.
- Android Studio, Docker, QEMU, databases, Steam, Wine, TeX Live, Spotify, Discord and office suites are omitted. The Spotify shortcut requires a separate Spotify installation.

Pacman performs a full upgrade and resolves dependencies. Review its transaction and AUR prompts. Neovim can download [plugins](https://github.com/chkg2a/nvim-scratch/blob/main/lazy-lock.json), [language servers](https://github.com/chkg2a/nvim-scratch/blob/main/lua/options/lspconfig.lua) and [parsers](https://github.com/chkg2a/nvim-scratch/blob/main/lua/options/nvim-treesitter.lua). Use `--check` with both repositories and build tools present to test configuration and compilation.

The installer builds dwm-small into /usr/local/bin/dwm, uses Arch dmenu, enables NetworkManager and user MPD for the next boot, installs Oh My Zsh plugins, restores Lazy plugins and sets Zsh as the login shell. Reboot and sign in on tty1. Existing conflicting home files move to a private ~/dotfiles-backup-* directory. Inspect backups for private settings before discarding them.

The kernel, firmware, EFI, bootloader, disk layout, GPU packages, application accounts, device-specific services, SDK downloads and personal data remain machine-specific. Package versions follow Arch and AUR availability. Configure private exports in ~/.config/zsh-private.zsh with mode 600.
