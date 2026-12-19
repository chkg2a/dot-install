#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
dots=${DOTFILES_DIR:-"$here/../dotfiles"}
if [[ ! -d "$dots" && -z ${DOTFILES_DIR:-} ]]; then dots="$HOME/dotfiles"; fi
full=true
preview=false
automatic=false
for arg in "$@"; do
case "$arg" in
    --yes|-y) automatic=true ;;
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
        for pass in 1 2; do /usr/bin/python "$here/link.py" "$dots"; done
        grep -qx original "$HOME"/dotfiles-backup-*/*/.zshrc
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
    *) echo 'Usage: installer.sh [--desktop] [--yes] [--list] | --check' >&2; exit 2 ;;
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
    echo 'Xorg touchpad settings (tap-to-click, natural scrolling, disable while typing)'
    echo 'Neovim Lazy plugins, Mason language servers and Tree-sitter parsers'
    echo 'Pacman also upgrades the system. Dependencies and upgrades depend on the machine.'
    exit 0
fi
[[ $EUID != 0 && -f /etc/arch-release ]] || { echo 'Run as a regular Arch Linux user with sudo.' >&2; exit 1; }
trap 'echo "Stopped at line $LINENO. Correct the error and rerun." >&2' ERR
# Do not change live repositories until every download and the build succeed.
exec 9<"$HOME"
flock -n 9 || { echo 'Another desktop installation is running.' >&2; exit 1; }
stage=$(mktemp -d "$HOME/.dot-install-stage.XXXXXXXX")
keepalive=
stop_refresh() {
    if [[ -n $keepalive ]]; then
        kill "$keepalive" 2>/dev/null || :
        wait "$keepalive" 2>/dev/null || :
        keepalive=
    fi
}
cleanup() {
    stop_refresh
    rm -rf -- "$stage"
}
trap cleanup EXIT
priv=(sudo)
confirm=()
yay_flags=()
build_flags=()
if $automatic; then
    echo 'Unattended mode accepts package defaults and runs AUR builds without review.'
    sudo -v
    sudo -n -v || { echo 'This sudo policy does not cache authentication.' >&2; exit 1; }
    # Refresh the timestamp only while the installer needs privilege.
    (
        while /usr/bin/sleep 30 && kill -0 "$$" 2>/dev/null; do
            sudo -n -v || exit 1
        done
    ) 9<&- &
    keepalive=$!
    priv+=(-n)
    confirm=(--noconfirm)
    # makepkg otherwise uses sudo -k, forcing another password prompt.
    cat > "$stage/makepkg.conf" <<'CONF'
source /etc/makepkg.conf
for fragment in /etc/makepkg.conf.d/*.conf; do
    if [[ -f $fragment ]]; then source "$fragment"; fi
done
user_conf="${XDG_CONFIG_HOME:-$HOME/.config}/pacman/makepkg.conf"
if [[ -r $user_conf ]]; then source "$user_conf"
elif [[ -r $HOME/.makepkg.conf ]]; then source "$HOME/.makepkg.conf"
fi
PACMAN_AUTH=(sudo -n)
CONF
    build_flags=(--config "$stage/makepkg.conf")
    yay_flags=(--answerclean None --answerdiff None --answeredit None
               --noremovemake --sudoflags=-n --makepkgconf "$stage/makepkg.conf")
    export GIT_TERMINAL_PROMPT=0
    exec </dev/null
fi
clone() {
    local url=$1 dest=$2 attempt
    for attempt in 1 2 3; do
        if git -c fetch.fsckObjects=true clone --depth 1 -- "$url" "$stage/attempt-$attempt-${dest##*/}" &&
           git -C "$stage/attempt-$attempt-${dest##*/}" fsck --full; then
            mv -T "$stage/attempt-$attempt-${dest##*/}" "$dest"
            return 0
        fi
        echo "Download failed ($attempt/3): $url" >&2
        sleep "$attempt"
    done
    return 1
}

clone https://github.com/chkg2a/dotfiles.git "$stage/dotfiles"
clone https://github.com/ohmyzsh/ohmyzsh.git "$stage/.oh-my-zsh"
test -s "$stage/.oh-my-zsh/oh-my-zsh.sh"
mkdir "$stage/plugins"
for plugin in "${plugins[@]}"; do
    name=${plugin##*/}
    if [[ $name == zsh-you-should-use ]]; then name=you-should-use; fi
    clone "https://github.com/$plugin.git" "$stage/plugins/$name"
    test -s "$stage/plugins/$name/$name.plugin.zsh"
done
"${priv[@]}" pacman -Syu --needed "${confirm[@]}" "${core[@]}"
for file in "$stage"/dotfiles/{.zshrc,.zprofile,.config/zsh-configs/*.zsh}; do zsh -n "$file"; done
sh -n "$stage/dotfiles/.xinitrc"
/usr/bin/python "$here/link.py" --validate "$stage/dotfiles"
cp -r "$stage/dotfiles/.local/share/clone/dwm-small" "$stage/build"
make -C "$stage/build" clean all
failed=()
if ! command -v yay >/dev/null; then
    build="$stage"
    if ! (clone https://aur.archlinux.org/yay.git "$build/yay" && cd "$build/yay" && makepkg -si "${confirm[@]}" "${build_flags[@]}"); then
        failed+=(yay)
    fi
fi
install_extra() {
    local manager=$1 pkg
    if ! command -v "$manager" >/dev/null; then failed+=("${@:2}"); return; fi
    shift
    local -a flags=("${confirm[@]}")
    if [[ $manager == yay ]]; then flags+=("${yay_flags[@]}"); fi
    if (($#)) && ! "$manager" -S --needed "${flags[@]}" "$@"; then
        for pkg in "$@"; do
            pacman -Q "$pkg" &>/dev/null || "$manager" -S --needed "${flags[@]}" "$pkg" || failed+=("$pkg")
        done
    fi
}
repo_install() { "${priv[@]}" pacman "$@"; }
install_extra yay "${aur[@]}"
if ! command -v i3lock >/dev/null; then repo_install -S --needed "${confirm[@]}" i3lock; fi
if $full; then install_extra repo_install "${extras[@]}"; fi
/usr/bin/python "$here/link.py" --refresh "$stage"
"${priv[@]}" install -DTm755 "$stage/build/dwm" /usr/local/bin/dwm
touchpad=90-dot-install-touchpad.conf
target="/etc/X11/xorg.conf.d/$touchpad"
if ! cmp -s "$here/xorg/$touchpad" "$target"; then
    "${priv[@]}" install -DTm644 --backup=numbered "$here/xorg/$touchpad" "$target"
fi
flock -u 9
"${priv[@]}" systemctl enable NetworkManager.service
systemctl --user enable mpd.service || failed+=(mpd.service)
if [[ $(getent passwd "$(id -un)" | cut -d: -f7) != /usr/bin/zsh ]]; then
    "${priv[@]}" chsh -s /usr/bin/zsh "$(id -un)"
fi
stop_refresh
nvim --headless '+Lazy! restore' +qa || failed+=(neovim-plugins)
echo 'Log in on tty1 after reboot to start dwm.'
if ((${#failed[@]})); then
    printf 'Check unavailable or failed items: %s\n' "${failed[*]}" >&2
    exit 1
fi
