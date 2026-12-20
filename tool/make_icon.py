"""Draws the Beat the Scroll launcher icon and writes every size Android and
Google Play need.

The icon is the app's timer dial (see lib/features/focus/timer_dial.dart) with
a stopwatch crown, on ink. Grey rows on the face are a scrolling feed; the
orange wedge of focus time sweeps over them: time beating the scroll.

Run from the repo root:  python3 tool/make_icon.py
Needs Pillow (pip install pillow).
"""

import math
import os
import sys

from PIL import Image, ImageDraw

INK = (26, 26, 26, 255)  # AppColors.ink
PAPER = (255, 255, 255, 255)  # AppColors.sheet
TIME = (240, 90, 26, 255)  # AppColors.time
WHITE = (255, 255, 255, 255)
FEED = (214, 214, 208, 255)  # a shade darker than AppColors.track
CLEAR = (0, 0, 0, 0)

SS = 4  # supersampling, for smooth edges
RES = 'android/app/src/main/res'

# Adaptive icons are drawn on a 108-unit canvas; the launcher may crop
# anything outside a circle of radius 33 around the centre.
CANVAS = 108.0
CX, CY = 54.0, 57.0  # dial centre, a little low to balance the crown
R = 24.0  # dial radius
MINUTES = 25  # wedge size, as in the app's default session


def _draw(size, background, monochrome=False):
    """The icon at [size] px. [background] None leaves it transparent."""
    px = size * SS
    k = px / CANVAS
    img = Image.new('RGBA', (px, px), background or CLEAR)
    d = ImageDraw.Draw(img)

    def box(cx, cy, r):
        return [(cx - r) * k, (cy - r) * k, (cx + r) * k, (cy + r) * k]

    face = WHITE if monochrome else PAPER
    wedge = WHITE if monochrome else TIME
    detail = CLEAR if monochrome else INK

    # Crown: a stem and a wider cap, like a stopwatch.
    stem_w, stem_h = 5.0, 5.5
    cap_w, cap_h = 11.0, 4.0
    top = CY - R
    d.rounded_rectangle(
        [(CX - stem_w / 2) * k, (top - stem_h) * k,
         (CX + stem_w / 2) * k, (top + 1) * k],
        radius=0.8 * k, fill=face)
    d.rounded_rectangle(
        [(CX - cap_w / 2) * k, (top - stem_h - cap_h) * k,
         (CX + cap_w / 2) * k, (top - stem_h + 0.6) * k],
        radius=1.6 * k, fill=face)

    d.ellipse(box(CX, CY, R), fill=face)
    if monochrome:
        # Themed icons are one colour: draw the face as a ring so the wedge
        # still shows inside it.
        d.ellipse(box(CX, CY, R - 3.2), fill=CLEAR)
    else:
        # The feed: rows of posts, alternately long and short, with rounded
        # ends kept inside the face.
        inner = R * 0.78
        for i, dy in enumerate((-12.0, -4.0, 4.0, 12.0)):
            half = math.sqrt(inner ** 2 - dy ** 2)
            x0 = CX - half + 1.5
            x1 = CX + (half - 1.5 if i % 2 == 0 else half * 0.35)
            d.rounded_rectangle(
                [x0 * k, (CY + dy - 2.2) * k, x1 * k, (CY + dy + 2.2) * k],
                radius=2.2 * k, fill=FEED)

    # Wedge of focus time, from 12 o'clock clockwise.
    sweep = 360.0 * MINUTES / 60.0
    wedge_r = R - 6.0 if monochrome else R * 0.88
    d.pieslice(box(CX, CY, wedge_r), start=-90, end=-90 + sweep, fill=wedge)

    if not monochrome:
        d.ellipse(box(CX, CY, 2.6), fill=detail)

    return img.resize((size, size), Image.LANCZOS)


def _circle_mask(img):
    """Legacy launchers show the PNG as is: crop it to a circle."""
    px = img.size[0] * SS
    mask = Image.new('L', (px, px), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, px - 1, px - 1], fill=255)
    mask = mask.resize(img.size, Image.LANCZOS)
    out = Image.new('RGBA', img.size, CLEAR)
    out.paste(img, (0, 0), mask)
    return out


def _zoomed(size, background):
    """Full-bleed artwork for places with no adaptive mask (legacy icons,
    Play Store): the 108 canvas cropped to its middle 72 units, the area a
    launcher would show."""
    big = _draw(round(size * CANVAS / 72), background)
    off = (big.size[0] - size) // 2
    return big.crop((off, off, off + size, off + size))


def main():
    densities = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
    for name, scale in densities.items():
        folder = f'{RES}/mipmap-{name}'
        os.makedirs(folder, exist_ok=True)
        fg = round(108 * scale)
        _draw(fg, None).save(f'{folder}/ic_launcher_foreground.png')
        _draw(fg, None, monochrome=True).save(
            f'{folder}/ic_launcher_monochrome.png')
        legacy = round(48 * scale)
        _circle_mask(_zoomed(legacy, INK)).save(f'{folder}/ic_launcher.png')

    os.makedirs(f'{RES}/mipmap-anydpi-v26', exist_ok=True)
    with open(f'{RES}/mipmap-anydpi-v26/ic_launcher.xml', 'w') as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android='
            '"http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@color/ic_launcher_background"/>\n'
            '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
            '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>\n'
            '</adaptive-icon>\n')
    with open(f'{RES}/values/ic_launcher_background.xml', 'w') as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<resources>\n'
            '    <color name="ic_launcher_background">#1A1A1A</color>\n'
            '</resources>\n')

    # Google Play listing icon: 512 x 512, square; Play rounds the corners.
    os.makedirs('store', exist_ok=True)
    _zoomed(512, INK).convert('RGB').save('store/play-icon-512.png')
    print('Icon written.')


if __name__ == '__main__':
    if len(sys.argv) > 1 and sys.argv[1] == 'preview':
        # python3 tool/make_icon.py preview OUT.png
        bg = Image.new('RGBA', (1400, 520), (236, 236, 232, 255))
        x = 40
        for size, shape in [(432, 'circle'), (432, 'squircle'), (192, 'circle'),
                            (96, 'circle'), (48, 'circle')]:
            full = _zoomed(size, INK)
            m = Image.new('L', (size * SS,) * 2, 0)
            md = ImageDraw.Draw(m)
            if shape == 'circle':
                md.ellipse([0, 0, size * SS - 1, size * SS - 1], fill=255)
            else:
                md.rounded_rectangle([0, 0, size * SS - 1, size * SS - 1],
                                     radius=size * SS * 0.28, fill=255)
            bg.paste(full, (x, 40), m.resize((size, size), Image.LANCZOS))
            x += size + 40
        tint = Image.new('RGBA', (192, 192), (90, 70, 160, 255))
        tint.alpha_composite(_draw(192, None, monochrome=True))
        bg.paste(tint, (40 + 432 + 40 + 432 + 40, 280))
        bg.save(sys.argv[2])
    else:
        main()
