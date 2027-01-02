"""在 Godot 首次导入前恢复稳定的 UID。自定义导入设置仍由各自的 .import 管理。"""
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
REGISTRY = ROOT / "cloud/resource_uids.txt"


def prepare():
    uids = set()
    sources = set()
    for row in REGISTRY.read_text(encoding="utf-8").splitlines():
        uid, name = row.split(maxsplit=1)
        source = ROOT / name
        if uid in uids or source in sources:
            raise SystemExit(f"{REGISTRY.name} 中的 UID 或路径重复：{row}")
        if (not source.is_file() or ROOT not in source.resolve().parents
                or source.suffix not in {".gd", ".png", ".svg", ".wav"}):
            raise SystemExit(f"请检查 {REGISTRY.name} 中的资源路径：{name}")
        uids.add(uid)
        sources.add(source)

        if source.suffix == ".gd":
            target = source.with_suffix(".gd.uid")
            content = uid + "\n"
        else:
            # 只填入导入器、UID 和必要参数。路径及默认值交给 Godot 4.8 生成。
            target = source.with_suffix(source.suffix + ".import")
            wav = source.suffix == ".wav"
            importer = "wav" if wav else "texture"
            content = f'[remap]\n\nimporter="{importer}"\nuid="{uid}"\n\n[params]\n'
            if wav:
                content += "compress/mode=2\n"

        if target.exists():
            # 即便用户先打开过编辑器，也不静默覆盖本地修改。
            expected = uid if source.suffix == ".gd" else f'uid="{uid}"'
            if expected not in target.read_text(encoding="utf-8").splitlines():
                print(f"{target} 的 UID 与 {REGISTRY.name} 不一致，保留本地文件。")
        else:
            target.write_text(content, encoding="utf-8")


if __name__ == "__main__":
    prepare()
