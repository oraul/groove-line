#!/usr/bin/env python3
"""Packs the Kenney Space Kit isometric sprites into one atlas.

Each source image is a 512x512 frame in which the centre of the tile's ground diamond sits at
(256, 315.5). Sprites are cropped to their pixels and the offset from that anchor is recorded, so
the game can draw any sprite by placing its anchor on a tile centre.

Usage: make_atlas.py <folder with *_NE.png etc.> <out.png> <out.json>
"""
import json, sys, glob, os
from PIL import Image

ANCHOR = (256.0, 315.5)
src, out_png, out_json = sys.argv[1:4]
items = []
for path in sorted(glob.glob(os.path.join(src, '*.png'))):
    name = os.path.basename(path)[:-4]
    if name.rsplit('_', 1)[-1] not in ('NE', 'NW', 'SE', 'SW'):
        continue
    im = Image.open(path).convert('RGBA')
    box = im.getbbox()
    if not box:
        continue
    items.append((name, im.crop(box), box))

W = 2048
items.sort(key=lambda t: -t[1].size[1])
x = y = row = 0
place = {}
for name, im, box in items:
    w, h = im.size
    if x + w + 2 > W:
        x, y, row = 0, y + row + 2, 0
    place[name] = (x, y)
    x += w + 2
    row = max(row, h)
H = y + row
H = 1 << (H - 1).bit_length()
atlas = Image.new('RGBA', (W, H), (0, 0, 0, 0))
meta = {}
for name, im, box in items:
    px, py = place[name]
    atlas.paste(im, (px, py))
    meta[name] = [px, py, im.size[0], im.size[1], round(box[0] - ANCHOR[0], 1), round(box[1] - ANCHOR[1], 1)]
atlas.save(out_png, optimize=True)
json.dump({'size': [W, H], 'sprites': meta}, open(out_json, 'w'), separators=(',', ':'))
print(len(meta), 'sprites', W, 'x', H)
