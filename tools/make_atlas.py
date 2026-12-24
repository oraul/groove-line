#!/usr/bin/env python3
"""Packs all sprites of the game into one atlas (assets/atlas.png and assets/atlas.json).

Each source picture is a 512x512 frame in which the ground centre of the piece sits at (256, 315.5).
Sprites are cropped to their pixels and the offset from that anchor is recorded, so the game can draw any
sprite by placing its anchor on the middle of its footprint.

Usage:
  make_atlas.py                     the placeholder pack (art/placeholder) plus our own pictures (art/src)
  make_atlas.py FOLDER OUT.png OUT.json   only the pictures of one folder, for making a new placeholder pack

Pictures are named NAME_SE.png, NAME_SW.png, NAME_NW.png and NAME_NE.png. One in art/src with the same name
as a placeholder takes its place. art/map.json says which piece of the game uses which of our own names:

  {"buildings": {"smelter": "smelter",
                 "station": {"sprite": "station", "sprite_turn": 1, "sprite_scale": 1.0, "tint": "ffffff"}},
   "pictures": {"rover": {"sprite": "rover_brass", "scale": 0.526}}}

"buildings" changes how a building of src/data/buildings.gd looks. "pictures" swaps a placeholder picture
wherever code draws it by name; its scale is multiplied with the one the code uses. Entries whose four views are
not all there are left out with a message, and the game goes on showing the placeholder.
"""
import glob
import json
import os
import sys

from PIL import Image

ANCHOR = (256.0, 315.5)
VIEWS = ('SE', 'SW', 'NW', 'NE')
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
MOST = 4096     # the largest texture every phone can load


def from_folder(folder):
    """name -> (cropped picture, x offset, y offset)"""
    out = {}
    for path in sorted(glob.glob(os.path.join(folder, '*.png'))):
        name = os.path.basename(path)[:-4]
        if name.rsplit('_', 1)[-1] not in VIEWS:
            continue
        im = Image.open(path).convert('RGBA')
        if im.size != (512, 512):
            sys.exit('%s is %dx%d, not 512x512; run it through tools/import_art.py' % ((path,) + im.size))
        box = im.getbbox()
        if box:
            out[name] = (im.crop(box), round(box[0] - ANCHOR[0], 1), round(box[1] - ANCHOR[1], 1))
    return out


def from_atlas(png, meta):
    """The same, out of an atlas made earlier."""
    sheet = Image.open(png).convert('RGBA')
    with open(meta) as f:
        sprites = json.load(f)['sprites']
    return {n: (sheet.crop((x, y, x + w, y + h)), ox, oy) for n, (x, y, w, h, ox, oy) in sorted(sprites.items())}


def usable_map(folder, names):
    """art/map.json without entries whose pictures are missing."""
    path = os.path.join(folder, 'map.json')
    if not os.path.exists(path):
        return {}
    with open(path) as f:
        data = json.load(f)
    out = {}
    for part in ('buildings', 'pictures'):
        for key, look in data.get(part, {}).items():
            look = {'sprite': look} if isinstance(look, str) else dict(look)
            missing = [v for v in VIEWS if '%s_%s' % (look['sprite'], v) not in names]
            if missing:
                print('map.json: %s keeps its placeholder, %s has no %s' % (key, look['sprite'], ', '.join(missing)))
            else:
                out.setdefault(part, {})[key] = look
    return out


def pack(items, width):
    place = {}
    x = y = row = 0
    for name, (im, _, _) in items:
        w, h = im.size
        if x + w + 2 > width:
            x, y, row = 0, y + row + 2, 0
        place[name] = (x, y)
        x += w + 2
        row = max(row, h)
    return place, 1 << (y + row - 1).bit_length()


def write(sprites, look, out_png, out_json):
    items = sorted(sprites.items(), key=lambda t: -t[1][0].size[1])
    width = 2048
    place, height = pack(items, width)
    if height > MOST:
        width = MOST
        place, height = pack(items, width)
    if height > MOST:
        sys.exit('The pictures need an atlas of %dx%d; phones stop at %d. Remove placeholders nothing uses any more.' % (width, height, MOST))
    atlas = Image.new('RGBA', (width, height), (0, 0, 0, 0))
    meta = {}
    for name, (im, ox, oy) in items:
        atlas.paste(im, place[name])
        meta[name] = [place[name][0], place[name][1], im.size[0], im.size[1], ox, oy]
    atlas.save(out_png, optimize=True)
    data = {'size': [width, height], 'sprites': meta}
    if look:
        data['map'] = look
    with open(out_json, 'w') as f:
        json.dump(data, f, separators=(',', ':'))
    print(len(meta), 'sprites', width, 'x', height)


def build(art=os.path.join(ROOT, 'art'), out=os.path.join(ROOT, 'assets')):
    """Placeholders plus our own pictures, into the game."""
    sprites = from_atlas(os.path.join(art, 'placeholder', 'atlas.png'), os.path.join(art, 'placeholder', 'atlas.json'))
    own = from_folder(os.path.join(art, 'src'))
    sprites.update(own)
    write(sprites, usable_map(art, sprites), os.path.join(out, 'atlas.png'), os.path.join(out, 'atlas.json'))


if __name__ == '__main__':
    if len(sys.argv) == 4:
        write(from_folder(sys.argv[1]), {}, sys.argv[2], sys.argv[3])
    elif len(sys.argv) == 1:
        build()
    else:
        sys.exit(__doc__)
