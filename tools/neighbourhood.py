"""Bake original, layered room sprites, shop fronts and glass roughness. No external art."""
from pathlib import Path
import random
import math

import numpy as np
from PIL import Image, ImageDraw

MEDIA = Path(__file__).resolve().parents[1] / "game/media"
rng = random.Random(23751)
rand = rng.randint
pick = rng.choice
lights = [(255, 180, 96), (255, 210, 142), (249, 146, 76), (242, 220, 169),
          (165, 208, 219), (124, 176, 220), (177, 211, 192), (255, 192, 131)]


def glow(x, y, u, v, rx, ry):
    return np.exp(-((x-u)/rx)**2 - ((y-v)/ry)**2)


def shade(col, gain):
    return tuple(min(255, int(i*gain)) for i in col)


def books(draw, x, bottom, span, col, height):
    for i in range(x, x+span, 4):
        draw.rectangle((i, bottom-rand(height//2, height), i+3, bottom),
                       shade(col, rng.uniform(.25, .71)))
    draw.rectangle((x-2, bottom, x+span+2, bottom+2), shade(col, .13))


def plant(draw, u, v, col):
    draw.polygon([(u-10, v-15), (u+10, v-15), (u+7, v), (u-7, v)], col)
    for _ in range(17):
        a, b = u+rand(-20, 20), v-rand(23, 57)
        draw.line((u, v-13, a, b), col, 2)
        draw.ellipse((a-5, b-3, a+4, b+3), col)


def rooms():
    w, h = 160, 112
    layers = [Image.new(mode, (8*w, 8*h)) for mode in ("RGB", "L")]
    y, x = np.mgrid[:h, :w]
    for i in range(64):
        col = lights[i//8]
        layout = i % 8
        lamp = rand(38, 113)
        level = 32 if layout in [1, 3, 6] else 57
        pool = .28+.49*glow(x, y, lamp, level, 85, 68)
        pool += .64*glow(x, y, lamp, level+4, 30, 26)
        if layout in [5, 6]:
            pool += .55*glow(x, y, 80, 54, 97, 20)
        room = Image.fromarray(np.clip(pool[:, :, None]*col, 0, 255).astype('uint8'))
        d = ImageDraw.Draw(room)
        ink, wood = shade(col, .14), shade(col, .32)
        d.rectangle((0, 0, w, 8), wood)
        d.rectangle((0, 96, w, h), ink)
        d.rectangle((4, 18, 40, 95), wood)
        d.rectangle((7, 21, 37, 94), shade(pick(lights), rng.uniform(.16, .74)))
        d.rectangle((10, 22, 15, 94), ink)
        d.rectangle((122, 12, 159, 93), wood)
        for v in (29, 46, 63, 80):
            books(d, 124, v, 32, col, 14)
        if layout in [0, 1, 2, 4, 7]:
            u = 85 if lamp < 80 else 49
            d.rectangle((u, 28, u+28, 51), wood)
            d.rectangle((u+3, 31, u+25, 48), shade(pick(lights), .65))
            d.polygon([(u+4, 47), (u+15, 38), (u+25, 47)], wood)
            d.rounded_rectangle((43, 71, 119, 92), 6, wood)
            d.rounded_rectangle((45, 80, 116, 97), 4, ink)
            d.rounded_rectangle((79, 69, 98, 81), 3, shade(col, .48))
        elif layout in [3, 5, 6]:
            for u in range(32, 143, 23):
                d.rectangle((u, 9, u+21, 42), shade(col, rng.uniform(.45, .82)))
                d.line((u+3, 31, u+3, 39), ink, 2)
                d.rectangle((u, 73, u+21, 94), wood)
            d.rectangle((30, 44, 147, 46), (255, 244, 202))
            d.rectangle((26, 68, 149, 72), ink)
            for u in range(42, 120, 18):
                d.rectangle((u, rand(52, 66), u+rand(3, 11), 67), shade(col, .38))
        if level == 32:
            d.line((lamp, 0, lamp, level), ink, 2)
        else:
            d.line((lamp, 55, lamp, 92), ink, 3)
        d.polygon([(lamp-9, level-11), (lamp+9, level-11), (lamp+15, level+4),
                   (lamp-15, level+4)], shade(col, 1.18))
        d.ellipse((lamp-14, level+2, lamp+14, level+6), (255, 250, 211))
        front = Image.new("L", (w, h))
        f = ImageDraw.Draw(front)
        u = pick([36, 56, 102, 122])
        if layout in [0, 2, 6]:
            f.rectangle((u-24, 81, u+24, 112), 218)
            plant(f, u, 82, 224)
        elif layout in [1, 4, 5]:
            f.rounded_rectangle((u-35, 68, u+12, 89), 5, 198)
            f.rectangle((9, 81, 141, 87), 233)
            f.rectangle((u+19, 67, u+30, 81), 186)
        elif layout == 7:
            f.line((0, 27, 160, 33), 220, 2)
            for v in range(18, 136, 25):
                f.rectangle((v, 30, v+20, rand(46, 76)), rand(70, 212))
        for edge in [0, 160]:
            span = rand(11, 45)
            for v in range(span):
                a = abs(edge-v)
                f.line((a, 0, a+(4 if edge else -4), 112), int(131+46*math.sin(.81*v)))
        origin = (i%8*w, i//8*h)
        for layer, sprite in zip(layers, (room, front)):
            layer.paste(sprite, origin)
    layers[0].save(MEDIA/"homes.png")
    layers[1].save(MEDIA/"sills.png")


def shops():
    w, h = 288, 128
    atlas = Image.new("RGB", (4*w, 2*h))
    y, x = np.mgrid[:h, :w]
    for i in range(8):
        c = lights[(i*3+1)%8]
        dark = (12, 22, 33)
        z = .18 + .62*glow(x, y, 144, 49, 140, 46) + .22*np.cos(x*.051)**2
        room = Image.fromarray(np.clip(z[:, :, None]*c, 0, 255).astype('uint8'))
        d = ImageDraw.Draw(room)
        if i in [1, 4]:
            for v in [58, 78, 98]:
                books(d, 7, v, 270, c, 16)
        elif i in [0, 3, 6]:
            for u in range(36, 270, 53):
                d.line((u, 5, u, 50), dark, 2)
                d.ellipse((u-9, 42, u+9, 55), (255, 229, 163))
                d.rectangle((u, 84, u+24, 114), shade(c, .26))
                d.rectangle((u-4, 83, u+28, 87), shade(c, .87))
                d.rounded_rectangle((u-12, 78, u, 107), 2, dark)
            plant(d, 240, 111, shade(c, .18))
        else:
            d.rectangle((5, 20, 275, 117), (30, 42, 57))
            for v in range(33, 113, 4):
                d.line((8, v, 273, v), (53, 68, 77))
        for u in [0, 40, 88, 179, 220, 277]:
            d.rectangle((u, 0, u+5, 126), dark)
        d.rectangle((3, 0, 284, 35), dark)
        d.rectangle((0, 114, 288, 128), (19, 27, 39))
        d.rectangle((9, 31, 266, 34), shade(c, 1.13 if i%3==0 else .53))
        d.rectangle((9, 2, 255, 24), shade(c, .17))
        # Abstract geometric marquees without new in-world statements.
        if i in [1, 4, 6, 0]:
            for u in range(63, 196, 16):
                d.rectangle((u, 8, u+rand(5, 11), 18), shade(c, .95))
                d.rectangle((u, 13, u+5, 14), dark)
        else:
            d.rectangle((232, 57, 263, 113), (120, 51, 35))
            for v in range(63, 86, 8):
                d.rectangle((235, v, 259, v+5), (191, 224, 232))
        atlas.paste(room, (i%4*w, i//4*h))
    atlas.save(MEDIA/"fronts.png")


def glass():
    # Stationary condensation, polishing streaks and fine vertical runoff.
    size = 512
    y, x = np.mgrid[:size, :size]
    noise = np.random.default_rng(237)
    fields = []
    for u, v in [(10, 9), (55, 9), (160, 100), (380, 25)]:
        grid = Image.fromarray(noise.integers(0, 256, (v, u), dtype=np.uint8))
        fields.append(np.asarray(grid.resize((size, size), Image.Resampling.BICUBIC), float))
    broad, streaks, grain, marks = fields
    arcs = np.hypot(x-351, y-582)+.01*grain
    brush = 42*np.maximum(0, np.cos(arcs*.21))**12
    data = np.dstack((broad*.53+streaks*.27+grain*.2, brush+.48*marks+.32*grain, streaks))
    Image.fromarray(np.clip(data, 0, 255).astype('uint8')).save(MEDIA/"bloom_map.png")


if __name__ == "__main__":
    rooms()
    shops()
    glass()
