"""Contact sheet of screenshots: python tools/sheet.py out.jpg cols width file..."""
import sys
from PIL import Image
out, cols, w = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
ims = [Image.open(f).convert("RGB") for f in sys.argv[4:]]
h = int(w * ims[0].height / ims[0].width)
S = Image.new("RGB", (cols * w, -(-len(ims) // cols) * h))
for i, im in enumerate(ims):
    S.paste(im.resize((w, h)), (i % cols * w, i // cols * h))
S.save(out, quality=88)
