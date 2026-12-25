"""Install Zanken's qutebrowser config, start page and userscripts for one user.

Copies, never links, so the files stay editable and no release update replaces them.
Only the files listed by the bundle are written; anything they replace is backed up.
"""
import os
import re
import shutil
import socket
import sys
import time
from pathlib import Path

TEMPLATE = 'startPage/start.html'

def plain(value, fallback):
  # These land in HTML and a JavaScript string, so allow only harmless characters.
  return value if re.fullmatch(r'[A-Za-z0-9._-]{1,64}', value or '') else fallback

def bundle(source, home, user, host):
  """Yield (destination, content, mode) for every shipped file."""
  root = source / 'default/qutebrowser'
  for part, target in (('config', home / '.config/qutebrowser'),
                       ('userscripts', home / '.local/share/qutebrowser/userscripts')):
    files = sorted(p for p in (root / part).rglob('*') if p.is_file() and '__pycache__' not in p.parts)
    if not files:
      raise ValueError(f'Missing qutebrowser files: {root / part}')
    for path in files:
      relative = path.relative_to(root / part)
      content = path.read_bytes()
      if str(relative) == TEMPLATE:
        content = (content.replace(b'@USER@', plain(user, 'user').encode())
                          .replace(b'@HOST@', plain(host, 'linux').encode()))
      yield target / relative, content, 0o755 if part == 'userscripts' else 0o644

def install(source, home, user, host):
  files = list(bundle(source, home, user, host))
  for destination, _, _ in files:
    for parent in destination.parents:
      if parent == home:
        break
      # Writing through a linked directory would edit someone's dotfiles repository.
      if parent.is_symlink():
        raise ValueError(f'{parent} is a symlink; replace it with a real directory first.')
    if destination.is_dir():
      raise ValueError(f'{destination} is a directory; move it aside first.')
  changed = [(path, content, mode) for path, content, mode in files
             if path.is_symlink() or not path.exists() or path.read_bytes() != content]
  replaced = [path for path, _, _ in changed if path.exists() or path.is_symlink()]
  backup = None
  if replaced:
    base = home / '.local/state/zanken/qutebrowser-backup'
    base.mkdir(parents=True, exist_ok=True)
    stamp, number = time.strftime('%Y%m%d-%H%M%S'), 0
    while backup is None:
      candidate = base / (f'{stamp}-{number}' if number else stamp)
      try:
        candidate.mkdir()
        backup = candidate
      except FileExistsError:
        number += 1
    for path in replaced:
      saved = backup / path.relative_to(home)
      saved.parent.mkdir(parents=True, exist_ok=True)
      shutil.copy2(path, saved, follow_symlinks=False)
  for path, content, mode in changed:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(f'.{path.name}.zanken-new')
    temporary.write_bytes(content)
    temporary.chmod(mode)
    os.replace(temporary, path)
  return len(changed), backup

if __name__ == '__main__':
  try:
    count, saved = install(Path(sys.argv[1]).resolve(), Path.home(), os.environ.get('USER'), socket.gethostname())
  except (ValueError, OSError) as error:
    sys.exit(str(error))
  print(f'qutebrowser theme and start page installed ({count} files changed).')
  if saved:
    print(f'Your previous files are saved in {saved}')
