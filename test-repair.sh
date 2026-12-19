#!/usr/bin/env bash
# Exercise the real installer offline, replacing only external tools and downloads.
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export HOME="$work/home" PATH="$work/bin:/usr/bin" FIXTURES="$work/fixtures"
mkdir -p "$HOME"/{dotfiles,.config/kitty,.local/bin} "$work/bin" "$FIXTURES"
git clone -q --no-local --depth 1 "${DOTFILES_DIR:-../dotfiles}" "$FIXTURES/dotfiles"
for cmd in sudo yay systemctl nvim i3lock sleep; do ln -s /usr/bin/true "$work/bin/$cmd"; done
cat > "$work/bin/git" <<'MOCK'
#!/bin/bash
set -eu
if [[ $1 != -c ]]; then exec /usr/bin/git "$@"; fi
url=${@: -2:1}
dest=${@: -1}
name=${url##*/}
name=${name%.git}
if [[ $name == dotfiles ]]; then
    if [[ -e $FIXTURES/offline || ! -e $FIXTURES/tried ]]; then
        mkdir "$dest"
        touch "$FIXTURES/tried"
        exit 1
    fi
    cp -a "$FIXTURES/dotfiles" "$dest"
    exit
fi
[[ $name != zsh-you-should-use ]] || name=you-should-use
if [[ ! -d $FIXTURES/$name ]]; then
    /usr/bin/git init -q "$FIXTURES/$name"
    cd "$FIXTURES/$name"
    echo 'true' > "$name.plugin.zsh"
    echo 'true' > oh-my-zsh.sh
    /usr/bin/git add .
    /usr/bin/git -c user.name=test -c user.email=test@example.invalid commit -qm fixture
fi
cp -a "$FIXTURES/$name" "$dest"
MOCK
chmod +x "$work/bin/git"
echo keep > "$HOME/dotfiles/note"
ln -s missing "$HOME/.oh-my-zsh"
ln -s missing "$HOME/.local/bin/startdwm"
echo previous > "$HOME/.config/kitty/kitty.conf"
echo untouched > "$HOME/.config/kitty/unrelated"
run() { bash installer.sh --desktop > "$work/log"; }
run
test -x "$HOME/.local/bin/startdwm"
grep -qx keep "$HOME"/dotfiles-backup-*/*/dotfiles/note
grep -qx previous "$HOME"/dotfiles-backup-*/*/.config/kitty/kitty.conf
run
test "$(find "$HOME" -maxdepth 1 -name 'dotfiles-backup-*' | wc -l)" -eq 1
echo modified > "$HOME/.zshrc"
echo broken > "$HOME/.oh-my-zsh/custom/plugins/zsh-bat/zsh-bat.plugin.zsh"
touch "$FIXTURES/offline"
if run 2>/dev/null; then exit 1; fi
grep -qx modified "$HOME/.zshrc"
unlink "$FIXTURES/offline"
# Force a late failure after checkout swaps, then verify rollback.
rmdir "$HOME/Music"
touch "$HOME/Music"
if run 2>/dev/null; then exit 1; fi
grep -qx modified "$HOME/.zshrc"
grep -qx broken "$HOME/.oh-my-zsh/custom/plugins/zsh-bat/zsh-bat.plugin.zsh"
unlink "$HOME/Music"
run
cmp "$HOME/.zshrc" "$FIXTURES/dotfiles/.zshrc"
grep -qx true "$HOME/.oh-my-zsh/custom/plugins/zsh-bat/zsh-bat.plugin.zsh"
grep -qx untouched "$HOME/.config/kitty/unrelated"
echo 'Repair checks passed.'

# Simulate a fresh machine with no AUR helper. Expose only the tools used here.
mkdir "$work/auto"
export PATH="$work/auto"
for cmd in git sleep systemctl i3lock nvim; do
    /usr/bin/ln -s "$work/bin/$cmd" "$PATH/$cmd"
done
/usr/bin/ln -sf /usr/bin/bash "$PATH/bash"
for cmd in cmp mkdir cp touch dirname tr flock mktemp cat mv test make cc as ld zsh sh getent id cut rm grep; do
    /usr/bin/ln -s "/usr/bin/$cmd" "$PATH/$cmd"
done
cat > "$PATH/sudo" <<'MOCK'
#!/bin/bash
echo "sudo $*" >> "$FIXTURES/calls"
[[ $1 == -v || $1 == -n ]] || exit 1
MOCK
cat > "$PATH/makepkg" <<'MOCK'
#!/bin/bash
set -eu
echo "makepkg $*" >> "$FIXTURES/calls"
grep -qx 'PACMAN_AUTH=(sudo -n)' "$4"
cat > "$PATH/yay" <<'YAY'
#!/bin/bash
echo "yay $*" >> "$FIXTURES/calls"
YAY
/usr/bin/chmod +x "$PATH/yay"
MOCK
/usr/bin/chmod +x "$PATH/sudo" "$PATH/makepkg"
bash installer.sh --yes --list > "$work/list"
test ! -e "$FIXTURES/calls"
bash installer.sh --yes > "$work/auto.log"
calls="$FIXTURES/calls"
test "$(grep -cx 'sudo -v' "$calls")" = 1
grep -q '^sudo -n pacman -Syu --needed --noconfirm .*syncthing' "$calls"
grep -q '^sudo -n pacman -S --needed --noconfirm 7zip' "$calls"
grep -q '^makepkg -si --noconfirm --config ' "$calls"
grep -q '^yay -S --needed --noconfirm .*--sudoflags=-n .*brave-bin' "$calls"
grep -q '^sudo -n pacman .*xf86-input-libinput' "$calls"
target=/etc/X11/xorg.conf.d/90-dot-install-touchpad.conf
if ! cmp -s xorg/90-dot-install-touchpad.conf "$target"; then
    grep -q "^sudo -n install -DTm644 --backup=numbered .* $target$" "$calls"
fi
echo 'Unattended checks passed.'
