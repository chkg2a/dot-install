"""Validate the install plan, then replace only managed paths with rollback."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile

HOME = Path.home().resolve()
APPS = "picom rofi sxhkd btop cava gtk-3.0 fontconfig kitty mpd neofetch nvim rmpc sxiv wezterm zathura zsh-configs".split()
FIXED = ('.zshrc', '.zprofile', '.xinitrc', '.local/share/wallpaper.jpg',
         '.local/share/dwm/autostart.sh', '.local/share/clone/dwm-small',
         '.local/share/clone/dwm-bar')


def plan(root):
    links = {Path(path): Path(path) for path in FIXED}
    for app in APPS:
        folder = root / '.config' / app
        files = [p for p in sorted(folder.rglob('*'))
                 if p.is_file() and not p.is_symlink() and p.suffix != '.log']
        if not files:
            raise ValueError(f'Missing configuration: {app}')
        for src in files:
            rel = src.relative_to(root)
            links[rel] = rel
    for name in ('aliases.zsh', 'exports.zsh'):
        links[Path('.oh-my-zsh/custom') / name] = Path('.config/zsh-configs') / name
    for name in (root / 'bin.list').read_text().splitlines():
        if not name or Path(name).name != name or name.startswith('.'):
            raise ValueError(name)
        rel = Path('.local/bin') / name
        if not (root / rel).is_file() or not os.access(root / rel, os.X_OK):
            raise ValueError(f'Missing executable: {name}')
        subprocess.run(['bash', '-n', root / rel], check=True)
        links[rel] = rel
    if Path('.local/bin/startdwm') not in links:
        raise ValueError('Missing startdwm')
    for rel in links.values():
        src = root / rel
        if not src.exists() or not src.resolve().is_relative_to(root):
            raise ValueError(f'Invalid source: {src}')
    return links


def present(path):
    return path.is_symlink() or path.exists()


class Changes:
    def __init__(self):
        self.saved = None
        self.undo = []

    def replace(self, dest, action):
        old = None
        if present(dest):
            if not self.saved:
                self.saved = Path(tempfile.mkdtemp(prefix='dotfiles-backup-', dir=HOME))
                print('Previous files saved in', self.saved, flush=True)
            # Separate entries prevent a saved symlink from redirecting later backups.
            old = self.saved / str(len(self.undo)) / dest.relative_to(HOME)
            old.parent.mkdir(parents=True)
            dest.rename(old)
        self.undo.append((dest, old))
        action()

    def parents(self, dest):
        current = HOME
        for part in dest.parent.relative_to(HOME).parts:
            current /= part
            if current.is_symlink():
                try:
                    if current.is_dir() and current.resolve().is_relative_to(HOME):
                        continue
                except (OSError, RuntimeError):
                    pass
                # Never redirect writes into an unrelated tree.
                if current.exists() and current.is_dir():
                    raise ValueError(f'External directory link: {current}')
            elif current.is_dir():
                continue
            self.replace(current, current.mkdir)

    def rollback(self):
        for dest, old in reversed(self.undo):
            if dest.is_symlink():
                dest.unlink()
            elif dest.is_dir():
                # Newly installed repositories may contain files. Keep them intact.
                if any(dest.iterdir()):
                    spare = Path(tempfile.mkdtemp(prefix='.dot-recovery-', dir=HOME))
                    dest.rename(spare / dest.name)
                else:
                    dest.rmdir()
            if old:
                old.rename(dest)


def same_checkout(current, fresh):
    if current.is_symlink() or not (current / '.git').is_dir():
        return False

    def git(path, *args):
        return subprocess.check_output(['git', '-C', path, *args], stderr=subprocess.DEVNULL)
    try:
        if git(current, 'rev-parse', 'HEAD') != git(fresh, 'rev-parse', 'HEAD'):
            return False
        git(current, 'fsck', '--full')
        return not git(current, 'status', '--porcelain', '--untracked-files=no')
    except (OSError, subprocess.CalledProcessError):
        return False


def install(root, stage=None):
    source = stage / 'dotfiles' if stage else root
    links = plan(source)
    changes = Changes()
    try:
        if stage:
            # Only the dedicated home checkout may be swapped, never a caller's arbitrary path.
            if root != HOME / 'dotfiles':
                raise ValueError('Automatic refresh requires ~/dotfiles')
            for name in ['dotfiles', '.oh-my-zsh']:
                fresh, dest = stage / name, HOME / name
                if not same_checkout(dest, fresh):
                    changes.replace(dest, lambda: fresh.rename(dest))
            for plugin in sorted((stage / 'plugins').iterdir()):
                dest = HOME / '.oh-my-zsh/custom/plugins' / plugin.name
                changes.parents(dest)
                if not same_checkout(dest, plugin):
                    changes.replace(dest, lambda: plugin.rename(dest))
        for rel, target in links.items():
            src, dest = root / target, HOME / rel
            changes.parents(dest)
            try:
                if dest.resolve() == src.resolve():
                    continue
            except (OSError, RuntimeError):
                pass
            changes.replace(dest, lambda: dest.symlink_to(src))
        for path in ('Music', 'Documents/Notes/journaling/todos', '.config/mpd/playlists'):
            (HOME / path).mkdir(parents=True, exist_ok=True)
    except BaseException:
        changes.rollback()
        raise


if __name__ == '__main__':
    if sys.argv[1] == '--validate':
        plan(Path(sys.argv[2]).resolve())
    elif sys.argv[1] == '--refresh':
        install(HOME / 'dotfiles', Path(sys.argv[2]).resolve())
    else:
        install(Path(sys.argv[1]).resolve())
