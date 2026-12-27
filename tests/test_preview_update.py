"""用隔离的 Git 仓库和 Mac 启动器实测 Godot 后台更新，无需网络或真实试玩缓存。"""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def exercise(folder):
    cache = folder / 'cache'
    cache.mkdir()
    app = folder / '体感乐园·云端试玩.app'
    launch = app / 'Contents/MacOS/launch'
    launch.parent.mkdir(parents=True)
    remote = folder / 'repo'

    def git(*args):
        return subprocess.check_output(['git', *args], cwd=remote, text=True).strip()

    remote.mkdir()
    git('init', '-q', '-b', 'motion-games-updates')
    data = b'GDPC-new'
    (remote / 'motion.pck').write_bytes(data)
    (remote / 'version.json').write_text(json.dumps(
        dict(commit='c' * 40, sha256=hashlib.sha256(data).hexdigest())))
    git('add', 'motion.pck', 'version.json')
    git('-c', 'user.name=test', '-c', 'user.email=test@example.invalid',
        'commit', '-qm', 'test')
    release = git('rev-parse', 'HEAD')
    old = b'GDPC-old'
    (cache / '体感乐园.pck').write_bytes(old)
    (cache / ('a' * 40 + '.pck')).write_bytes(old)
    (cache / 'current.json').write_text(json.dumps(
        dict(id='a' * 40, version='b' * 8, sha256=hashlib.sha256(old).hexdigest())))
    # 仅将现有启动器指向临时仓库和缓存。禁止无 --check 参数的真实启动。
    launch.write_text(f"""#!/usr/bin/python3
import runpy, sys
from pathlib import Path
assert sys.argv[1:] == ['--check']
main = runpy.run_path({str(ROOT / 'cloud/play.py')!r})['main']
main.__globals__.update(CACHE=Path({str(cache)!r}), REPO={str(remote)!r})
sys.exit(main())
""")
    launch.chmod(0o700)
    result = subprocess.run([os.environ['GODOT'], '--headless', '--script',
                             'tests/preview_update_test.gd', '--', str(folder), release],
                            cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            timeout=45, text=True)
    print(result.stdout, end='')
    if (result.returncode or 'FAILED 0' not in result.stdout
            or 'ERROR:' in result.stdout or 'WARNING:' in result.stdout):
        raise SystemExit(1)
    assert (cache / '体感乐园.pck').read_bytes() == data


if __name__ == '__main__':
    with tempfile.TemporaryDirectory(prefix='preview test ') as name:
        exercise(Path(name))
