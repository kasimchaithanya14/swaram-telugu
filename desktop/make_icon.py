"""Generates a crisp multi-size Black & Light Yellow SWARAA .ico file (zero external deps)."""
import math
import os
import struct
import zlib

def make_png(size: int) -> bytes:
    bg = (20, 20, 17, 255)       # Matte obsidian black
    yellow = (245, 197, 24, 255) # Sunlit yellow
    glow = (255, 229, 127, 255)  # Light yellow highlight
    trans = (0, 0, 0, 0)

    cx = (size - 1) / 2.0
    cy = (size - 1) / 2.0
    outer_r = size * 0.47
    border_r = size * 0.42

    # 5 equalizer wave bars centered inside circle
    bars = [
        (-0.22, 0.14),
        (-0.11, 0.27),
        (0.00, 0.34),
        (0.11, 0.23),
        (0.22, 0.12),
    ]
    bar_half_w = 0.036

    rows = []
    for y in range(size):
        row = bytearray([0])  # filter byte 0
        for x in range(size):
            dx = (x - cx) / size
            dy = (y - cy) / size
            dist = math.hypot(x - cx, y - cy)

            if dist > outer_r:
                px = trans
            elif dist > border_r:
                px = yellow
            else:
                in_bar = False
                for bx, bh in bars:
                    if abs(dx - bx) <= bar_half_w and abs(dy) <= bh / 2.0 + 0.02:
                        in_bar = True
                        break
                if in_bar:
                    px = glow if dy < 0 else yellow
                else:
                    px = bg
            row.extend(px)
        rows.append(bytes(row))

    raw = b"".join(rows)

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")


def write_ico(out_path: str, sizes=(256, 128, 64, 48, 32, 16)) -> None:
    pngs = [(s, make_png(s)) for s in sizes]
    header = struct.pack("<HHH", 0, 1, len(pngs))
    entries = []
    offset = 6 + 16 * len(pngs)
    blobs = []
    for s, data in pngs:
        w = 0 if s >= 256 else s
        h = 0 if s >= 256 else s
        entries.append(struct.pack("<BBBBHHII", w, h, 0, 0, 1, 32, len(data), offset))
        blobs.append(data)
        offset += len(data)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "wb") as f:
        f.write(header)
        for e in entries:
            f.write(e)
        for b in blobs:
            f.write(b)


if __name__ == "__main__":
    target = os.path.join(os.path.dirname(os.path.abspath(__file__)), "swaraa.ico")
    write_ico(target)
    print(f"Generated {target} ({os.path.getsize(target)} bytes)")
