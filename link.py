"""Install only desktop files. Keep previous versions outside both repos."""
from pathlib import Path
import sys
import tempfile

home = Path.home()
root = Path(sys.argv[1]).resolve()
backup = None


def link(src, dest):
    global backup
    if not src.exists():
        raise FileNotFoundError(src)
    if dest.resolve() == src.resolve():
        return
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() or dest.is_symlink():
        if backup is None:
            backup = Path(tempfile.mkdtemp(prefix='dotfiles-backup-', dir=home))
            print('Previous files saved in', backup)
        old = backup / dest.relative_to(home)
        old.parent.mkdir(parents=True, exist_ok=True)
        dest.rename(old)
    dest.symlink_to(src)


for path in ('.zshrc', '.zprofile', '.xinitrc', '.local/share/wallpaper.jpg',
             '.local/share/dwm/autostart.sh', '.local/share/clone/dwm-small',
             '.local/share/clone/dwm-bar'):
    link(root / path, home / path)
for app in 'picom rofi sxhkd btop cava gtk-3.0 fontconfig kitty mpd neofetch nvim rmpc sxiv wezterm zathura zsh-configs'.split():
    for src in sorted((root / '.config' / app).rglob('*')):
        if src.suffix != '.log' and src.is_file() and not src.is_symlink():
            link(src, home / src.relative_to(root))
for name in ('aliases.zsh', 'exports.zsh'):
    link(root / '.config/zsh-configs' / name, home / '.oh-my-zsh/custom' / name)
for path in ('Music', 'Documents/Notes/journaling/todos', '.config/mpd/playlists'):
    (home / path).mkdir(parents=True, exist_ok=True)
for name in (root / 'bin.list').read_text().splitlines():
    if not name or Path(name).name != name or name.startswith('.'):
        raise ValueError(name)
    link(root / '.local/bin' / name, home / '.local/bin' / name)
