"""Reads a 16-bit PNG as written by Blender (Pillow would cut it to 8 bits)."""
import bpy
import numpy as np
def read16(p):
    i = bpy.data.images.load(p); i.colorspace_settings.name = "Non-Color"; w, h = i.size; a = np.empty(w * h * 4, np.float32); i.pixels.foreach_get(a); bpy.data.images.remove(i); return a.reshape(h, w, 4)[::-1, :, :3]
