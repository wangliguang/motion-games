"""发布前核对 Godot 4.8 PCK 文件目录，未知类型须先审查。"""
import hashlib
import json
from pathlib import Path
import struct
import sys

folder = Path(sys.argv[1])
info = json.loads((folder / 'version.json').read_bytes())
pack = (folder / 'motion.pck').read_bytes()
if info != dict(commit=sys.argv[2], sha256=hashlib.sha256(pack).hexdigest()):
    sys.exit('版本或校验值不匹配')
if struct.unpack_from('<4sIII', pack) != (b'GDPC', 4, 4, 8):
    sys.exit('未知 PCK 格式')
offset = struct.unpack_from('<Q', pack, 32)[0]
count = struct.unpack_from('<I', pack, offset)[0]
offset += 4
allowed = {'.ctex', '.scn', '.sample', '.oggvorbisstr', '.gdc', '.import', '.remap'}
extras = {'.godot/global_script_class_cache.cfg', '.godot/uid_cache.bin',
          'project.binary', 'hub/icon.svg'}
scripts = 0
for _ in range(count):
    size = struct.unpack_from('<I', pack, offset)[0]
    offset += 4
    name = pack[offset:offset + size].rstrip(b'\0').decode()
    offset += size + 36
    if name not in extras and Path(name).suffix not in allowed:
        sys.exit('未经审查的资源：' + name)
    scripts += name.endswith('.gdc')
if not scripts or offset > len(pack):
    sys.exit('游戏包目录异常')
print(f'已核对 {count} 个资源，含 {scripts} 个编译脚本')
