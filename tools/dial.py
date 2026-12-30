"""Draw the dial as pixel art: dial.py TEXTURE_DIR [PREVIEW_DIR]. One art pixel is 8x8 in the files."""
import sys, math
from PIL import Image
W, H, CX, CY = 122, 64, 61, 71.5       # art size, hub
OUT, IN, HALF, CELL = 64, 38, 51, 25.5  # face: radii, half angle, one cell (degrees)
K = (43, 26, 14, 255)
BR = [(255, 233, 150), (232, 186, 84), (190, 134, 50), (134, 86, 32)]
def polar(x, y):
    dx, dy = x + .5 - CX, CY - (y + .5); return math.hypot(dx, dy), math.degrees(math.atan2(dx, dy))
def side(x, y):  # distance in pixels past the side edge (negative: inside)
    r, a = polar(x, y); return r * math.sin(math.radians(abs(a) - HALF)) if abs(a) - HALF < 90 else 99
def grow(x, y):  # distance outside the face
    r, a = polar(x, y); return max(r - OUT, IN - r, side(x, y))
back = Image.new('RGBA', (W, H)); front = Image.new('RGBA', (W, H)); b, f = back.load(), front.load()
for y in range(H):
    for x in range(W):
        g = grow(x, y); r, a = polar(x, y)
        if g > 5: continue
        if g > 4: b[x, y] = K
        elif g > 1:
            # light from the top left
            top = r - OUT > max(IN - r, side(x, y)); low = IN - r > max(r - OUT, side(x, y))
            t = 1 if top else 2 if low else (1 if a < 0 else 2)
            if g > 3: t += -1 if (top or (not low and a < 0)) else 1
            b[x, y] = BR[t] + (255,)
        elif g > 0: b[x, y] = K
        else:
            q = abs(a) / HALF  # drum: brighter in the middle, dithered steps
            lv = q * 3 + ((x + y) % 2) * .35 - .2
            c = [(250, 236, 196), (240, 220, 172), (220, 194, 140), (188, 158, 106)][max(0, min(3, int(lv)))]
            if r > OUT - 2: c = tuple(int(v * .72) for v in c)   # shadow of the frame
            b[x, y] = c + (255,)
# rivets on the frame
for a, r in ((-HALF + 1, OUT + 2.5), (HALF - 1, OUT + 2.5), (-HALF + 2, IN - 2.5), (HALF - 2, IN - 2.5)):
    x, y = int(CX + r * math.sin(math.radians(a))), int(CY - r * math.cos(math.radians(a)))
    b[x, y] = BR[3] + (255,); b[x - 1, y - 1] = BR[0] + (255,); b[x, y - 1] = b[x - 1, y] = BR[1] + (255,)
WOOD = [(222, 166, 98), (184, 126, 68), (154, 100, 50), (112, 68, 34)]
# wooden selection frame: a rectangle, with a point on its bottom board that shows up at the number
FRAME_TOP, FRAME_LOW, FRAME_HALF = 2, 41, 14   # rows, half width; low enough to hide the brass below
OPEN_TOP, OPEN_LOW, OPEN_HALF = 9, 33, 9
TIP = 27                                       # top row of the point; the numbers end two rows above
def framed(x, y): return FRAME_TOP <= y < FRAME_LOW and abs(x + .5 - CX) < FRAME_HALF
def opened(x, y):
    dx = abs(x + .5 - CX)
    return OPEN_TOP <= y < OPEN_LOW and dx < OPEN_HALF and not (y >= TIP and dx < 1.5 * (y - TIP) + 1)
AROUND = ((1, 0), (-1, 0), (0, 1), (0, -1))
def zone(x, y):
    """0 outside, 1 outline, 2 side boards, 3 top and bottom boards, 4 opening"""
    if opened(x, y): return 4
    if not framed(x, y): return 0
    if any(not framed(x + i, y + j) or opened(x + i, y + j) for i, j in AROUND): return 1
    return 2 if OPEN_TOP <= y < OPEN_LOW and abs(x + .5 - CX) > OPEN_HALF else 3
for y in range(H):
    for x in range(W):
        z = zone(x, y)
        if z == 1: f[x, y] = K
        elif z in (2, 3):
            t = 1
            if zone(x, y - 1) == 1 or zone(x - 1, y) == 1: t = 0
            elif zone(x, y + 1) == 1 or zone(x + 1, y) == 1: t = 3
            elif z == 3 and zone(x, y + 1) == 2 or z == 2 and zone(x, y + 1) == 3: t = 3   # joints
            elif ((x // 3) * 5 + y * 7) % 11 < 3 if z == 3 else (x * 7 + (y // 3) * 5) % 11 < 4: t = 2
            f[x, y] = WOOD[t] + (255,)
def nail(p, x, y):
    for a, b_, c in ((0, 0, (236, 240, 246)), (1, 0, (164, 170, 180)), (0, 1, (164, 170, 180)), (1, 1, (84, 88, 98))): p[x + a, y + b_] = c + (255,)
for x in (CX - FRAME_HALF + 2, CX + FRAME_HALF - 4):
    nail(f, x, FRAME_TOP + 2); nail(f, x, OPEN_LOW + 3)
# bold digits, 6x9 with strokes of 2
DIG = ["011110 111111 110011 110011 110011 110011 110011 111111 011110", "001100 011100 111100 001100 001100 001100 001100 111111 111111",
       "011110 111111 110011 000011 000110 001100 011000 111111 111111", "111110 111111 000011 000011 011110 000011 000011 111111 111110",
       "000110 001110 011110 110110 110110 111111 111111 000110 000110", "111111 111111 110000 111110 111111 000011 000011 111111 111110",
       "011110 111111 110000 111110 111111 110011 110011 111111 011110", "111111 111111 000011 000110 000110 001100 001100 011000 011000",
       "011110 111111 110011 110011 011110 110011 110011 111111 011110", "011110 111111 110011 110011 111111 011111 000011 111111 011110"]
DIG = {str(n): d.split() for n, d in enumerate(DIG)}
DIG['B'] = "111110 111111 110011 110011 111110 110011 110011 111111 111110".split()  # basements
# digits cut from planks: the same shapes twice as large with an outline; nails at (column, row) of the small shape
NAILS = [[(2, 0), (2, 7)], [(2, 1), (0, 7), (4, 7)], [(0, 1), (4, 1), (0, 7), (4, 7)], [(0, 0), (3, 4), (0, 7)], [(3, 1), (0, 5), (3, 7)],
         [(0, 0), (4, 0), (4, 4), (0, 7)], [(3, 0), (0, 4), (3, 7)], [(0, 0), (4, 0), (1, 7)], [(2, 0), (2, 4), (2, 7)], [(2, 0), (4, 4), (1, 7)]]
NAILS = {str(n): places for n, places in enumerate(NAILS)}
NAILS['B'] = [(0, 0), (0, 4), (0, 7), (4, 2), (4, 6)]
def wooden(n):
    grain = int(n) if n.isdigit() else 5
    im = Image.new('RGBA', (14, 20)); p = im.load()
    on = lambda x, y: 0 <= x - 1 < 12 and 0 <= y - 1 < 18 and DIG[n][(y - 1) // 2][(x - 1) // 2] == '1'
    # round off single corner pixels
    cut = lambda x, y: on(x, y) and sum(on(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))) == 2 and not (on(x + 1, y) and on(x - 1, y)) and not (on(x, y + 1) and on(x, y - 1))
    has = lambda x, y: on(x, y) and not cut(x, y)
    for y in range(20):
        for x in range(14):
            if has(x, y):
                t = 1
                if not has(x, y - 1) or not has(x - 1, y): t = 0
                elif not has(x, y + 1) or not has(x + 1, y): t = 3
                elif (x * 5 + y * 11 + grain * 3) % 13 < 4: t = 2
                p[x, y] = WOOD[t] + (255,)
            elif any(has(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))): p[x, y] = K
    for cx, cy in NAILS[n]:
        x, y = 2 + cx * 2, 2 + cy * 2
        if cx % 2 == 0 or True:
            for a, b_, c in ((0, 0, (236, 240, 246)), (1, 0, (164, 170, 180)), (0, 1, (164, 170, 180)), (1, 1, (84, 88, 98))): p[x + a, y + b_] = c + (255,)
    return im
big = lambda im, k: im.resize((W * k, H * k), Image.NEAREST)
big(back, 8).save(sys.argv[1] + '/back.png', optimize=True); big(front, 8).save(sys.argv[1] + '/front.png', optimize=True)
for n in DIG: wooden(n).resize((112, 160), Image.NEAREST).save(sys.argv[1] + '/wood_%s.png' % n, optimize=True)
# ---- preview with the same drawing rules as the Lua code
if len(sys.argv) > 2:
    from PIL import ImageDraw
    def scene(n, pos, here, P):
        im = big(back, P); d = ImageDraw.Draw(im)
        def number(text, angle, cx, cy, radius, color):
            w = len(text) * 7 - 1; A = math.radians(angle)
            for k, ch in enumerate(text):
                for row, bits in enumerate(DIG[ch]):
                    for col, bit in enumerate(bits):
                        if bit == '0': continue
                        u, v = k * 7 + col - w / 2, radius + 4.5 - row
                        if radius and abs(angle + math.degrees(math.atan2(u + .5, v - .5))) > HALF: continue
                        pts = [((cx + p * math.cos(A) + q * math.sin(A)) * P, (cy + p * math.sin(A) - q * math.cos(A)) * P) for p, q in ((u, v), (u + 1, v), (u + 1, v - 1), (u, v - 1))]
                        if angle == 0: d.rectangle([round(pts[0][0]), round(pts[0][1]), round(pts[2][0]) - 1, round(pts[2][1]) - 1], fill=color)
                        else: d.polygon(pts, fill=color)
        for s in range(math.floor(pos) - 2, math.floor(pos) + 4):
            a = (s - pos) * CELL
            if abs(a) < HALF + 9: number(str((s - 1) % n + 1), a, CX, CY, 51, (150, 28, 20) if abs(a) < CELL / 2 else (64, 40, 20))
        t = str(here); x = CX - (len(t) * 14 - (len(t) - 1)) // 2
        for k, ch in enumerate(t): im.alpha_composite(wooden(ch).resize((14 * P, 20 * P), Image.NEAREST), ((x + k * 13) * P, 44 * P))
        im.alpha_composite(big(front, P))
        bg = Image.new('RGBA', (W * P + 40, H * P + 40), (58, 60, 58, 255)); bg.alpha_composite(im, (20, 20)); return bg
    a = [scene(24, 24, 13, 6), scene(7, 3, 2, 6)]
    sheet = Image.new('RGBA', (a[0].width * 2, a[0].height)); sheet.paste(a[0], (0, 0)); sheet.paste(a[1], (a[0].width, 0)); sheet.save(sys.argv[2] + '/dial.png')
    digits = Image.new('RGBA', (len(DIG) * 90 + 10, 140), (58, 60, 58, 255))
    for i, n in enumerate(DIG): digits.alpha_composite(wooden(n).resize((84, 120), Image.NEAREST), (10 + i * 90, 10))
    digits.save(sys.argv[2] + '/digits.png')
    frames, pos, speed, target, here = [], 3.0, 0.0, 3, 3
    plan = {12: 4, 30: 5, 48: 6, 100: 5, 115: 4, 130: 3, 145: 2, 160: 1, 175: 0}  # frame: target; floor 6 is reached at 85, 0 is the top
    for i in range(250):
        target = plan.get(i, target)
        if i == 85: here = 6
        if i == 225: here = 24
        speed += (160 * (target - pos) - 17 * speed) / 30; pos += speed / 30
        frames.append(scene(24, target if abs(target - pos) < .004 else pos, here, 4).convert('RGB').quantize(48, dither=0))
    frames[0].save(sys.argv[2] + '/dial.gif', save_all=True, append_images=frames[1:], duration=33, loop=0)
