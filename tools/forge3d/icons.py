"""Renders the objects of objects.py to godot/assets/objects/<emblem id>.png (256 px, a soft shade baked under them).
  <python with bpy> tools/forge3d/icons.py [id ...]          e.g.  uv venv -p 3.13 v && uv pip install -p v bpy pillow numpy"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageFilter
import kit3d as K, objects as O
OUT = os.environ.get("OUT", os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "godot", "assets", "objects"))); SS = 480; PX = 256
os.makedirs(OUT, exist_ok=True); tmp = os.path.join(os.environ.get("TMPDIR", "/tmp"), "forge3d_%d.png" % os.getpid())
want = sys.argv[1:] or sorted(O.OBJ)
for name in want:
    try:
        K.reset(SS); K.studio(); v = O.OBJ[name](); K.shoot(tmp, v, 1.03)
    except Exception as e: print("FAIL", name, repr(e)); continue
    im = Image.open(tmp).convert("RGBA"); inner = round(PX * .90); im = im.resize((inner, inner), Image.LANCZOS)
    full = Image.new("RGBA", (PX, PX)); o = (PX - inner) // 2; full.paste(im, (o, o - 2))
    # a hair of dark round the silhouette: the thing stands off any ground
    rim = full.getchannel("A").filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.1)); edge = Image.new("RGBA", (PX, PX), (16, 11, 8, 0)); edge.putalpha(rim.point(lambda v: int(v * .72))); edge.alpha_composite(full); full = edge
    a = full.getchannel("A"); sh = Image.new("RGBA", (PX, PX)); m = Image.fromarray((np.clip(np.asarray(a.filter(ImageFilter.GaussianBlur(5)), float) * .75 + 0, 0, 255)).astype("uint8")); sh.putalpha(m); base = Image.new("RGBA", (PX, PX)); base.paste(sh, (0, 6)); base.alpha_composite(full)
    base.save(os.path.join(OUT, name + ".png"), optimize=True); print("ok", name)
if os.path.exists(tmp): os.remove(tmp)
