"""Gives every texture mipmaps and graphics-card compression. Run after the first import of a new texture, then import again."""
import re
from pathlib import Path
n = 0
for f in (Path(__file__).resolve().parents[1] / "assets").rglob("*.import"):
    s = o = f.read_text(encoding="utf-8")
    if 'importer="texture"' not in s or "/ui/" in f.as_posix() or "ending_" in f.name or "sky_zones" in f.name:
        continue
    s = re.sub(r"compress/mode=\d", "compress/mode=2", s); s = re.sub(r"mipmaps/generate=\w+", "mipmaps/generate=true", s); s = re.sub(r"detect_3d/compress_to=\d", "detect_3d/compress_to=0", s)
    if "/land/" in f.as_posix():
        s = re.sub(r"process/fix_alpha_border=\w+", "process/fix_alpha_border=false", s); s = re.sub(r"compress/high_quality=\w+", "compress/high_quality=true", s)
    if s != o:
        f.write_text(s, encoding="utf-8", newline="\n"); n += 1
print(n, "textures changed")
