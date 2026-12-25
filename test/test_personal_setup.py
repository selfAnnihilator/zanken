import importlib.util
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).parents[1]
spec = importlib.util.spec_from_file_location('browser_setup', ROOT / 'lib/zanken/browser_setup.py')
browser_setup = importlib.util.module_from_spec(spec)
spec.loader.exec_module(browser_setup)

class QutebrowserSetupTests(unittest.TestCase):
  def setUp(self):
    temporary = tempfile.TemporaryDirectory()
    self.addCleanup(temporary.cleanup)
    self.home = Path(temporary.name) / 'home'
    self.config = self.home / '.config/qutebrowser'
    self.config.mkdir(parents=True)

  def install(self, user='sam', host='box'):
    return browser_setup.install(ROOT, self.home, user, host)

  def test_fresh_install_uses_this_machines_names_and_is_repeatable(self):
    count, backup = self.install()
    self.assertGreater(count, 5)
    self.assertIsNone(backup)
    page = (self.config / 'startPage/start.html').read_text()
    self.assertIn('good morning, sam', page)
    self.assertIn('>box<', page)
    self.assertNotIn('@USER@', page)
    self.assertTrue(os.access(self.home / '.local/share/qutebrowser/userscripts/qb-tabs', os.X_OK))
    self.assertEqual(self.install(), (0, None))

  def test_existing_config_is_backed_up_and_personal_files_are_kept(self):
    (self.config / 'config.py').write_text('mine')
    (self.config / 'quickmarks').write_text('marks')
    _, backup = self.install()
    self.assertEqual((backup / '.config/qutebrowser/config.py').read_text(), 'mine')
    self.assertEqual((self.config / 'quickmarks').read_text(), 'marks')

  def test_links_are_never_written_through(self):
    outside = self.home / 'dotfiles.py'
    outside.write_text('mine')
    (self.config / 'config.py').symlink_to(outside)
    self.install()
    self.assertEqual(outside.read_text(), 'mine')
    self.assertFalse((self.config / 'config.py').is_symlink())
    shutil.rmtree(self.config)
    (self.home / 'dots').mkdir()
    self.config.symlink_to(self.home / 'dots')
    with self.assertRaisesRegex(ValueError, 'symlink'):
      self.install()
    self.assertEqual(list((self.home / 'dots').iterdir()), [])

  def test_unusual_names_cannot_inject_into_the_page(self):
    self.install(user='"</script>', host=None)
    page = (self.config / 'startPage/start.html').read_text()
    self.assertIn('good morning, user', page)
    self.assertEqual(page.count('</script>'), 1)

  def test_bundle_has_no_personal_details(self):
    for path in (ROOT / 'default/qutebrowser').rglob('*'):
      if path.is_file() and path.suffix != '.png':
        self.assertNotRegex(path.read_text(), r'(?i)/home/|abhi|selfannihilator|bitwarden|qute-pass')

class LockThemeSetupTests(unittest.TestCase):
  def setUp(self):
    temporary = tempfile.TemporaryDirectory()
    self.addCleanup(temporary.cleanup)
    self.root = Path(temporary.name)
    self.home = self.root / 'home'
    self.stubs = self.root / 'stubs'
    self.upstream = self.root / 'upstream'
    for path in (self.home, self.stubs, self.upstream):
      path.mkdir()
    stub = self.stubs / 'zanken-pkg-add'
    stub.write_text('#!/bin/bash\n')
    stub.chmod(0o755)
    for name in ('quickshell-lockscreen/lock.sh', 'quickshell-lockscreen/lock_shell.qml',
                 'themes/pixel-sakura/Main.qml', 'Assets/preview.png', 'LICENSE'):
      path = self.upstream / name
      path.parent.mkdir(parents=True, exist_ok=True)
      path.write_text(name)
    self.git('init', '-q')
    self.git('config', 'uploadpack.allowAnySHA1InWant', 'true')
    self.git('config', 'uploadpack.allowFilter', 'true')
    self.git('add', '.')
    self.git('-c', 'user.name=t', '-c', 'user.email=t@example.invalid', '-c', 'commit.gpgsign=false', 'commit', '-qm', 'one')
    self.commit = self.git('rev-parse', 'HEAD').strip()
    self.target = self.home / '.local/share/qylock'

  def git(self, *args):
    return subprocess.run(['git', '-C', str(self.upstream), *args], check=True, capture_output=True, text=True).stdout

  def run_setup(self, command='zanken-setup-lock-themes', commit=None):
    env = {**os.environ, 'HOME': str(self.home), 'PATH': f'{self.stubs}:{os.environ["PATH"]}',
           'QYLOCK_REPOSITORY': f'file://{self.upstream}', 'QYLOCK_COMMIT': commit or self.commit}
    env.pop('QYLOCK_DIR', None)
    return subprocess.run(['bash', str(ROOT / 'bin' / command)], env=env, capture_output=True, text=True,
                          stdin=subprocess.DEVNULL)

  def test_downloads_pinned_themes_and_keeps_a_later_choice(self):
    result = self.run_setup()
    self.assertEqual(result.returncode, 0, result.stderr)
    self.assertTrue((self.target / 'quickshell-lockscreen/themes_link/pixel-sakura/Main.qml').is_file())
    self.assertFalse((self.target / 'Assets').exists())
    theme = self.home / '.config/qylock/theme'
    self.assertEqual(theme.read_text(), 'pixel-sakura\n')
    theme.write_text('other\n')
    self.assertEqual(self.run_setup().returncode, 0)
    self.assertEqual(theme.read_text(), 'other\n')
    update = self.run_setup('zanken-update-qylock')
    self.assertEqual(update.returncode, 0, update.stderr)
    self.assertIn('pinned', update.stdout)

  def test_failed_download_leaves_nothing_behind(self):
    self.assertNotEqual(self.run_setup(commit='0' * 40).returncode, 0)
    self.assertEqual(list((self.home / '.local/share').iterdir()), [])
    self.assertFalse((self.home / '.config/qylock').exists())

  def test_unrelated_directory_is_not_touched(self):
    self.target.mkdir(parents=True)
    (self.target / 'notes').write_text('mine')
    self.assertNotEqual(self.run_setup().returncode, 0)
    self.assertEqual((self.target / 'notes').read_text(), 'mine')

if __name__ == '__main__':
  unittest.main()
