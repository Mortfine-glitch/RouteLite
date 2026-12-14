"""Hero Book pictures (0.56): Jacob's art (project folder herobook-art/, fitted PNGs) -> WoW textures in
RouteLite/Media/HeroBook/. Small on purpose: the addon zip must stay under Discord's 10 MB.
Covers 128x256, chapter banners 512x128 (the middle strip of the 512x256 picture), BLP2 with DXT1, no mipmaps.
usage: python3 tests/tools/herobookart.py SRC_DIR OUT_DIR"""
import os, struct, sys
import numpy as np
from PIL import Image

def rgb565(c):
    c = c.astype(np.int32)
    return ((c[..., 0] >> 3) << 11) | ((c[..., 1] >> 2) << 5) | (c[..., 2] >> 3)

def from565(v):
    r = ((v >> 11) & 31) * 255 // 31
    g = ((v >> 5) & 63) * 255 // 63
    b = (v & 31) * 255 // 31
    return np.stack([r, g, b], -1).astype(np.float32)

def dxt1(img):
    a = np.asarray(img.convert("RGB"), dtype=np.float32)
    h, w, _ = a.shape
    blocks = a.reshape(h // 4, 4, w // 4, 4, 3).transpose(0, 2, 1, 3, 4).reshape(-1, 16, 3)
    # endpoints: the two pixels furthest apart along the block's main colour axis
    mean = blocks.mean(1, keepdims=True)
    d = blocks - mean
    cov = np.einsum("bni,bnj->bij", d, d)
    axis = np.ones((len(blocks), 3), np.float32)
    for _ in range(8):
        axis = np.einsum("bij,bj->bi", cov, axis)
        axis /= np.maximum(np.linalg.norm(axis, axis=1, keepdims=True), 1e-6)
    proj = np.einsum("bni,bi->bn", d, axis)
    lo = blocks[np.arange(len(blocks)), proj.argmin(1)]
    hi = blocks[np.arange(len(blocks)), proj.argmax(1)]
    c0, c1 = rgb565(hi), rgb565(lo)
    swap = c0 < c1
    c0, c1 = np.where(swap, c1, c0), np.where(swap, c0, c1)
    same = c0 == c1
    c0 = np.where(same & (c0 < 0xFFFF), c0 + 1, c0)       # keep the 4-colour mode (c0 > c1)
    p0, p1 = from565(c0), from565(c1)
    pal = np.stack([p0, p1, (2 * p0 + p1) / 3, (p0 + 2 * p1) / 3], 1)
    dist = ((blocks[:, :, None, :] - pal[:, None, :, :]) ** 2).sum(-1)
    idx = dist.argmin(2).astype(np.uint32)
    bits = np.zeros(len(blocks), np.uint32)
    for i in range(16):
        bits |= idx[:, i] << (2 * i)
    out = bytearray()
    for a0, a1, b in zip(c0.tolist(), c1.tolist(), bits.tolist()):
        out += struct.pack("<HHI", a0, a1, b)
    return bytes(out)

def blp2(img):
    w, h = img.size
    data = dxt1(img)
    head = b"BLP2" + struct.pack("<I", 1) + bytes([2, 0, 0, 0]) + struct.pack("<II", w, h)
    offs = [0] * 16; sizes = [0] * 16
    offs[0] = len(head) + 64 + 64 + 1024
    sizes[0] = len(data)
    return head + struct.pack("<16I", *offs) + struct.pack("<16I", *sizes) + bytes(1024) + data

def fit(im, w, h):
    sw, sh = im.size
    s = max(w / sw, h / sh)
    im = im.resize((max(w, round(sw * s)), max(h, round(sh * s))), Image.LANCZOS)
    x, y = (im.size[0] - w) // 2, (im.size[1] - h) // 2
    return im.crop((x, y, x + w, y + h))

def main(src, out):
    os.makedirs(out, exist_ok=True)
    for f in sorted(os.listdir(src)):
        if not f.endswith(".png") or f == "preview.png":
            continue
        im = Image.open(os.path.join(src, f)).convert("RGB")
        if f.startswith("cover"):
            im = fit(im, 128, 256)
        else:
            im = fit(im, 512, 256).crop((0, 48, 512, 176))
        with open(os.path.join(out, f[:-4] + ".blp"), "wb") as fh:
            fh.write(blp2(im))
        im.save(os.path.join(out, f[:-4] + "_check.png")) if os.environ.get("HB_CHECK") else None

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
