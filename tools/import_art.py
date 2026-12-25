#!/usr/bin/env python3
"""Brings finished pictures into the game: cuts them out, fits them to their tiles and rebuilds the atlas.

  python3 tools/import_art.py INPUT_DIR --preview look.png    show the pieces on their tiles, change nothing
  python3 tools/import_art.py INPUT_DIR                       put them into the game

Files are named after the piece and the side its front faces: smelter_SE.png, smelter_lower_right.png,
"Water still lower left.jpg". Sides: SE = lower right, SW = lower left, NW = upper left, NE = upper right.
The piece is an id from src/data/buildings.gd, the name the game shows for it, or a name in art/sizes.json.

A machine that moves has more pictures of the same views: smelter_w1_SE.png, smelter_w2_SE.png and so on are shown
in turn while it works, smelter_off_SE.png while it stands idle. Give the still picture in the same run: the others
are then set exactly like it and do not jump.

What happens to each picture: the plain background goes, the base is measured and scaled to the footprint, and the piece is set on a 512x512 frame with its ground centre at (256, 315.5). The result goes to
art/src. The best background is one flat screen colour, pure green, or pure magenta for a piece with green on it:
soft edges, glass and pale enamel all come out clean, and the tool lays a soft shadow under the piece itself. A white
or other light background works for strongly coloured pieces (its soft shadow becomes a see-through one), and a
picture that is already transparent stays as it is. Views named in art/mirror.json are made from others. A building with all four views is entered in
art/map.json, so the game uses it. Then the atlas is built again.

Options:
  --preview OUT.png   only draw the pieces on terracotta tiles beside an astronaut, with their belt sides
  --no-shadow         throw the soft shadow away
  --no-map            do not enter anything in art/map.json
  --no-atlas          write art/src but do not build the atlas
  --art DIR, --out DIR   another art or assets folder (for tests)

art/offsets.json corrects single pictures ("smelter_SW") or all views of a piece ("smelter"):
  dx, dy     move by so many game pixels (right, down)
  scale      times the size worked out from the base
  squash     times the height, for pictures drawn from a little too high (the tool prints a value to try)
  fill       share of the footprint the base covers (0.94)
  round      true: the base is round, not a diamond, and fills less of its tiles
  shadow     false: no shadow; a number: how dark the one the tool lays under a piece is (0.42)
  holes      true: also cut out background seen through gaps in the piece
  tolerance  how far from the background colour still counts as background (0.04)

art/mirror.json lists views to make instead of reading: {"smelter": {"SW": "SE", "NW": "NE"}} mirrors,
{"water_tank": {"SW": "=SE", "NW": "=SE", "NE": "=SE"}} copies unchanged, for pieces that look the same all round.
A picture given for such a view is used instead, and its rule is struck out.

art/sizes.json holds what the building table does not say: how much of the footprint small pieces cover, and the
sizes of parts, people, rocks and other pictures that are not buildings.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_atlas  # noqa: E402

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
VIEWS = ['SE', 'SW', 'NW', 'NE']
CENTRE = (256.0, 315.5)
TILE = 130.0
FILL = 0.94
WORK = 1536          # pictures larger than this are reduced first; nothing in the game is near that size
SHADOW_OWN = 0.42    # the shadow laid under a piece that came without one
SHADOW_MOST = 0.3    # darker ones would dim the belts and the blue and orange marks beside the piece
# Highest point above the ground centre, by footprint cells, before a piece hides too much behind it.
TALLEST = {1: 100, 2: 110, 4: 160, 6: 170, 9: 200}
LOW = 50             # and for pieces people hop over
SIDES = {
    'SE': ['se', 'lr', 'lower_right', 'bottom_right', 'down_right', 'front_right'],
    'SW': ['sw', 'll', 'lower_left', 'bottom_left', 'down_left', 'front_left'],
    'NW': ['nw', 'ul', 'upper_left', 'top_left', 'up_left', 'back_left'],
    'NE': ['ne', 'ur', 'upper_right', 'top_right', 'up_right', 'back_right'],
}


class Trouble(Exception):
    pass


# ---------------------------------------------------------------- what the pieces are

def slug(s):
    return re.sub(r'[^a-z0-9]+', '_', s.lower()).strip('_')


def read_buildings(path=os.path.join(ROOT, 'src/data/buildings.gd')):
    """id -> size, height class, picture, turn and ports, read from the building table."""
    with open(path) as f:
        text = f.read()
    starts = list(re.finditer(r'_(?:add|machine)\(all, "(\w+)", "([^"]+)"', text))
    out = {}
    for i, m in enumerate(starts):
        body = text[m.end():starts[i + 1].start() if i + 1 < len(starts) else len(text)].split('\nstatic func')[0]
        size = re.search(r'"size": Vector2i\((\d+), (\d+)\)', body)
        height = re.search(r'"height": "(\w+)"', body)
        turn = re.search(r'"sprite_turn": (\d+)', body)
        sprite = re.search(r'"sprite": "(\w*)"', body)
        ports = [(io, int(x), int(y), int(d), bool(pipe)) for io, x, y, d, pipe in
                 re.findall(r'_(in|out)\((\d+), (\d+), (\d+)(, "pipe")?\)', body)]
        out[m[1]] = {'name': m[2], 'tiles': [int(size[1]), int(size[2])] if size else [1, 1],
                     'height_class': height[1] if height else 'tall', 'turn': int(turn[1]) if turn else 0,
                     'sprite': sprite[1] if sprite else '', 'ports': ports, 'building': True}
    return out


def load(path, default):
    if not os.path.exists(path):
        return default
    with open(path) as f:
        return json.load(f)


def pieces(art):
    out = read_buildings()
    for name, d in load(os.path.join(art, 'sizes.json'), {}).items():
        out.setdefault(name, {}).update(d)
    return out


def parse_name(stem, known):
    """'smelter lower right (1)' -> ('smelter', 'SE', ''). The view is None when the name has none.
    The last part is '_w2' for the second working picture and '_off' for the idle one."""
    s = slug(re.sub(r'\(\d+\)$', '', stem.strip()))
    kind = ''
    view = None
    for v, words in SIDES.items():
        for w in words:
            if s.endswith('_' + w):
                view, s = v, s[:-len(w) - 1]
                break
        if view:
            break
    m = re.search(r'_(w\d+|off)$', s)
    if m and not any(s in (n.lower(), slug(d.get('name', n))) for n, d in known.items()):
        kind, s = '_' + m[1], s[:m.start()]
    for name, d in known.items():
        if s in (name.lower(), slug(d.get('name', name))):
            return name, view, kind
    raise Trouble('no piece is called "%s"; see the ids in art/PROMPTS.md' % s)


# ---------------------------------------------------------------- cutting out

def flood(mask, seeds):
    """The parts of `mask` joined to a seed, by filling whole runs along rows and columns in turn."""
    def runs(m, s):
        flat = m.ravel()
        edge = np.ones_like(flat)
        edge[1:] = flat[1:] != flat[:-1]
        edge[::m.shape[1]] = True
        ids = np.cumsum(edge) - 1
        hit = np.bincount(ids, weights=(s & m).ravel()) > 0
        return (hit[ids] & flat).reshape(m.shape)
    got = seeds & mask
    count = -1
    while got.sum() != count:
        count = got.sum()
        got = runs(mask, got)
        got = runs(mask.T, got.T).T
    return got


def shrink(mask, by):
    """Takes `by` pixels off the edge of a mask. What lies beyond the picture counts as inside."""
    im = Image.fromarray((np.pad(mask, by, mode='edge') * 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.MinFilter(by * 2 + 1)))[by:-by, by:-by] > 127


def blur(a, r):
    """Mean over a square of 2r+1 pixels."""
    for axis in (0, 1):
        p = np.pad(a, [(r + 1, r) if i == axis else (0, 0) for i in range(a.ndim)])
        c = np.cumsum(p, axis=axis, dtype=np.float64)
        n = c.shape[axis]
        a = (np.take(c, range(2 * r + 1, n), axis) - np.take(c, range(0, n - 2 * r - 1), axis)) / (2 * r + 1)
    return a


def spread(col, mask, r):
    """Colour of the nearest pixels of `mask`, and whether there are any within reach."""
    m = mask.astype(np.float64)
    w = blur(m, r)
    c = blur(col * m[..., None], r)
    ok = w > 1e-6
    return np.where(ok[..., None], c / np.maximum(w, 1e-6)[..., None], col), ok


def cut_screen(c, key, back_key):
    """A piece in front of a flat screen colour. `key` says how much of that colour a pixel has more than the
    piece could: (colour without the screen's tint, cover)."""
    top = min(0.30, back_key * 0.6)
    cover = 1.0 - np.clip((key - 0.08) / (top - 0.08), 0.0, 1.0)
    # Marks in a corner and stray specks: only what hangs together with the body of the piece stays.
    piece = cover > 0.5
    body = flood(piece, shrink(piece, max(6, c.shape[1] // 40)))
    if body.mean() < 0.01:
        raise Trouble('nothing left after taking the background away')
    cover = np.where(blur(body.astype(np.float64), 3) > 0, cover, 0.0)
    return cover


def cut_out(im, opt):
    """Picture -> (colour, cover of the piece, strength of the shadow), all 0..1. The shadow is None for a
    picture without one, which gets a shadow laid under it."""
    if im.mode in ('RGBA', 'LA', 'PA') or 'transparency' in im.info:
        rgba = np.asarray(im.convert('RGBA'), dtype=np.float64) / 255.0
        if (rgba[..., 3] < 0.05).mean() > 0.05:
            a = rgba[..., 3]
            col = rgba[..., :3]
            # A shadow in a cut-out picture is see-through black.
            dark = (a < 0.8) & (col.max(axis=2) < 0.2)
            cover = np.where(dark, 0.0, a)
            return col, cover, np.where(dark, a, 0.0) if opt.get('shadow', True) else np.zeros_like(a)
    c = np.asarray(im.convert('RGB'), dtype=np.float64) / 255.0
    rim = max(3, min(c.shape[:2]) // 60)
    border = np.concatenate([c[:rim].reshape(-1, 3), c[-rim:].reshape(-1, 3), c[:, :rim].reshape(-1, 3), c[:, -rim:].reshape(-1, 3)])
    back = np.median(border, axis=0)
    if (np.abs(border - back).max(axis=1) > 0.12).mean() > 0.12:
        raise Trouble('the background is not plain, or the piece touches the edge of the picture; make it again')
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    if back[1] - max(back[0], back[2]) > 0.15:
        key = g - np.maximum(r, b)
        cover = cut_screen(c, key, back[1] - max(back[0], back[2]))
        col = c.copy()
        # The screen also tints the piece a little: its edges, and faintly everything that faces it.
        col[..., 1] = np.clip(np.where(key > 0.02, np.maximum(r, b), g) - 0.02, 0.0, 1.0)
        col[..., 0] = np.clip(r + 0.008, 0.0, 1.0)
        return col, cover, None
    if min(back[0], back[2]) - back[1] > 0.15:
        key = np.minimum(r, b) - g
        cover = cut_screen(c, key, min(back[0], back[2]) - back[1])
        col = c.copy()
        col[..., 0] = np.where(key > 0.02, r - key, r)
        col[..., 2] = np.where(key > 0.02, b - key, b)
        return col, cover, None
    if back.min() < 0.55:
        raise Trouble('the background is dark; ask for a plain green one')
    tol = float(opt.get('tolerance', 0.04))
    ratio = c / back
    light = ratio.mean(axis=2)
    near = np.abs(c - back).max(axis=2) < tol
    # A soft shadow is the background made darker: no colour of its own and no hard steps.
    tinge = ratio.max(axis=2) - ratio.min(axis=2)
    step = np.zeros_like(light)
    down = np.abs(np.diff(light, axis=0))
    across = np.abs(np.diff(light, axis=1))
    step[1:] = down
    step[:-1] = np.maximum(step[:-1], down)
    step[:, 1:] = np.maximum(step[:, 1:], across)
    step[:, :-1] = np.maximum(step[:, :-1], across)
    shade = (tinge < 0.06) & (light > 0.35) & (step < 0.035)
    seeds = np.zeros(light.shape, bool)
    seeds[[0, -1]] = True
    seeds[:, [0, -1]] = True
    ground = flood(near | shade, seeds)
    gaps = near & ~ground
    if opt.get('holes', False):
        ground |= flood(near, shrink(gaps, 2))
    elif shrink(gaps, 4).mean() > 0.004:
        print('    background shows through gaps in the piece; if they should be open, set "holes": true in art/offsets.json')
    piece = ~ground
    # Specks do not belong to it.
    piece = flood(piece, shrink(piece, 4))
    if piece.mean() < 0.01:
        raise Trouble('nothing left after taking the background away; the piece may be too pale')
    ground = ~piece
    # Along the edge every pixel mixes piece and background. Both colours are taken from close by.
    inside = shrink(piece, 2)
    outside = shrink(ground, 2)
    f, f_ok = spread(c, inside, 4)
    b, b_ok = spread(c, outside, 4)
    d = f - b
    mix = np.clip(((c - b) * d).sum(axis=2) / np.maximum((d * d).sum(axis=2), 1e-6), 0.0, 1.0)
    band = ~inside & ~outside
    cover = np.where(band & f_ok & b_ok, mix, piece.astype(np.float64))
    # Thin parts have no inside to compare with.
    col = np.where((band & f_ok)[..., None], c * cover[..., None] + f * (1.0 - cover[..., None]), c)
    shadow = np.zeros_like(light)
    if opt.get('shadow', True):
        dim = 1.0 - (np.where((band & b_ok)[..., None], b, c) / back).mean(axis=2)
        shadow = np.where(ground | band, np.clip((dim - 0.03) / 0.97, 0.0, SHADOW_MOST), 0.0)
        shadow[near & ~band] = 0.0
    return col, cover, shadow


# ---------------------------------------------------------------- measuring and placing

def measure_base(cover, fw=1.0, fh=1.0):
    """Finds the ground diamond of a piece in the picture: middle x, lowest row, width, where the corners are.

    On a 2:1 ground the left and right corners of a square base lie a quarter of its width above its lowest corner,
    so only that strip at the bottom is looked at: what juts out higher up does not count. A base of fw by fh tiles has
    one of them higher and the other lower."""
    rise = np.array([fw, fh]) * 0.5 / (fw + fh)
    solid = cover > 0.5
    rows = np.where(solid.any(axis=1))[0]
    bottom = rows[-1] + 1.0
    left = np.where(solid.any(axis=1), solid.argmax(axis=1), solid.shape[1])
    right = np.where(solid.any(axis=1), solid.shape[1] - solid[:, ::-1].argmax(axis=1), 0)
    width = float(right.max() - left.min())
    lo = hi = 0.0
    for _ in range(40):
        top = max(int(rows[0]), int(bottom - width * rise.max() * 1.15))
        lo, hi = float(left[top:int(bottom)].min()), float(right[top:int(bottom)].max())
        if hi - lo >= width:
            break
        width = hi - lo
    slack = max(1.0, width * 0.006)
    corners = [np.where(left <= lo + slack)[0].max(), np.where(right >= hi - slack)[0].max()]
    foot = solid[max(0, int(bottom - max(2, width * 0.012))):int(bottom)]
    cols = np.where(foot.any(axis=0))[0]
    return {'x': (lo + hi) * 0.5, 'bottom': bottom, 'width': width,
            'deep': float((bottom - 1 - np.array(corners)).sum() / (width * rise.sum())), 'nose': (float(cols.mean()) + 0.5 - lo) / width}


def footprint(d, view):
    """Tiles along the lower right and lower left edges of the piece in a view."""
    w, h = d['tiles']
    return (w, h) if (VIEWS.index(view) - d.get('turn', 0)) % 2 == 0 else (h, w)


def highest(d):
    """How far above its ground centre a building may reach, in game pixels."""
    if not d.get('building'):
        return 0
    return d.get('tall') or (LOW if d['height_class'] != 'tall' else TALLEST.get(d['tiles'][0] * d['tiles'][1], 200))


def place(col, cover, shadow, d, view, opt, say, like=None):
    """Scales and moves a cut-out piece onto its frame. `like` is the measured base of another picture of the same
    view, to set this one exactly as that. Returns the frame and the base."""
    own = shadow is None
    if own:
        shadow = np.zeros_like(cover)
    base = None
    solid = np.argwhere(cover > 0.5)
    (y0, x0), (y1, x1) = solid.min(axis=0), solid.max(axis=0) + 1
    squash = float(opt.get('squash', 1.0))
    if 'tiles' in d:
        fw, fh = footprint(d, view)
        fill = float(opt.get('fill', d.get('fill', 1.0 if d.get('height_class') == 'floor' else FILL)))
        if opt.get('round'):
            fill *= 0.72
        base = like or measure_base(cover, fw, fh)
        target = (fw + fh) * 0.5 * TILE * fill
        k = target / base['width']
        at = (base['x'], base['bottom'])
        to = (CENTRE[0], CENTRE[1] + target * 0.25)
        # The shadow fades out just beyond the footprint, whatever the generator drew.
        yy, xx = np.ogrid[:cover.shape[0], :cover.shape[1]]
        far = np.abs(xx + 0.5 - at[0]) / (base['width'] * 0.5) + np.abs(yy + 0.5 - (at[1] - base['width'] * 0.25)) / (base['width'] * 0.25)
        shadow = shadow * np.clip((1.4 - far) / 0.35, 0.0, 1.0)
        if own and opt.get('shadow', True) and d.get('height_class') != 'floor':
            # Darkest under the piece, gone a little way outside its footprint.
            dark = SHADOW_OWN if opt.get('shadow', True) is True else float(opt['shadow'])
            shadow = dark * np.clip((1.3 - far) / 0.3, 0.0, 1.0) ** 1.5
        if d.get('fit', 'base') == 'base' and not like:
            if abs(base['deep'] * squash - 1.0) > 0.12:
                say('the base looks %s than a 2:1 view; try "squash": %.2f in art/offsets.json, or make it again' % (
                    'taller' if base['deep'] > 1 else 'flatter', 1.0 / base['deep']))
            nose = 0.5 + (fw - fh) / (fw + fh) * 0.5
            if abs(base['nose'] - nose) > 0.09:
                say('the near corner of the base is %d%% across and should be %d%%: turned wrongly, or a wrong footprint' % (
                    round(base['nose'] * 100), round(nose * 100)))
    else:
        target = d.get('height') or d['width']
        k = target / float((y1 - y0) if 'height' in d else (x1 - x0))
        middle = float((np.arange(cover.shape[1]) * cover.sum(axis=0)).sum() / cover.sum()) + 0.5
        if d.get('anchor', 'bottom') == 'centre':
            at, to = ((x0 + x1) * 0.5, (y0 + y1) * 0.5), CENTRE
        else:
            at, to = (middle, float(y1)), (CENTRE[0], CENTRE[1] + float(d.get('foot', 0)))
    k *= float(opt.get('scale', 1.0))
    to = (to[0] + float(opt.get('dx', 0)), to[1] + float(opt.get('dy', 0)))
    ky = k * squash
    if k > 1.0:
        say('the picture is smaller than its size in the game and will look soft; generate it larger')
    alpha = cover + (1.0 - cover) * shadow
    rgb = col * (cover / np.maximum(alpha, 1e-6))[..., None]
    rgba = Image.fromarray((np.clip(np.dstack([rgb, alpha]), 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA')
    # The frame, seen as a piece of the picture. Pillow scales with the colours weighted by cover.
    left, top = at[0] - to[0] / k, at[1] - to[1] / ky
    pad = int(np.ceil(max(0, -left, -top, left + 512 / k - rgba.width, top + 512 / ky - rgba.height))) + 2
    wide = ImageOps.expand(rgba, pad, (0, 0, 0, 0))
    frame = wide.resize((512, 512), Image.LANCZOS, box=(left + pad, top + pad, left + pad + 512 / k, top + pad + 512 / ky))
    out = np.asarray(frame).copy()
    out[out[..., 3] < 5] = 0
    frame = Image.fromarray(out, 'RGBA')
    if (out[[0, -1], :, 3] > 20).any() or (out[:, [0, -1], 3] > 20).any():
        say('the piece runs off its 512x512 frame')
    rise = to[1] - (at[1] - y0) * ky
    tall = CENTRE[1] - rise
    limit = highest(d)
    if limit and tall > limit * 1.08:
        say('%d px tall; it will hide what stands behind it (aim for %d)' % (tall, limit))
    return frame, base


# ---------------------------------------------------------------- a look before it goes in

def preview(done, known, path, art):
    base = make_atlas.from_atlas(os.path.join(art, 'placeholder', 'atlas.png'), os.path.join(art, 'placeholder', 'atlas.json'))
    person, px, py = base['astronautA_SE']
    person = person.resize((round(person.width * 1.15), round(person.height * 1.15)), Image.LANCZOS)
    names = sorted({n for n, _ in done})
    cell = 460
    sheet = Image.new('RGB', (cell * 4, (cell + 190) * len(names)), (31, 25, 26))
    pen = ImageDraw.Draw(sheet)
    for r, name in enumerate(names):
        d = known[name]
        for c, view in enumerate(VIEWS):
            tile = Image.new('RGBA', (cell, cell), (0xc8, 0x64, 0x3f, 255))
            draw = ImageDraw.Draw(tile)
            fw, fh = footprint(d, view) if 'tiles' in d else (1, 1)
            mid = (cell * 0.5, cell * 0.62)

            def at(x, y):
                return (mid[0] + (x - y) * 65.0, mid[1] + (x + y) * 32.5)
            shift = ((fw - 1) * 0.5 % 1, (fh - 1) * 0.5 % 1)
            for x in range(-6, 7):
                for y in range(-6, 7):
                    q = (x - shift[0], y - shift[1])
                    if (x + y) % 2 == 0:
                        draw.polygon([at(q[0] - .5, q[1] - .5), at(q[0] + .5, q[1] - .5), at(q[0] + .5, q[1] + .5), at(q[0] - .5, q[1] + .5)], (0xbe, 0x5e, 0x3a, 255))
            foot = [at(-fw / 2, -fh / 2), at(fw / 2, -fh / 2), at(fw / 2, fh / 2), at(-fw / 2, fh / 2)]
            draw.polygon(foot, (0xa8, 0x52, 0x33, 255))
            draw.line(foot + foot[:1], (255, 240, 200, 255), 2)
            turn = VIEWS.index(view) - d.get('turn', 0)
            for io, x, y, way, pipe in d.get('ports', []):
                w, h = d['tiles']
                ox, oy = x - (w - 1) / 2, y - (h - 1) / 2
                ux, uy = [(1, 0), (0, 1), (-1, 0), (0, -1)][way]
                for _ in range(turn % 4):
                    ox, oy, ux, uy = -oy, ox, -uy, ux
                a, b = ((1.05, 0.62) if io == 'in' else (0.62, 1.05))
                tip = at(ox + ux * b, oy + uy * b)
                draw.polygon([tip] + [at(ox + ux * a - uy * s, oy + uy * a + ux * s) for s in (0.2, -0.2)],
                             (0x4d, 0xb4, 0xff, 255) if io == 'in' else (0xff, 0xa0, 0x2e, 255))
            stand = at(fw / 2 + 0.55, -fh / 2 + 0.2) if fw + fh > 2 else at(1.1, -0.6)
            if (name, view) in done:
                draw.ellipse([stand[0] - 19, stand[1] - 9, stand[0] + 19, stand[1] + 9], (0x80, 0x3e, 0x26, 255))
                tile.alpha_composite(person, (round(stand[0] + px * 1.15), round(stand[1] + py * 1.15)))
                f = done[(name, view)]
                spot = (round(mid[0] - CENTRE[0]), round(mid[1] - CENTRE[1]))
                layer = Image.new('RGBA', tile.size, (0, 0, 0, 0))
                layer.paste(f, spot)
                tile.alpha_composite(layer)
            else:
                draw.text((mid[0] - 30, mid[1] - 60), 'missing', (255, 240, 200, 255))
            y0 = r * (cell + 190)
            sheet.paste(tile.convert('RGB'), (c * cell, y0))
            # The same at the size it has on a phone, sharp and squinted at.
            small = tile.convert('RGB').resize((cell * 2 // 5, cell * 2 // 5), Image.LANCZOS)
            sheet.paste(small, (c * cell + 20, y0 + cell + 3))
            sheet.paste(small.filter(ImageFilter.GaussianBlur(2.5)), (c * cell + 30 + small.width, y0 + cell + 3))
            pen.text((c * cell + 8, y0 + 6), '%s %s' % (name, view), (255, 250, 235))
    sheet.save(path)
    print('preview in', path)


# ---------------------------------------------------------------- the whole run

def views_from_mirror(name, rules, get):
    """Views of a piece made from others: [(view, picture)]"""
    out = []
    for view, src in rules.items():
        same = src.startswith('=')
        f = get(name, src.lstrip('='))
        if f is not None:
            out.append((view, f if same else ImageOps.mirror(f)))
    return out


def run(args):
    known = pieces(args.art)
    offsets = load(os.path.join(args.art, 'offsets.json'), {})
    mirror = load(os.path.join(args.art, 'mirror.json'), {})
    files = sorted(f for f in os.listdir(args.input) if f.lower().endswith(('.png', '.jpg', '.jpeg', '.webp')))
    if not files:
        sys.exit('no pictures in ' + args.input)
    done = {}
    bad = 0
    own_views = False
    bases = {}
    whole = {}

    def still_first(f):
        try:
            return (parse_name(os.path.splitext(f)[0], known)[2], f)
        except Trouble:
            return ('', f)
    for f in sorted(files, key=still_first):
        try:
            piece, view, kind = parse_name(os.path.splitext(f)[0], known)
            d = known[piece]
            name = piece + kind
            whole[name] = piece
            if d.get('building') and not d['sprite']:
                raise Trouble('%s is drawn in code and takes no picture' % name)
            if d.get('single'):
                view = None
            elif view is None and set(mirror.get(piece, {}).values()) == {'=SE'}:
                view = 'SE'
            if view is None and not d.get('single'):
                raise Trouble('the name does not say which side the front faces, such as %s_lower_right.png' % name)
            if (name, view or 'SE') in done:
                raise Trouble('there is already a picture for this view')
            opt = dict(offsets.get(piece, {}))
            opt.update(offsets.get('%s_%s' % (piece, view or 'SE'), {}))
            if args.no_shadow or d.get('shadow') is False:
                opt['shadow'] = False
            print('%s -> %s %s' % (f, name, view or 'all views'))
            im = Image.open(os.path.join(args.input, f))
            im.thumbnail((WORK, WORK), Image.LANCZOS)
            frame, base = place(*cut_out(im, opt), d, view or 'SE', opt, lambda s: print('    ' + s),
                                bases.get((piece, view)) if kind else None)
            if not kind:
                bases[(piece, view)] = base
            elif (piece, view) not in bases:
                print('    set by its own base; give %s_%s in the same run so that it cannot jump' % (piece, view))
            if view:
                done[(name, view)] = frame
                if not kind and mirror.get(piece, {}).pop(view, None):
                    print('    used instead of a mirrored view from now on')
                    own_views = True
            else:
                # One picture serves all four views; "mirror" flips every other one so that rocks look less alike.
                for v in VIEWS:
                    done[(name, v)] = ImageOps.mirror(frame) if d['single'] == 'mirror' and v in ('SW', 'NE') else frame
        except (Trouble, OSError) as e:
            bad += 1
            print('SKIPPED %s: %s' % (f, e))
    src = os.path.join(args.art, 'src')

    def find(name, view):
        """A view from this run, or from an earlier one."""
        p = os.path.join(src, '%s_%s.png' % (name, view))
        return done.get((name, view)) or (Image.open(p).convert('RGBA') if os.path.exists(p) else None)
    for name in sorted({n for n, _ in done}):
        for view, f in views_from_mirror(name, mirror.get(whole[name], {}), find):
            done[(name, view)] = f
    if args.preview:
        if done:
            preview(done, known, args.preview, args.art)
        return bad
    os.makedirs(src, exist_ok=True)
    for (name, view), f in done.items():
        f.save(os.path.join(src, '%s_%s.png' % (name, view)), optimize=True)
    if own_views:
        with open(os.path.join(args.art, 'mirror.json'), 'w') as f:
            f.write('{\n' + ',\n'.join('  %s: %s' % (json.dumps(n), json.dumps(r)) for n, r in sorted(mirror.items()) if r) + '\n}\n')
    path = os.path.join(args.art, 'map.json')
    table = load(path, {'buildings': {}, 'pictures': {}})
    for name in sorted({n for n, _ in done}):
        missing = [v for v in VIEWS if find(name, v) is None]
        if missing:
            print('%s still needs %s; the game keeps its placeholder until then' % (name, ', '.join(missing)))
        elif not args.no_map and whole[name] == name:
            d = known[name]
            if d.get('building') and name not in table['buildings']:
                turn = d.get('turn', 0)
                table['buildings'][name] = {'sprite': name, 'sprite_turn': turn} if turn else name
            for old, scale in d.get('replaces', {}).items():
                table['pictures'].setdefault(old, {'sprite': name, 'scale': scale})
    if not args.no_map:
        with open(path, 'w') as f:
            json.dump(table, f, indent=2)
            f.write('\n')
    if not args.no_atlas:
        make_atlas.build(args.art, args.out)
        if os.path.samefile(args.out, os.path.join(ROOT, 'assets')):
            # The engine keeps its own copy of the atlas, which has to be made again.
            if shutil.which('godot'):
                subprocess.run(['godot', '--headless', '--path', ROOT, '--import'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            else:
                print('now run: godot --headless --path . --import')
    return bad


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('input')
    p.add_argument('--preview')
    p.add_argument('--no-shadow', action='store_true')
    p.add_argument('--no-map', action='store_true')
    p.add_argument('--no-atlas', action='store_true')
    p.add_argument('--art', default=os.path.join(ROOT, 'art'))
    p.add_argument('--out', default=os.path.join(ROOT, 'assets'))
    sys.exit(1 if run(p.parse_args()) else 0)
