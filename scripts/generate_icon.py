#!/usr/bin/env python3
"""Generate OpenCodeMon app icon at all required sizes."""
from PIL import Image, ImageDraw, ImageFont
import os

SIZES = [16, 32, 128, 256, 512]
OUTPUT_DIR = os.path.dirname(os.path.abspath(__file__))

def create_icon(size):
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Scale factors for drawing primitives
    s = size

    # Background: rounded rectangle with gradient-like effect
    # Deep blue-purple gradient
    margin = int(s * 0.04)
    radius = int(s * 0.18)

    # Main background shape
    for i in range(margin, s - margin):
        ratio = (i - margin) / (s - 2 * margin)
        r = int(30 + ratio * 20)
        g = int(40 + ratio * 10)
        b = int(80 + ratio * 40)
        draw.line([(i, margin), (i, s - margin - 1)], fill=(r, g, b, 255))

    # Rounded corners (clip the sharp edges)
    # Top-left
    for x in range(margin, margin + radius):
        for y in range(margin, margin + radius):
            dx = x - (margin + radius - 1)
            dy = y - (margin + radius - 1)
            if dx * dx + dy * dy > radius * radius:
                img.putpixel((x, y), (0, 0, 0, 0))
    # Top-right
    for x in range(s - margin - radius, s - margin):
        for y in range(margin, margin + radius):
            dx = x - (s - margin - radius)
            dy = y - (margin + radius - 1)
            if dx * dx + dy * dy > radius * radius:
                img.putpixel((x, y), (0, 0, 0, 0))
    # Bottom-left
    for x in range(margin, margin + radius):
        for y in range(s - margin - radius, s - margin):
            dx = x - (margin + radius - 1)
            dy = y - (s - margin - radius)
            if dx * dx + dy * dy > radius * radius:
                img.putpixel((x, y), (0, 0, 0, 0))
    # Bottom-right
    for x in range(s - margin - radius, s - margin):
        for y in range(s - margin - radius, s - margin):
            dx = x - (s - margin - radius)
            dy = y - (s - margin - radius)
            if dx * dx + dy * dy > radius * radius:
                img.putpixel((x, y), (0, 0, 0, 0))

    # Draw chart bars (representing usage monitoring)
    bar_width = int(s * 0.12)
    bar_gap = int(s * 0.06)
    bars_start_x = int(s * 0.2)
    bars_bottom = int(s * 0.78)

    # Bar heights (ascending pattern for a chart look)
    bar_heights = [0.3, 0.5, 0.4, 0.7, 0.55, 0.85, 0.65]
    bar_colors = [
        (52, 211, 153, 255),    # green
        (52, 211, 153, 255),    # green
        (250, 204, 21, 255),    # yellow
        (250, 204, 21, 255),    # yellow
        (239, 68, 68, 255),     # red
        (239, 68, 68, 255),     # red
        (52, 211, 153, 255),    # green
    ]

    for i, (height_ratio, color) in enumerate(zip(bar_heights, bar_colors)):
        x = bars_start_x + i * (bar_width + bar_gap)
        bar_h = int(s * height_ratio * 0.4)
        y = bars_bottom - bar_h

        # Draw rounded bar
        bar_radius = min(bar_width // 3, bar_h // 3)
        draw.rounded_rectangle(
            [x, y, x + bar_width, bars_bottom],
            radius=bar_radius,
            fill=color
        )

    # Draw dollar sign overlay (subtle, top-right area)
    if s >= 64:
        dollar_size = int(s * 0.22)
        dollar_x = int(s * 0.62)
        dollar_y = int(s * 0.18)

        # Semi-transparent circle behind dollar sign
        draw.ellipse(
            [dollar_x, dollar_y, dollar_x + dollar_size, dollar_y + dollar_size],
            fill=(255, 255, 255, 60)
        )

        # Dollar sign text
        font_size = int(s * 0.18)
        try:
            font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", font_size)
        except:
            font = ImageFont.load_default()

        draw.text(
            (dollar_x + int(dollar_size * 0.2), dollar_y - int(dollar_size * 0.05)),
            '$',
            fill=(255, 255, 255, 200),
            font=font
        )

    return img


def main():
    for size in SIZES:
        icon = create_icon(size)
        filename = f'icon_{size}x{size}.png'
        filepath = os.path.join(OUTPUT_DIR, filename)
        icon.save(filepath, 'PNG')
        print(f'Created {filename}')

        # Also create 2x version
        icon_2x = icon.resize((size * 2, size * 2), Image.LANCZOS)
        filename_2x = f'icon_{size}x{size}@2x.png'
        filepath_2x = os.path.join(OUTPUT_DIR, filename_2x)
        icon_2x.save(filepath_2x, 'PNG')
        print(f'Created {filename_2x}')

    # Create icon.icns for macOS
    # Collect all PNGs
    png_files = []
    for size in SIZES:
        for scale in ['1x', '2x']:
            suffix = '@2x' if scale == '2x' else ''
            fname = f'icon_{size}x{size}{suffix}.png'
            png_files.append((fname, size, scale))

    print('\nDone! PNG files created in:', OUTPUT_DIR)


if __name__ == '__main__':
    main()
