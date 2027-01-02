#!/usr/bin/python3
"""双击 Mac 试玩应用时，更新已通过验证的游戏包并交出进程。"""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import re

REPO = 'https://github.com/wangliguang/motion-games.git'
CACHE = Path.home() / 'Library/Caches/cn.wangliguang.motiongames.preview'
RUNTIME = Path(__file__).resolve().parents[1] / 'Resources' / 'runtime'
# 缓存名与旧版启动器、游戏内更新和重启工具保持一致。
PLAYER = CACHE / '体感乐园'


def git(folder, *args):
    return subprocess.check_output(
        ['/usr/bin/git', '-c', 'credential.helper=', *args], cwd=folder,
        env=dict(os.environ, GIT_TERMINAL_PROMPT='0', GIT_ASKPASS='/usr/bin/false',
                 GIT_CONFIG_NOSYSTEM='1', GIT_CONFIG_GLOBAL='/dev/null'), timeout=90)


def cached():
    try:
        state = json.loads((CACHE / 'current.json').read_text())
        if not re.fullmatch('[a-f0-9]{40}|[0-9]+', str(state['id'])):
            return None, None
        pack = CACHE / (str(state['id']) + '.pck')
        if hashlib.sha256(pack.read_bytes()).hexdigest() == state['sha256']:
            return pack, state['version']
    except (OSError, ValueError, KeyError, TypeError):
        pass
    return None, None


def update(old):
    ref = 'refs/heads/playtest'
    rev = git(CACHE, 'ls-remote', '--exit-code', REPO, ref).split()[0].decode()
    if not re.fullmatch('[a-f0-9]{40}', rev):
        raise ValueError('无效版本')
    dest = CACHE / (rev + '.pck')
    if dest == old:
        print('已是最新版本', rev[:8], flush=True)
        return dest
    with tempfile.TemporaryDirectory(dir=CACHE) as tmp:
        git(tmp, 'init', '--bare', '-q')
        git(tmp, 'fetch', '--no-tags', '--depth=1', '-q', REPO, ref)
        info = json.loads(git(tmp, 'show', rev + ':version.json'))
        version = info['commit'][:8]
        if not re.fullmatch('[a-f0-9]{8}', version):
            raise ValueError('无效的源码版本')
        content = git(tmp, 'show', rev + ':motion.pck')
        if hashlib.sha256(content).hexdigest() != info['sha256']:
            raise ValueError('校验失败')
        if content[:4] != b'GDPC':
            raise ValueError('资源包格式异常')
        pack = Path(tmp) / 'motion.pck'
        pack.write_bytes(content)
        state = Path(tmp) / 'current.json'
        state.write_text(json.dumps(dict(id=rev, version=version,
                                         sha256=hashlib.sha256(content).hexdigest())))
        pack.replace(dest)
        state.replace(CACHE / 'current.json')
    if old and old != dest:
        old.unlink(missing_ok=True)
    print('已验证并更新至', version, len(content), flush=True)
    return dest


def main():
    os.umask(0o077)
    CACHE.mkdir(parents=True, exist_ok=True)
    old, version = cached()
    try:
        pack = update(old)
    except Exception as error:
        print('更新失败', type(error).__name__, file=sys.stderr, flush=True)
        if '--check' in sys.argv or '--smoke' in sys.argv:
            return 1
        message = '无法更新，请检查网络连接。'
        message += ('本次使用已验证的缓存版本 ' + version) if old else '本机暂无已验证的版本。'
        subprocess.run(['/usr/bin/osascript', '-e', 'display alert "广仔游戏屋" message "' + message + '"'])
        if not old:
            return 1
        pack = old
    if '--check' in sys.argv:
        return 0
    os.environ.update(SDL_JOYSTICK_HIDAPI_COMBINE_JOY_CONS='0',
                      SDL_JOYSTICK_HIDAPI_VERTICAL_JOY_CONS='1')
    # 正式版按可执行文件名查找同目录下的 PCK，不修改已签名的应用包。
    with tempfile.TemporaryDirectory(dir=CACHE) as tmp:
        stage = Path(tmp) / 'runtime'
        if not PLAYER.exists() or not os.path.samestat(RUNTIME.stat(), PLAYER.stat()):
            try:
                os.link(RUNTIME, stage)
            except OSError:
                shutil.copy2(RUNTIME, stage)
            stage.replace(PLAYER)
        os.link(pack, stage)
        stage.replace(PLAYER.with_suffix('.pck'))
    args = [str(PLAYER)]
    if '--smoke' in sys.argv:
        args += ['--quit-after', '120']
    # 默认保留手柄模式，未连接时可按 Command + Shift + K 再回车。
    if '--playtest' in sys.argv:
        args += ['--', '--playtest']
    os.execv(PLAYER, args)


if __name__ == '__main__':
    sys.exit(main())
