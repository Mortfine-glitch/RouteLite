"""Draws the small skin pictures (white, tinted in game): progress rings, moon phases and quest markers.
Media/Ring_0..8.tga, Moon_full/half/empty.tga, Marker_<shape>.tga. Original art made for RouteLite.
Usage: python3 skinart.py <RouteLite dir>"""
import sys, os, math
from PIL import Image, ImageDraw
S = 256
W = (255, 255, 255, 255)
def save(im, out, name, size=32): im.resize((size, size), Image.LANCZOS).save(os.path.join(out, name + ".tga"))

def ring(k):
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.ellipse([24, 24, S - 24, S - 24], outline=(255, 255, 255, 70), width=34)
    if k > 0:
        d.arc([24, 24, S - 24, S - 24], start=-90, end=-90 + 360 * k / 8, fill=W, width=34)
    return im

def moon(kind):
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    if kind == "empty": d.ellipse([28, 28, S - 28, S - 28], outline=(255, 255, 255, 160), width=14)
    else:
        d.ellipse([28, 28, S - 28, S - 28], fill=W)
        if kind == "half":
            m = Image.new("L", (S, S), 0); ImageDraw.Draw(m).ellipse([28 + 90, 20, S - 28 + 90, S - 20], fill=255)
            im.paste((0, 0, 0, 0), (0, 0), m)
    return im

def marker(shape):
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); c = S / 2
    if shape == "diamond": d.polygon([(c, 20), (S - 20, c), (c, S - 20), (20, c)], fill=W)
    elif shape == "star":
        pts = []
        for i in range(10):
            r = 112 if i % 2 == 0 else 46; a = -math.pi / 2 + i * math.pi / 5
            pts.append((c + r * math.cos(a), c + r * math.sin(a)))
        d.polygon(pts, fill=W)
    elif shape == "leaf":
        d.polygon([(c, 14)] + [(c + 70 * math.sin(math.pi * t / 20), 14 + 228 * t / 20) for t in range(21)] +
                  [(c - 70 * math.sin(math.pi * t / 20), 14 + 228 * t / 20) for t in range(20, -1, -1)], fill=W)
        d.line([(c, 40), (c, 230)], fill=(0, 0, 0, 0), width=10)
    elif shape == "skull":
        d.ellipse([40, 20, S - 40, 190], fill=W)
        d.rectangle([80, 150, S - 80, 236], fill=W)
        d.ellipse([78, 88, 120, 136], fill=(0, 0, 0, 0)); d.ellipse([S - 120, 88, S - 78, 136], fill=(0, 0, 0, 0))
        for x in (98, 128, 158): d.line([(x, 196), (x, 236)], fill=(0, 0, 0, 0), width=10)
    return im

if __name__ == "__main__":
    out = os.path.join(sys.argv[1], "Media")
    for k in range(9): save(ring(k), out, "Ring_%d" % k)
    for m in ("full", "half", "empty"): save(moon(m), out, "Moon_" + m)
    for s in ("diamond", "star", "leaf", "skull"): save(marker(s), out, "Marker_" + s)
    print("skin art done")
