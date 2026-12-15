"""Hero Book pictures (0.56): Jacob's art (project folder herobook-art/, fitted PNGs) -> WoW textures in
RouteLite/Media/HeroBook/. Small on purpose: the addon zip must stay under Discord's 10 MB.
Covers 128x256, chapter banners 512x128 (the middle strip of the 512x256 picture), BLP2 with DXT1, no mipmaps.
Fight pictures (transparent): bosses 128x128, foes 64x64; portraits 64x64, icons 32x32; DXT1 with 1-bit alpha.
Endings and page pictures 256x64 (the zip budget), bosses (Harl, Warden, Calda) 128x128, moments 64x64.
usage: python3 tests/tools/herobookart.py SRC_DIR OUT_DIR   (SRC_DIR = the herobook-art folder, with source/ and v2/)
Books III, IV and the side tales (v2/b3_*, b4_*, side_*) are left out until those books are written."""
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

def dxt1(img, alpha=False):
    rgba = np.asarray(img.convert("RGBA"), dtype=np.float32)
    a = rgba[..., :3]
    h, w, _ = a.shape
    blocks = a.reshape(h // 4, 4, w // 4, 4, 3).transpose(0, 2, 1, 3, 4).reshape(-1, 16, 3)
    clear = (rgba[..., 3].reshape(h // 4, 4, w // 4, 4).transpose(0, 2, 1, 3).reshape(-1, 16) < 128) if alpha else np.zeros(blocks.shape[:2], bool)
    # transparent pixels take no part in the colours of their block
    opaque = ~clear
    cnt = np.maximum(opaque.sum(1, keepdims=True), 1)
    fill = (blocks * opaque[..., None]).sum(1, keepdims=True) / cnt[..., None]
    blocks = np.where(clear[..., None], fill, blocks)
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
    # a block with a see-through pixel uses the 3-colour mode (c0 <= c1): index 3 is transparent
    holes = clear.any(1)
    c0, c1 = np.where(holes, np.minimum(c0, c1), c0), np.where(holes, np.maximum(c0, c1), c1)
    p0, p1 = from565(c0), from565(c1)
    pal4 = np.stack([p0, p1, (2 * p0 + p1) / 3, (p0 + 2 * p1) / 3], 1)
    pal3 = np.stack([p0, p1, (p0 + p1) / 2, np.full_like(p0, 1e9)], 1)
    pal = np.where(holes[:, None, None], pal3, pal4)
    dist = ((blocks[:, :, None, :] - pal[:, None, :, :]) ** 2).sum(-1)
    idx = dist.argmin(2).astype(np.uint32)
    idx = np.where(clear, 3, idx).astype(np.uint32)
    bits = np.zeros(len(blocks), np.uint32)
    for i in range(16):
        bits |= idx[:, i] << (2 * i)
    out = bytearray()
    for a0, a1, b in zip(c0.tolist(), c1.tolist(), bits.tolist()):
        out += struct.pack("<HHI", a0, a1, b)
    return bytes(out)

def blp2(img, alpha=False):
    w, h = img.size
    data = dxt1(img, alpha)
    head = b"BLP2" + struct.pack("<I", 1) + bytes([2, 1 if alpha else 0, 0, 0]) + struct.pack("<II", w, h)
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

# a transparent picture centred on a square, scaled down only when bigger
def square(im, n):
    im = im.convert("RGBA")
    s = min(1.0, n / max(im.size))
    if s < 1:
        im = im.resize((max(1, round(im.size[0] * s)), max(1, round(im.size[1] * s))), Image.LANCZOS)
    out = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    out.paste(im, ((n - im.size[0]) // 2, (n - im.size[1]) // 2), im)
    return out

def jobs(src):
    sdir = os.path.join(src, "source")
    for f in sorted(os.listdir(src)):
        if f.endswith(".png") and f != "preview.png":
            yield f[:-4], os.path.join(src, f)
    for f in sorted(os.listdir(sdir)) if os.path.isdir(sdir) else []:
        name = f[:-4].replace("_original", "")
        if f.startswith(("boss_", "foe_", "icon_", "portrait_")) or (f.startswith("ch_") and not os.path.exists(os.path.join(src, name + ".png"))):
            yield name, os.path.join(sdir, f)
    vdir = os.path.join(src, "v2")
    for f in sorted(os.listdir(vdir)) if os.path.isdir(vdir) else []:
        if f.endswith(".png") and f.startswith(("b1_", "b2_", "end_", "moment_")):
            yield f[:-4], os.path.join(vdir, f)

BOSSES = ("boss_", "b2_foe_magister_calda")

def main(src, out):
    os.makedirs(out, exist_ok=True)
    for name, path in jobs(src):
        im = Image.open(path)
        alpha = False
        if name.startswith("cover"):
            im = fit(im.convert("RGB"), 128, 256)
        elif name.startswith(BOSSES):
            im, alpha = square(im, 128), True
        elif "_foe_" in name or name.startswith("moment_"):
            im, alpha = square(im, 64), True
        elif name.startswith(("end_", "b1_end_", "b1_camp")):
            im = fit(im.convert("RGB"), 256, 128).crop((0, 24, 256, 88))
        elif name.startswith(("foe_", "portrait_")):
            im, alpha = square(im, 64), True
        elif name.startswith("icon_"):
            im, alpha = square(im, 32), True
        else:
            im = fit(im.convert("RGB"), 512, 256).crop((0, 48, 512, 176))
        with open(os.path.join(out, name + ".blp"), "wb") as fh:
            fh.write(blp2(im, alpha))

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
