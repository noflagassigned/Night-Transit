"""Small shared surface map. R cut varnish, G handprints, B spun yarn."""
from pathlib import Path
from random import Random
from math import sin, cos
import numpy as np
from PIL import Image, ImageDraw

rng = Random(237052)
size = 512
cuts = Image.new('L', (size, size))
draw = ImageDraw.Draw(cuts)
for _ in range(240):
    x, y = rng.uniform(0, size), rng.uniform(0, size)
    angle = rng.gauss(0, .24) if rng.random() > .14 else rng.uniform(0., 3.)
    length = 1.5 + rng.random() ** 4 * 41
    dx, dy = length*cos(angle), length*sin(angle)
    for j, weight in enumerate([.18, .37, .69, 1, .72, .54, .36, .12]):
        draw.line((x+dx*j/8, y+dy*j/8, x+dx*(j+1)/8, y+dy*(j+1)/8),
                  int(rng.uniform(70, 248)*weight))

y, x = np.mgrid[0:size, 0:size]
oil = np.zeros((size, size))
# Three interrupted whorls, made mathematically, no biometric source.
for px, py, angle in [(108, 147, -.34), (174, 148, -.16), (336, 369, .53)]:
    a = (x-px)*cos(angle) + (y-py)*sin(angle)
    b = (y-py)*cos(angle) - (x-px)*sin(angle)
    d = (a/29)**2 + (b/43)**2
    ridges = np.hypot(a + .055*b + 2*np.sin(b*.13), (b-4)*.61)
    phase = 1.71*ridges + .35*np.sin(.51*b+.05*a)
    oil += np.maximum(0., 1-d)**1.4 * (.56+.44*np.sin(phase)) * (.77+.23*np.cos(a*.7+b*.03))
u, v = x*np.pi/4, y*np.pi/4
weft = np.sin(u+.23*np.sin(v))
warp = np.cos(v+.18*np.sin(u))
nap = .5+.285*weft*warp+.11*np.sin(2*u+2*v)+.057*np.sin(5*u-3*v)
packed = np.stack([np.array(cuts), oil*255, nap*255], axis=2)
Image.fromarray(packed.clip(0, 255).astype('uint8')).save(
    Path(__file__).resolve().parents[1] / 'game/media/finish.png', optimize=True)
