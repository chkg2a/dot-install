#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
dots=${DOTFILES_DIR:-"$here/../dotfiles"}
full=true
preview=false
for arg in "$@"; do
case "$arg" in
    --list) preview=true ;;
    --desktop) full=false ;;
    --check)
        bash -n "$here/installer.sh"
        for file in "$dots"/{.zshrc,.zprofile,.config/zsh-configs/*.zsh}; do zsh -n "$file"; done
        sh -n "$dots/.xinitrc"
        testhome=$(mktemp -d)
        trap 'rm -rf -- "$testhome"' EXIT
        export HOME=$testhome
        echo original > "$HOME/.zshrc"
        for pass in 1 2; do python "$here/link.py" "$dots"; done
        grep -qx original "$HOME"/dotfiles-backup-*/.zshrc
        test -x "$HOME/.local/share/dwm/autostart.sh"
        while read -r name; do
            test -x "$HOME/.local/bin/$name"
            bash -n "$HOME/.local/bin/$name"
        done < "$dots/bin.list"
        test -x "$HOME/.local/bin/startdwm"
        test -f "$HOME/.config/kitty/current-theme.conf"
        cp -r "$dots/.local/share/clone/dwm-small" "$HOME/build"
        make -C "$HOME/build" clean all
        echo 'Desktop checks passed.'
        exit ;;
    *) echo 'Usage: installer.sh [--desktop] [--list] | --check' >&2; exit 2 ;;
esac
done
mapfile -t core < <(tr ' ' '\n' < "$here/desktop.txt")
mapfile -t aur < "$here/aur.txt"
extras=()
if $full; then mapfile -t extras < "$here/packages.txt"; fi
plugins=(zsh-users/zsh-autosuggestions zsh-users/zsh-syntax-highlighting
         zsh-users/zsh-history-substring-search MichaelAquilina/zsh-you-should-use fdellwing/zsh-bat)
if $preview; then
    printf 'Arch packages (%d)\n' "$((${#core[@]} + ${#extras[@]}))"
    printf '%s\n' "${core[@]}" "${extras[@]}"
    printf '\nAUR helper and packages\n%s\n' yay
    printf '%s\n' "${aur[@]}"
    printf '\nFallback if no locker is installed\ni3lock\n'
    printf '\nGit downloads and desktop components\ndotfiles (dwm-small, dwm-bar, scripts and configs)\nOh My Zsh\n'
    printf '%s\n' "${plugins[@]}"
    echo 'Neovim Lazy plugins, Mason language servers and Tree-sitter parsers'
    echo 'Pacman also upgrades the system. Dependencies and upgrades depend on the machine.'
    exit 0
fi
[[ $EUID != 0 && -f /etc/arch-release ]] || { echo 'Run as a regular Arch Linux user with sudo.' >&2; exit 1; }
trap 'echo "Stopped at line $LINENO. Correct the error and rerun." >&2' ERR
clone() {
    if [[ ! -e $2 ]]; then
        git clone --depth 1 "$1" "$2"
    fi
}
sudo pacman -Syu --needed "${core[@]}"
clone https://github.com/chkg2a/dotfiles.git "$dots"
src="$dots/.local/share/clone/dwm-small"
[[ -f $src/config.h ]] || { echo "Missing current dotfiles in $dots" >&2; exit 1; }
clone https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
for plugin in "${plugins[@]}"; do
    name=${plugin##*/}
    if [[ $name == zsh-you-should-use ]]; then name=you-should-use; fi
    clone "https://github.com/$plugin.git" "$HOME/.oh-my-zsh/custom/plugins/$name"
done
failed=()
if ! command -v yay >/dev/null; then
    build=$(mktemp -d)
    if ! (git clone https://aur.archlinux.org/yay.git "$build/yay" && cd "$build/yay" && makepkg -si); then
        failed+=(yay)
    fi
fi
install_extra() {
    local manager=$1 pkg
    if ! command -v "$manager" >/dev/null; then failed+=("${@:2}"); return; fi
    shift
    if (($#)) && ! "$manager" -S --needed "$@"; then
        for pkg in "$@"; do
            pacman -Q "$pkg" &>/dev/null || "$manager" -S --needed "$pkg" || failed+=("$pkg")
        done
    fi
}
repo_install() { sudo pacman "$@"; }
install_extra yay "${aur[@]}"
if ! command -v i3lock >/dev/null; then sudo pacman -S --needed i3lock; fi
if $full; then install_extra repo_install "${extras[@]}"; fi
make -C "$src" clean all
sudo install -Dm755 "$src/dwm" /usr/local/bin/dwm
python "$here/link.py" "$dots"
sudo systemctl enable NetworkManager.service
systemctl --user enable mpd.service || failed+=(mpd.service)
if [[ $(getent passwd "$(id -un)" | cut -d: -f7) != /usr/bin/zsh ]]; then
    sudo chsh -s /usr/bin/zsh "$(id -un)"
fi
nvim --headless '+Lazy! restore' +qa || failed+=(neovim-plugins)
echo 'Log in on tty1 after reboot to start dwm.'
if ((${#failed[@]})); then
    printf 'Check unavailable or failed items: %s\n' "${failed[*]}" >&2
    exit 1
fi
