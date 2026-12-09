"""Regenerate the default mobile icons and iOS launch screen artwork.

Requires Pillow.
"""

import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SCALE = 3


def main():
    image = Image.new('RGB', (1024 * SCALE, 1024 * SCALE), '#FFF9F5')
    draw = ImageDraw.Draw(image)

    def rect(box, radius, fill):
        draw.rounded_rectangle(tuple(round(v * SCALE) for v in box),
                               radius=radius * SCALE, fill=fill)

    def line(points, color, width):
        draw.line([(x * SCALE, y * SCALE) for x, y in points],
                  fill=color, width=width * SCALE, joint='curve')
        r = width * SCALE / 2
        for x, y in (points[0], points[-1]):
            draw.ellipse((x * SCALE-r, y * SCALE-r,
                          x * SCALE+r, y * SCALE+r), fill=color)

    pink = '#F17397'
    # Broad strokes and a single face stay legible at notification sizes.
    line([(428, 326), (352, 238)], pink, 32)
    line([(596, 326), (672, 238)], pink, 32)
    rect((322, 710, 384, 777), 22, pink)
    rect((640, 710, 702, 777), 22, pink)
    rect((204, 310, 820, 744), 120, pink)
    rect((252, 358, 772, 696), 78, '#FFFFFF')
    ink = '#583B47'
    for x in (338, 612):
        line([(x, 481), (x + 74, 481)], ink, 20)
        line([(x, 518), (x + 74, 518)], ink, 20)
    # A small, rounded w mouth echoes the familiar Bangumi TV expression.
    for box in ((452, 507, 512, 563), (512, 507, 572, 563)):
        draw.arc(tuple(v * SCALE for v in box), 0, 180,
                 fill=ink, width=17 * SCALE)
    master = image.resize((1024, 1024), Image.Resampling.LANCZOS)
    master.save(ROOT / 'assets/branding/app_icon_mobile.png')
    assets = ROOT / 'ios/Runner/Assets.xcassets'
    mask = Image.new('L', image.size)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, image.width - 1, image.height - 1), radius=190 * SCALE, fill=255)
    launch_logo = master.copy()
    launch_logo.putalpha(mask.resize(master.size, Image.Resampling.LANCZOS))
    launch_logo.save(assets / 'LaunchLogo.imageset/LaunchLogo.png')
    catalog = assets / 'AppIcon.appiconset'
    manifest = json.loads((catalog / 'Contents.json').read_text())
    for entry in manifest['images']:
        size = round(float(entry['size'].split('x')[0]) *
                     float(entry['scale'].removesuffix('x')))
        master.resize((size, size), Image.Resampling.LANCZOS).save(
            catalog / entry['filename'])

    resources = ROOT / 'android/app/src/main/res'
    for density, size in (
        ('mdpi', 48), ('hdpi', 72), ('xhdpi', 96),
        ('xxhdpi', 144), ('xxxhdpi', 192),
    ):
        launch_logo.resize((size, size), Image.Resampling.LANCZOS).save(
            resources / f'mipmap-{density}/ic_launcher.png')


if __name__ == '__main__':
    main()
