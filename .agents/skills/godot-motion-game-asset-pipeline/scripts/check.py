"""检查本 Skill 的文件和样本，并在临时工程中回放 motion-game-core。"""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
NAME = "godot-motion-game-asset-pipeline"
CASES = "templates/rope-cases.json"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def check_files():
    files = {}
    for path in ROOT.rglob("*"):
        require(not path.is_symlink(), f"目录内含符号链接 {path}")
        if path.is_file():
            files[path.relative_to(ROOT).as_posix()] = path
            if path.suffix == ".json":
                read_json(path)
    entry = files["SKILL.md"].read_text(encoding="utf-8")
    require(re.match(rf"---\nname: {NAME}\ndescription: [^\n]+\n---\n", entry),
            "检查入口名称和说明")
    ui = files["agents/openai.yaml"].read_text(encoding="utf-8")
    require("$" + NAME in ui, "界面调用名不匹配")
    ElementTree.parse(files["assets/icon.svg"])
    links = 0
    for source in files.values():
        if source.suffix != ".md":
            continue
        text = source.read_text(encoding="utf-8")
        for link in re.findall(r"\]\(([^)\n]+)\)", text):
            if link.startswith(("https://", "http://")):
                continue
            name, _, anchor = link.partition("#")
            target = (source.parent / name).resolve() if name else source
            require(target in files.values(), f"{source.name} 链接无效 {link}")
            if anchor:
                headings = re.findall(r"^#+ (.+)$", target.read_text(encoding="utf-8"), re.M)
                require(anchor in headings, f"{source.name} 锚点无效 {link}")
            links += 1
    cases = read_json(files["evals/cases.json"])
    require(cases and len({r["id"] for r in cases}) == len(cases), "行为用例为空或编号重复")
    for row in cases:
        require(row["reference"] in files and all(isinstance(row[k], str) and row[k].strip()
                for k in ("id", "prompt", "route")), f"用例引用或提示无效 {row['id']}")
        for field in ("must", "avoid"):
            items = row[field]
            require(isinstance(items, list) and items and all(isinstance(v, str) and v.strip()
                    for v in items), f"{row['id']} 缺少有效的 {field}")
    return links, len(cases)


def check_samples(cfg):
    require(cfg["schema_version"] == 1 and cfg["sample_ms"] == 20
            and cfg["period_samples"] == 24 and cfg["pair_window_ms"] == 200
            and cfg["rest_after_ms"] >= 1200 and cfg["amplitude_rad_s"] > 0,
            "固定样本配置与回放约定不符")
    rows = cfg["cases"]
    required = {"rest", "pulse", "constant", "quarter", "half", "return",
                "left", "right", "full", "ten", "hundred"}
    require({r["id"] for r in rows} == required and len(rows) == len(required),
            "动作样例不完整或重复")
    for row in rows:
        require(row["signal"] in {"rest", "circle", "left", "right", "constant", "reverse"}
                and type(row["samples"]) is int and 0 < row["samples"] <= 3000
                and type(row["expected"]) is int and row["expected"] >= 0,
                f"样本格式错误 {row['id']}")
    gaps = set()
    pairs = cfg["pair_cases"]
    require(len({row["id"] for row in pairs}) == len(pairs), "配对编号重复")
    for row in pairs:
        gap = row["right_ms"] - row["left_ms"]
        require(type(gap) is int and min(row["left_ms"], row["right_ms"]) >= 0 and gap not in gaps
                and row["expected"] == int(abs(gap) <= cfg["pair_window_ms"]),
                f"配对样例无效 {row['id']}")
        gaps.add(gap)
    require({0, 199, -199, 200, -200, 201, -201} <= gaps, "缺少同刻或双向配对边界")


def replay(core, godot, cfg):
    engine = shutil.which(godot)
    require(engine, "找不到 Godot，请设置 GODOT 或传入 --godot")
    print(f"测试框架 {core.resolve()}")
    runtime = core.resolve() / "runtime"
    require((runtime / "controller_hub.gd").is_file(), "请用 --core 指定已核验的框架根目录")
    with tempfile.TemporaryDirectory(prefix="motion-replay-") as temp:
        project = Path(temp)
        (project / "project.godot").write_text('config_version=5\n', encoding="utf-8")
        (project / "runtime").mkdir()
        for name in ("controller_hub", "controller_settings", "motion_input", "gestures", "swing"):
            shutil.copyfile(runtime / f"{name}.gd", project / "runtime" / f"{name}.gd")
        shutil.copyfile(ROOT / "scripts/rope_replay.gd", project / "rope_replay.gd")
        shutil.copyfile(ROOT / CASES, project / "rope-cases.json")
        env = dict(os.environ, HOME=temp, XDG_DATA_HOME=temp, XDG_CONFIG_HOME=temp, XDG_CACHE_HOME=temp)
        result = subprocess.run([str(Path(engine).absolute()), "--headless", "--path", temp,
                                 "--script", "res://rope_replay.gd", "--quit-after", "300"],
                                cwd=temp, env=env, timeout=60, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, encoding="utf-8")
        print(result.stdout, end="")
        summary = f"动作 {len(cfg['cases'])} 组，配对 {len(cfg['pair_cases'])} 组，失败 0"
        require(result.returncode == 0 and summary in result.stdout.splitlines()
                and "ERROR:" not in result.stdout, "回放失败或没有完整结果")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--core", type=Path, default=ROOT.parents[2] / "addons" / "motion_game_core", help="motion-game-core 根目录")
    parser.add_argument("--godot", default=os.getenv("GODOT") or "godot", help="引擎路径")
    parser.add_argument("--static-only", action="store_true", help="只检查文件和样本")
    args = parser.parse_args()
    links, count = check_files()
    cfg = read_json(ROOT / CASES)
    check_samples(cfg)
    print(f"静态检查通过，{links} 处相对链接，{count} 条行为用例。未运行独立模型。")
    if args.static_only:
        print("已跳过 Godot 回放。")
    else:
        replay(args.core, args.godot, cfg)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, TypeError, ElementTree.ParseError,
            subprocess.TimeoutExpired) as exc:
        sys.exit(f"检查失败，{exc}")
