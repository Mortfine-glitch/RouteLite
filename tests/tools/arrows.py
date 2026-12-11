"""Draws RouteLite's skin arrows (Media/Arrow_<skin>.tga, 128 x 128, pointing up). Original art made for RouteLite.
Usage: python3 arrows.py <RouteLite dir>"""
import sys, os, math
from PIL import Image, ImageDraw

S = 512
def new(): return Image.new("RGBA", (S, S), (0, 0, 0, 0))
def C(h, a=255):
    h = h.lstrip("#"); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)
c = S / 2
def circle(d, r, fill=None, outline=None, width=1):
    d.ellipse([c - r, c - r, c + r, c + r], fill=fill, outline=outline, width=width)
def head(d, tip, base, half, notch, fill, outline=None, width=0):
    # arrowhead pointing up: tip y, base y, half width, notch depth
    pts = [(c, tip), (c + half, base), (c, base - notch), (c - half, base)]
    d.polygon(pts, fill=fill, outline=outline)
    if outline and width: d.line(pts + [pts[0]], fill=outline, width=width, joint="curve")

def forge():
    im = new(); d = ImageDraw.Draw(im)
    circle(d, 236, fill=C("#17130f"), outline=C("#6b5326"), width=14)
    circle(d, 212, outline=C("#c9a24a"), width=6)
    for a in range(0, 360, 90):
        x = c + 224 * math.sin(math.radians(a)); y = c - 224 * math.cos(math.radians(a))
        d.ellipse([x - 12, y - 12, x + 12, y + 12], fill=C("#c9a24a"), outline=C("#3a2c12"), width=3)
    head(d, 70, 400, 120, 70, C("#e8c36a"), C("#3a2c12"), 10)
    d.polygon([(c, 70), (c, 330), (c - 120, 400)], fill=C("#b48a33"))
    return im

def arcane():
    im = new(); d = ImageDraw.Draw(im)
    circle(d, 236, fill=C("#0a101e", 220), outline=C("#3e8f86"), width=6)
    for a in range(0, 360, 12):
        r1, r2 = 196, 214
        x1 = c + r1 * math.sin(math.radians(a)); y1 = c - r1 * math.cos(math.radians(a))
        x2 = c + r2 * math.sin(math.radians(a)); y2 = c - r2 * math.cos(math.radians(a))
        d.line([(x1, y1), (x2, y2)], fill=C("#6fe3d4", 200 if a % 36 == 0 else 110), width=6 if a % 36 == 0 else 3)
    d.arc([c - 180, c - 180, c + 180, c + 180], start=-120, end=-60, fill=C("#6fe3d4"), width=14)
    head(d, 60, 380, 100, 60, C("#6fe3d4"), C("#0a101e"), 6)
    return im

def journal():
    im = new(); d = ImageDraw.Draw(im)
    pts = []
    for i in range(48):
        a = 2 * math.pi * i / 48
        r = 226 + (14 if i % 3 == 0 else 0) - (10 if i % 5 == 0 else 0)
        pts.append((c + r * math.cos(a), c + r * math.sin(a)))
    d.polygon(pts, fill=C("#7a2e1a"), outline=C("#4a1a0d"))
    circle(d, 178, outline=C("#b5553a"), width=8)
    head(d, 90, 390, 100, 64, C("#f1e3c3"), C("#4a1a0d"), 6)
    return im

def ghost():
    im = new(); d = ImageDraw.Draw(im)
    for i, (y, a) in enumerate([(360, 110), (250, 180), (140, 255)]):
        pts = [(c - 150, y + 90), (c, y - 40), (c + 150, y + 90)]
        d.line(pts, fill=C("#000000", min(255, a)), width=70, joint="curve")
        d.line(pts, fill=C("#ffffff", a), width=46, joint="curve")
    return im

def pixel():
    grid = ["......##......", ".....#yy#.....", "....#yyyy#....", "...#yyyyyy#...", "..#yyyyyyyy#..",
            ".#yyyyyyyyyy#.", "#####yyyy#####", "....#yyyy#....", "....#yyyy#....", "....#yyyy#....",
            "....#yyyy#....", "....#yyyy#....", "....######....", ".............."]
    small = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, row in enumerate(grid):
        for x, ch in enumerate(row):
            if ch == "#": small.putpixel((x + 1, y + 1), C("#0b0a18"))
            elif ch == "y": small.putpixel((x + 1, y + 1), C("#ffd23f"))
    return small.resize((S, S), Image.NEAREST)

def banner():
    im = new(); d = ImageDraw.Draw(im)
    d.rectangle([c - 18, 300, c + 18, 500], fill=C("#5a3a1e"), outline=C("#2a0c09"), width=5)
    d.polygon([(c, 20), (c + 80, 190), (c, 320), (c - 80, 190)], fill=C("#d8d2c4"), outline=C("#2a0c09"))
    d.line([(c, 20), (c + 80, 190), (c, 320), (c - 80, 190), (c, 20)], fill=C("#2a0c09"), width=8)
    d.line([(c, 40), (c, 300)], fill=C("#8b8577"), width=6)
    d.polygon([(c - 40, 318), (c + 40, 318), (c + 22, 372), (c - 22, 372)], fill=C("#7d1d17"), outline=C("#2a0c09"))
    d.polygon([(c - 22, 372), (c - 50, 450), (c - 6, 380)], fill=C("#7d1d17"))
    d.polygon([(c + 22, 372), (c + 46, 440), (c + 6, 380)], fill=C("#7d1d17"))
    return im

def scourge():
    im = new(); d = ImageDraw.Draw(im)
    circle(d, 236, fill=C("#16191a"), outline=C("#cfc6b0"), width=10)
    circle(d, 196, outline=C("#a6f04a", 160), width=4)
    for a in range(0, 360, 45):
        r1, r2 = 206, 236
        x1 = c + r1 * math.sin(math.radians(a)); y1 = c - r1 * math.cos(math.radians(a))
        x2 = c + r2 * math.sin(math.radians(a)); y2 = c - r2 * math.cos(math.radians(a))
        d.line([(x1, y1), (x2, y2)], fill=C("#cfc6b0"), width=10)
    head(d, 80, 330, 90, 50, C("#a6f04a"), C("#16191a"), 6)
    d.rectangle([c - 14, 300, c + 14, 420], fill=C("#cfc6b0"))
    return im

def kaldorei():
    im = new(); d = ImageDraw.Draw(im)
    circle(d, 236, fill=C("#161230", 230), outline=C("#b9c4e6"), width=6)
    moon = Image.new("L", (S, S), 0); md = ImageDraw.Draw(moon)
    md.ellipse([c - 150, 70, c + 150, 470], fill=255)
    md.ellipse([c - 150 + 110, 40, c + 150 + 110, 500], fill=0)
    crescent = Image.new("RGBA", (S, S), C("#e8ecff"))
    im.paste(crescent, (0, 0), moon)
    d = ImageDraw.Draw(im)
    d.polygon([(c, 40), (c + 40, 130), (c - 40, 130)], fill=C("#9fd8ff"))
    return im

def goblin():
    im = new(); d = ImageDraw.Draw(im)
    for a in range(0, 360, 30):
        x = c + 216 * math.sin(math.radians(a)); y = c - 216 * math.cos(math.radians(a))
        d.ellipse([x - 30, y - 30, x + 30, y + 30], fill=C("#b9822f"), outline=C("#5b3f1a"), width=4)
    circle(d, 214, fill=C("#b9822f"), outline=C("#5b3f1a"), width=8)
    circle(d, 168, fill=C("#1b1712"), outline=C("#5b3f1a"), width=6)
    d.polygon([(c, 70), (c + 34, c), (c, c + 40), (c - 34, c)], fill=C("#e5533d"), outline=C("#1b1712"))
    d.polygon([(c, c + 40), (c + 24, c), (c, 400), (c - 24, c)], fill=C("#f1e7d6"))
    circle(d, 26, fill=C("#ffcf3f"), outline=C("#1b1712"), width=5)
    return im

ART = {"forge": forge, "arcane": arcane, "journal": journal, "ghost": ghost, "pixel": pixel, "banner": banner,
       "scourge": scourge, "kaldorei": kaldorei, "goblin": goblin}

if __name__ == "__main__":
    out = os.path.join(sys.argv[1], "Media")
    for k, fn in ART.items():
        im = fn().resize((128, 128), Image.LANCZOS if k != "pixel" else Image.NEAREST)
        im.save(os.path.join(out, "Arrow_%s.tga" % k))
        if len(sys.argv) > 2: im.resize((256, 256), Image.NEAREST).save(os.path.join(sys.argv[2], "Arrow_%s.png" % k))
    print("arrows", len(ART))
