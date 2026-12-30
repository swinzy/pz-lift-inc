"""Make icon.png from the dial's own textures: python3 icon.py (needs Pillow)."""
import os
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MOD = os.path.join(ROOT, "Contents/mods/LiftInc/42")
UI = os.path.join(MOD, "media/ui/LiftInc")
load = lambda name: Image.open(os.path.join(UI, name)).convert("RGBA")

icon = Image.new("RGBA", (64, 64))
digit = load("wood_1.png")
digit = digit.resize((digit.width * 62 // digit.height, 62), Image.LANCZOS)
icon.alpha_composite(digit, ((64 - digit.width) // 2, 1))
icon.save(os.path.join(MOD, "icon.png"))
