# Restore the Arch laptop

Start with a bootable Arch Linux installation, working networking and graphics drivers, and a regular user with sudo.

Install Git and curl first with `sudo pacman -S --needed git curl`. Run this from a regular user's shell for a fresh install or repair. The bootstrap downloads the current installer into a temporary directory, so an incomplete or outdated ~/dot-install cannot block installation.

```bash
script=$(curl -fsSL --retry 3 https://raw.githubusercontent.com/chkg2a/dot-install/master/bootstrap.sh) && bash -c "$script"
```

For a persistent installer checkout, use these commands on the first install.

```sh
git clone --depth 1 https://github.com/chkg2a/dot-install.git ~/dot-install
bash ~/dot-install/installer.sh --list
bash ~/dot-install/installer.sh
```

## Unattended installation

With Git, curl and sudo installed, run this from a regular user terminal.

```bash
script=$(curl -fsSL --retry 3 https://raw.githubusercontent.com/chkg2a/dot-install/master/bootstrap.sh) && bash -c "$script" bootstrap --yes
```

From a checkout, use `bash ~/dot-install/installer.sh --yes`. Combine with `--desktop` for the smaller selection. The default without `--yes` keeps interactive package prompts. Use `--list` first to check package selection without authenticating.

This mode validates sudo once and refreshes its normal cached timestamp during installation. It does not store the password or change sudo policy. If credential caching is disabled or expires, privileged commands can fail. The installer uses a temporary makepkg configuration to reuse authentication, accepts package-manager defaults and skips yay's clean, diff and edit menus. This includes a system upgrade and runs third-party AUR build scripts without interactive review. Use only with sources you trust. Package conflicts, missing signing keys or individual build failures may still require attention.

## Touchpad

Both profiles install xf86-input-libinput and [the Xorg touchpad rule](xorg/90-dot-install-touchpad.conf). Tap-to-click, natural scrolling and disable-while-typing apply to compatible touchpads for all Xorg users after restarting X. Mouse settings are unchanged. The installer keeps other Xorg files in place and makes a numbered backup if its own rule differs.

## Repair behavior

- Run the same command again to repair an existing installation. Each run fetches fresh copies of dotfiles, Oh My Zsh and the five managed plugins. Failed clones get up to three attempts. The installer checks Git integrity, validates the scripts and builds dwm before switching home files.
- The managed checkout locations are ~/dotfiles, ~/.oh-my-zsh and the five plugin directories. Matching clean checkouts stay in place. A stale, modified or damaged checkout is replaced as a whole. Any custom content inside the replaced checkout moves with it into a private ~/dotfiles-backup-* folder. Keep private settings outside these trees.
- Conflicting files, directories and broken links at managed destinations move to that backup under numbered entries with their original relative paths. Unrelated application files stay in place. Review backups before deleting them, especially if you keep unpublished Git work or custom shell scripts.
- Download failures leave the desktop files in place. The linker rolls back its changes on ordinary errors. Interrupted processes, package transactions, system changes and service changes are outside that rollback. Rerun after resolving the reported issue. The installer never forces pacman to overwrite files owned by other packages.
- Run `bash test-repair.sh` from a checkout beside dotfiles for isolated offline tests with mocked system commands.

## Package selection

Run `bash ~/dot-install/installer.sh --list` to preview the default requests without changing anything. Add `--desktop` to preview or install only the smaller desktop selection.

- Both modes install [desktop packages](desktop.txt), including Syncthing, plus yay and [four AUR packages](aur.txt). If no i3lock executable is available, the installer requests i3lock.
- The default adds [18 everyday utilities](packages.txt). Use `--desktop` to skip them.
- Syncthing is installed without enabling its service or copying device identities. Pair devices and select shared folders yourself.
- Android Studio, Docker, QEMU, databases, Steam, Wine, TeX Live, Spotify, Discord and office suites are omitted. The Spotify shortcut requires a separate Spotify installation.

Pacman performs a full upgrade and resolves dependencies. Review its transaction and AUR prompts. Neovim can download [plugins](https://github.com/chkg2a/nvim-scratch/blob/main/lazy-lock.json), [language servers](https://github.com/chkg2a/nvim-scratch/blob/main/lua/options/lspconfig.lua) and [parsers](https://github.com/chkg2a/nvim-scratch/blob/main/lua/options/nvim-treesitter.lua). Use `--check` with both repositories and build tools present to test configuration and compilation.

The installer builds dwm-small into /usr/local/bin/dwm, uses Arch dmenu, enables NetworkManager and user MPD for the next boot, installs Oh My Zsh plugins, restores Lazy plugins and sets Zsh as the login shell. Reboot and sign in on tty1. Existing conflicting home files move to a private ~/dotfiles-backup-* directory. Inspect backups for private settings before discarding them.

The kernel, firmware, EFI, bootloader, disk layout, GPU packages, application accounts, device-specific services, SDK downloads and personal data remain machine-specific. Package versions follow Arch and AUR availability. Configure private exports in ~/.config/zsh-private.zsh with mode 600.
