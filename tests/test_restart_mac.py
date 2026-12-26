"""在没有 Mac 的构建机上验证发布核对及重启顺序。"""
import hashlib
import json
from pathlib import Path
import runpy
import subprocess
import tempfile
import unittest
from unittest.mock import patch


class RestartTest(unittest.TestCase):
    source = 'a' * 40
    release = 'b' * 40

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.cache = Path(self.temp.name)
        self.app = self.cache / '体感乐园·云端试玩.app'
        path = Path(__file__).resolve().parents[1] / 'cloud/restart-mac.command'
        self.follow = runpy.run_path(str(path))['follow']
        self.env = self.follow.__globals__
        self.env['print'] = unittest.mock.Mock()
        self.env['CACHE'] = self.cache
        self.env['versions'] = lambda: (self.source, self.release)
        data = b'GDPC-test'
        self.pack = self.cache / (self.release + '.pck')
        self.pack.write_bytes(data)
        (self.cache / '体感乐园.pck').write_bytes(data)
        (self.cache / 'current.json').write_text(json.dumps({
            'version': self.source[:8], 'id': self.release,
            'sha256': hashlib.sha256(data).hexdigest()}))
        self.events = []
        self.pids = iter(['123', '123', '0', '456', '456'])
        def appkit(mode, app):
            self.events.append(mode)
            return next(self.pids)
        self.env['appkit'] = appkit
        run = patch('subprocess.run', side_effect=lambda cmd, **kw: self.events.append(cmd[-1]))
        self.command = run.start()
        self.addCleanup(run.stop)
        sleep = patch('time.sleep')
        sleep.start()
        self.addCleanup(sleep.stop)

    def test_quit_wait_open_verify(self):
        self.follow(self.app, self.source)
        self.assertEqual(self.events, ['--check', 'quit', 'status', 'status',
                                       str(self.app), 'status', 'status'])

    def test_closed_app_opens_once(self):
        self.pids = iter(['0', '456', '456'])
        self.follow(self.app, self.source)
        self.assertEqual(self.events, ['--check', 'quit', str(self.app), 'status', 'status'])

    def test_stale_or_damaged_release_never_quits(self):
        with self.assertRaises(RuntimeError):
            self.follow(self.app, 'd' * 40)
        self.assertEqual(self.events, [])
        self.pack.write_bytes(b'GDPC-damaged')
        with self.assertRaises(RuntimeError):
            self.follow(self.app, self.source)
        self.assertEqual(self.events, ['--check'])

    def test_superseded_while_downloading(self):
        versions = iter([(self.source, self.release), ('c' * 40, self.release)])
        self.env['versions'] = lambda: next(versions)
        with self.assertRaises(RuntimeError):
            self.follow(self.app, self.source)
        self.assertEqual(self.events, ['--check'])

    def test_failed_download_never_quits(self):
        self.command.side_effect = subprocess.CalledProcessError(1, 'launch')
        with self.assertRaises(subprocess.CalledProcessError):
            self.follow(self.app, self.source)
        self.assertEqual(self.events, [])

    def test_old_pid_blocks_launch(self):
        with patch('time.monotonic', side_effect=[0, 16]):
            with self.assertRaises(RuntimeError):
                self.follow(self.app, self.source)
        self.assertEqual(self.events, ['--check', 'quit', 'status'])

    def test_unlinked_or_stale_running_pack_is_not_success(self):
        active = self.cache / '体感乐园.pck'
        active.unlink()
        self.assertFalse(self.env['verified'](self.source, self.release, running=True))
        active.write_bytes(b'GDPC-old')
        self.pids = iter(['0', '456'])
        with patch('time.monotonic', side_effect=[0, 0, 1, 121]):
            with self.assertRaisesRegex(RuntimeError, '未核实'):
                self.follow(self.app, self.source)

    def test_watch_skips_unchanged_release_and_restarts_new_one(self):
        newer = 'e' * 40
        versions = iter([(self.source, self.release)] * 3 + [(self.source, newer)] * 2)
        self.env['versions'] = lambda: next(versions)
        self.env['verified'] = lambda *args: True
        with patch.dict(self.env, restart=unittest.mock.Mock()) as env:
            with self.assertRaises(StopIteration):
                self.follow(self.app)
            self.assertEqual(env['restart'].call_args_list, [
                unittest.mock.call(self.app, self.source, self.release),
                unittest.mock.call(self.app, self.source, newer)])

    def test_same_release_does_not_trigger_twice(self):
        self.assertIsNone(self.env['prepare'](self.app, self.release, None))
        self.assertEqual(self.events, [])


if __name__ == '__main__':
    unittest.main()
