#!/usr/bin/env python3
"""Tests tools/import_art.py and tools/make_atlas.py with a stand-in smelter drawn here.

  python3 tools/test_import_art.py              run the tests in a temporary folder
  python3 tools/test_import_art.py --draw DIR   only draw the stand-in into DIR (1024 px, white, off centre)

Nothing in art/ or assets/ is touched.
"""
import json
import os
import shutil
import sys
import tempfile
from argparse import Namespace

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import import_art  # noqa: E402
import make_atlas  # noqa: E402

BRASS, WALNUT, CREAM, TEAL = (201, 154, 61), (92, 58, 40), (240, 226, 199), (78, 154, 144)
FIRE = (244, 132, 52)
# Every view a little elsewhere in the picture and at another size, as a generator would do it.
WHERE = {'SE': (430, 640, 4.1), 'SW': (590, 700, 3.7), 'NW': (520, 600, 4.4), 'NE': (610, 660, 3.5)}


def tone(c, k):
    return tuple(int(max(0, min(255, v * k))) for v in c)


def draw(view, size=1024):
    """A plate, a brass body with a cream fire door on its front, and a bell-shaped hood."""
    turn = import_art.VIEWS.index(view)
    cx, cy, k = [v * 2 for v in WHERE[view]]

    def at(x, y, z):
        for _ in range(turn):
            x, y = -y, x
        return (cx + (x - y) * 65 * k, cy + ((x + y) * 32.5 - z) * k)

    shadow = Image.new('L', (size * 2, size * 2), 0)
    ImageDraw.Draw(shadow).ellipse([cx - 78 * k, cy - 30 * k, cx + 92 * k, cy + 44 * k], fill=90)
    shadow = shadow.filter(ImageFilter.GaussianBlur(14 * k / 2))
    im = Image.composite(Image.new('RGB', shadow.size, (0, 0, 0)), Image.new('RGB', shadow.size, (255, 255, 255)), shadow)
    pen = ImageDraw.Draw(im)

    def faces(ring0, z0, ring1, z1, col):
        n = len(ring0)
        for i in range(n):
            a, b = ring0[i], ring0[(i + 1) % n]
            c, d = ring1[(i + 1) % n], ring1[i]
            q = [at(*a, z0), at(*b, z0), at(*c, z1), at(*d, z1)]
            # Only faces turned to the viewer: their outline runs one way round on the screen.
            area = sum(q[j][0] * q[(j + 1) % 4][1] - q[(j + 1) % 4][0] * q[j][1] for j in range(4))
            if area > 0:
                mid = (q[0][0] + q[1][0]) / 2 - cx
                pen.polygon(q, tone(col, 0.86 - 0.3 * mid / (65 * k)))
        pen.polygon([at(*p, z1) for p in ring1], tone(col, 1.12))

    def box(r):
        return [(-r, -r), (r, -r), (r, r), (-r, r)]

    def round_(r):
        return [(r * np.cos(t), r * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 20, endpoint=False)]
    faces(box(0.5), 0, box(0.5), 6, WALNUT)
    faces(box(0.38), 6, box(0.38), 40, BRASS)
    faces(box(0.4), 40, box(0.4), 45, TEAL)
    if turn < 2:
        pen.polygon([at(0.381, -0.24, 8), at(0.381, 0.24, 8), at(0.381, 0.24, 34), at(0.381, -0.24, 34)], CREAM)
        pen.polygon([at(0.382, -0.13, 10), at(0.382, 0.13, 10), at(0.382, 0.13, 26), at(0.382, -0.13, 26)], FIRE)
    bell = [(0.36, 45), (0.3, 50), (0.21, 60), (0.17, 72), (0.12, 80), (0.05, 84)]
    for (r0, z0), (r1, z1) in zip(bell, bell[1:]):
        faces(round_(r0), z0, round_(r1), z1, BRASS)
    return im.resize((size, size), Image.LANCZOS)


def draw_all(folder):
    names = {'SE': 'smelter_SE.png', 'SW': 'smelter_lower_left.png', 'NW': 'Smelter upper left.png', 'NE': 'smelter-ur.png'}
    for view, name in names.items():
        draw(view).save(os.path.join(folder, name))


def main():
    fails = []

    def check(ok, what):
        if not ok:
            fails.append(what)
            print('  FAIL:', what)
    # Long footprints: a plain block of the right proportions is measured to the pixel, in both directions.
    for fw, fh in ((3, 2), (1, 2), (0.25, 1), (3, 3)):
        im = Image.new('L', (900, 700))

        def at(x, y, z, k=1.5):
            return (430 + (x - y) * 65 * k, 420 + ((x + y) * 32.5 - z) * k)
        a, b = fw / 2, fh / 2
        ImageDraw.Draw(im).polygon([at(-a, b, 0), at(a, b, 0), at(a, -b, 0), at(a, -b, 40), at(-a, -b, 40), at(-a, b, 40)], 255)
        base = import_art.measure_base(np.asarray(im) / 255.0, fw, fh)
        check(abs(base['width'] - (fw + fh) * 65 * 1.5) < 4 and abs(base['deep'] - 1) < 0.05 and abs(base['x'] - 430) < 2,
              'the base of %s by %s tiles is found: %s' % (fw, fh, base))
    tmp = tempfile.mkdtemp()
    try:
        given, art, out = [os.path.join(tmp, n) for n in ('in', 'art', 'out')]
        os.makedirs(given)
        os.makedirs(out)
        shutil.copytree(os.path.join(import_art.ROOT, 'art'), art, ignore=shutil.ignore_patterns('*_SE.png', '*_SW.png', '*_NW.png', '*_NE.png'))
        for f, text in (('map.json', '{"buildings": {"miner": "nothing"}, "pictures": {}}'), ('mirror.json', '{}'), ('offsets.json', '{}')):
            with open(os.path.join(art, f), 'w') as h:
                h.write(text)
        args = Namespace(input=given, art=art, out=out, preview=None, no_shadow=False, no_map=False, no_atlas=False)
        draw_all(given)
        check(import_art.run(args) == 0, 'all four views are taken')
        with open(os.path.join(out, 'atlas.json')) as f:
            data = json.load(f)
        check(data['map'].get('buildings') == {'smelter': {'sprite': 'smelter'}}, 'the smelter is mapped, a missing picture is not')
        check('machine_generator_SE' in data['sprites'], 'the placeholder is still there')
        for view in import_art.VIEWS:
            f = np.asarray(Image.open(os.path.join(art, 'src', 'smelter_%s.png' % view))).astype(int)
            solid = f[..., 3] > 200
            cols = np.where(solid.any(axis=0))[0]
            rows = np.where(solid.any(axis=1))[0]
            half = 65 * import_art.FILL
            check(abs((cols[0] + cols[-1] + 1) / 2 - 256) < 1.0, '%s stands in the middle (%.1f)' % (view, (cols[0] + cols[-1] + 1) / 2))
            check(abs(cols[-1] + 1 - cols[0] - 2 * half) < 2.0, '%s covers its tile (%d)' % (view, cols[-1] + 1 - cols[0]))
            check(abs(rows[-1] + 1 - 315.5 - half / 2) < 1.6, '%s ends at the near corner (%.1f)' % (view, rows[-1] + 1 - 315.5))
            seen = f[..., 3] > 60
            pale = seen & (f[..., :3].min(axis=2) > 235)
            check(pale.sum() < 6, '%s has no white rim (%d)' % (view, pale.sum()))
            check(((f[..., 3] > 8) & (f[..., 3] < 130)).sum() > 100, '%s keeps its shadow' % view)
        # Mirrored views, no shadow, a correction by hand, and files that cannot be used.
        for f in os.listdir(given):
            if 'SE' not in f:
                os.remove(os.path.join(given, f))
        draw('SE').save(os.path.join(given, 'nonsense_SE.png'))
        draw('SE').save(os.path.join(given, 'belt_SE.png'))
        with open(os.path.join(art, 'mirror.json'), 'w') as h:
            h.write('{"smelter": {"SW": "SE"}}')
        with open(os.path.join(art, 'offsets.json'), 'w') as h:
            h.write('{"smelter_SE": {"dx": 10}}')
        args.no_shadow = True
        check(import_art.run(args) == 2, 'unknown and code-drawn pieces are turned away')
        a, b = [np.asarray(Image.open(os.path.join(art, 'src', 'smelter_%s.png' % v))) for v in ('SE', 'SW')]
        check((a[:, ::-1] == b).all(), 'the mirrored view is the other one flipped')
        cols = np.where((a[..., 3] > 200).any(axis=0))[0]
        check(abs((cols[0] + cols[-1] + 1) / 2 - 266) < 1.0, 'the correction by hand moves it')
        check(((a[..., 3] > 8) & (a[..., 3] < 130)).sum() < 400, 'the shadow is gone (%d)' % ((a[..., 3] > 8) & (a[..., 3] < 130)).sum())
        draw('SW').save(os.path.join(given, 'smelter_SW.png'))
        import_art.run(args)
        b = np.asarray(Image.open(os.path.join(art, 'src', 'smelter_SW.png')))
        with open(os.path.join(art, 'mirror.json')) as f:
            check(json.load(f) == {} and (a[:, ::-1] != b).any(), 'a picture of its own replaces the mirrored view for good')
    finally:
        shutil.rmtree(tmp)
    print('TEST import_art', 'FAIL' if fails else 'PASS')
    return 1 if fails else 0


if __name__ == '__main__':
    if len(sys.argv) == 3 and sys.argv[1] == '--draw':
        os.makedirs(sys.argv[2], exist_ok=True)
        draw_all(sys.argv[2])
    else:
        sys.exit(main())
