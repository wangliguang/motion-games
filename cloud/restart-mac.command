#!/usr/bin/python3
"""双击跟随云端试玩更新。Codex 可用 --once 完整源码 SHA 单次重启。"""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys
import time

APP_ID = 'cn.wangliguang.motiongames.preview'
CACHE = Path.home() / 'Library/Caches' / APP_ID
REPO = 'https://github.com/wangliguang/motion-games.git'

# 入口通过 exec 启动缓存中的运行程序。按完整路径或应用标识与包路径识别实例。
APPKIT = r"""
ObjC.import('AppKit')
function run(args) {
    const [mode, id, bundle, player] = args
    const workspace = $.NSWorkspace.sharedWorkspace
    if (mode === 'locate') {
        return ObjC.unwrap(workspace.URLForApplicationWithBundleIdentifier(id).path)
    }
    const apps = workspace.runningApplications
    const targets = []
    for (let i = 0; i < apps.count; ++i) {
        const app = apps.objectAtIndex(i)
        const executable = app.executableURL
        if ((executable && ObjC.unwrap(executable.path) === player) ||
            (ObjC.unwrap(app.bundleIdentifier) === id && ObjC.unwrap(app.bundleURL.path) === bundle)) {
            targets.push(app)
        }
    }
    if (targets.length > 1) throw Error('多个试玩实例，请先保留一个')
    if (!targets.length) return '0'
    const target = targets[0]
    const pid = String(target.processIdentifier)
    if (mode === 'quit' && !target.terminate) throw Error('试玩未接受正常退出请求')
    return pid
}
"""


def appkit(mode, bundle=''):
    return subprocess.check_output(
        ['/usr/bin/osascript', '-l', 'JavaScript', '-e', APPKIT, mode, APP_ID,
         str(bundle), str(CACHE / '体感乐园')], text=True, timeout=10).strip()


def locate():
    app = Path(appkit('locate'))
    if not app.is_absolute() or not app.is_dir():
        raise RuntimeError('请先打开一次「体感乐园·云端试玩」，再启动本工具。')
    info = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
    if info.get('CFBundleIdentifier') != APP_ID or info.get('CFBundleExecutable') != 'launch':
        raise RuntimeError('找不到指定的云端试玩入口。')
    return app


def versions():
    lines = subprocess.check_output(
        ['/usr/bin/git', 'ls-remote', REPO, 'refs/heads/main', 'refs/heads/playtest'],
        env=dict(os.environ, GIT_TERMINAL_PROMPT='0'), text=True, timeout=35)
    refs = {ref: sha for sha, ref in (line.split() for line in lines.splitlines())
            if re.fullmatch('[0-9a-f]{40}', sha)}
    return refs['refs/heads/main'], refs['refs/heads/playtest']


def verified(source, release, running=False):
    state = json.loads((CACHE / 'current.json').read_text())
    if state['version'] != source[:8] or state['id'] != release:
        return False
    pack = CACHE / ('体感乐园.pck' if running else release + '.pck')
    try:
        data = pack.read_bytes()
    except FileNotFoundError:
        # 首次打开时启动器可能已经注册，但尚未链接运行包。
        return False
    return data.startswith(b'GDPC') and hashlib.sha256(data).hexdigest() == state['sha256']


def restart(app, source, release):
    old = int(appkit('quit', app))
    deadline = time.monotonic() + 15
    while old and int(appkit('status', app)):
        if time.monotonic() >= deadline:
            raise RuntimeError('旧实例仍在运行，已停止重启。')
        time.sleep(0.5)
    subprocess.run(['/usr/bin/open', str(app)], check=True, timeout=15)
    deadline = time.monotonic() + 120
    while time.monotonic() < deadline:
        time.sleep(1)
        pid = int(appkit('status', app))
        if pid and pid != old and verified(source, release, running=True):
            time.sleep(2)
            if int(appkit('status', app)) == pid and verified(source, release, running=True):
                print('已启动「体感乐园·云端试玩」', source[:8], 'PID', pid, flush=True)
                return
    raise RuntimeError('未核实新进程及运行包版本，请检查试玩窗口。')


def prepare(app, last, expected):
    source, release = versions()
    if expected and source != expected:
        raise RuntimeError('远端 main 与指定提交不一致，保留现有试玩。')
    if release == last:
        return None
    # 用现有启动器下载并校验，成功之前不关闭旧窗口。
    subprocess.run([str(app / 'Contents/MacOS/launch'), '--check'],
                   check=True, timeout=180)
    if verified(source, release) and versions() == (source, release):
        return source, release
    if expected:
        raise RuntimeError('发布版本尚未对齐，保留现有试玩。')
    return None


def follow(app, expected=None):
    last = None
    while True:
        try:
            update = prepare(app, last, expected)
        except (OSError, subprocess.SubprocessError, ValueError, KeyError) as error:
            if expected:
                raise
            print('暂时无法核对更新，将重试。', type(error).__name__, flush=True)
        else:
            # 仅在检查阶段自动重试。退出或启动结果不确定时，避免反复打断试玩。
            if update:
                restart(app, *update)
                if expected:
                    return
                last = update[1]
        time.sleep(60)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--once', metavar='SHA')
    args = parser.parse_args()
    if sys.platform != 'darwin':
        parser.error('请在安装了「体感乐园·云端试玩」的 Mac 上运行。')
    if args.once is not None and not re.fullmatch('[0-9a-f]{40}', args.once):
        parser.error('请传入完整的源码提交 SHA。')
    app = locate()
    CACHE.mkdir(parents=True, exist_ok=True)
    with (CACHE / 'restart.lock').open('a') as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise RuntimeError('已有工具在检查更新，请查看其窗口。')
        if not args.once:
            print('立即重启云端试玩，此后每分钟检查一次新版。按 Control + C 停止检查。', flush=True)
        follow(app, args.once)


if __name__ == '__main__':
    try:
        main()
    except KeyboardInterrupt:
        print('已停止检查。')
    except (OSError, subprocess.SubprocessError, ValueError, KeyError, RuntimeError) as error:
        sys.exit(str(error))
