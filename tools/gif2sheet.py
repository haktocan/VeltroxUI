"""Convert an animated GIF into a VeltroxUI spritesheet.

Roblox cannot play GIFs, so VeltroxUI animates a spritesheet instead.

    pip install pillow
    python tools/gif2sheet.py my_banner.gif            -> my_banner_sheet.png
    python tools/gif2sheet.py my_banner.gif --max-frames 30 --size 1024

Upload the PNG (Roblox decal or any direct link, e.g. a GitHub raw URL) and use
the printed Animation table in Tab:Banner({ Animation = ... }).
"""
import argparse
import math
import os

from PIL import Image, ImageSequence


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("gif")
    ap.add_argument("--out")
    ap.add_argument("--max-frames", type=int, default=36, help="frames are evenly sampled down to this count")
    ap.add_argument("--size", type=int, default=1024, help="max sheet width/height (Roblox limit is 1024)")
    args = ap.parse_args()

    gif = Image.open(args.gif)
    frames, durations = [], []
    for f in ImageSequence.Iterator(gif):
        frames.append(f.convert("RGBA"))
        durations.append(f.info.get("duration", gif.info.get("duration", 80)) or 80)
    if not frames:
        raise SystemExit("no frames found")

    step = max(1, math.ceil(len(frames) / args.max_frames))
    picked = frames[::step]
    avg_ms = sum(durations) / len(durations) * step
    fps = max(1, round(1000 / avg_ms))

    n = len(picked)
    fw, fh = picked[0].size
    # pick the grid that keeps each frame as large as possible inside size x size
    best = None
    for c in range(1, n + 1):
        r = math.ceil(n / c)
        s = min(1.0, args.size / (c * fw), args.size / (r * fh))
        if best is None or s > best[0] + 1e-9:
            best = (s, c, r)
    scale, cols, rows = best
    cw, ch = max(1, int(fw * scale)), max(1, int(fh * scale))

    sheet = Image.new("RGBA", (cols * cw, rows * ch), (0, 0, 0, 0))
    for i, fr in enumerate(picked):
        sheet.paste(fr.resize((cw, ch), Image.LANCZOS), ((i % cols) * cw, (i // cols) * ch))

    out = args.out or os.path.splitext(args.gif)[0] + "_sheet.png"
    sheet.save(out, optimize=True)
    print(f"saved {out}  ({sheet.size[0]}x{sheet.size[1]}, frame {cw}x{ch})")
    print("Animation = { Sheet = \"<your image id or link>\", "
          f"Columns = {cols}, Rows = {rows}, Count = {n}, FPS = {fps} }}")


if __name__ == "__main__":
    main()
