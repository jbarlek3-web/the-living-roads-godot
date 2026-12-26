#!/usr/bin/env python3
"""Original procedural PBR-ish textures for The Living Roads (PIL only)."""
import os, random, math
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance

OUT = os.path.expanduser("~/workspace/living-roads/assets/textures")
os.makedirs(OUT, exist_ok=True)
S = 512

def save(name, img):
    img = img.convert("RGB")
    img.save(os.path.join(OUT, name + ".png"))
    # bump: luminance, contrast boosted
    bump = ImageEnhance.Contrast(img.convert("L")).enhance(1.6)
    bump.save(os.path.join(OUT, name + "_bump.png"))
    print(name)

def noise_base(rng, base, var=18, blotch=900):
    img = Image.new("RGB", (S, S), base)
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(blotch):
        x, y = rng.uniform(-20, S), rng.uniform(-20, S)
        r = rng.uniform(4, 42)
        c = tuple(max(0, min(255, base[i] + rng.randint(-var, var))) for i in range(3))
        d.ellipse([x-r, y-r*0.7, x+r, y+r*0.7], fill=c + (rng.randint(18, 55),))
    return img

def speckle(img, rng, n, colors, size=(1, 3), alpha=(60, 160)):
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(n):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(*size)
        d.ellipse([x-r, y-r, x+r, y+r], fill=rng.choice(colors) + (rng.randint(*alpha),))
    return img

def grain(img, rng, n=260, vertical=False, dark=(0,0,0), light=(255,255,255)):
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(n):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        ln = rng.uniform(18, 90)
        c = dark if rng.random() < 0.6 else light
        a = rng.randint(14, 48)
        if vertical:
            d.line([x, y, x+rng.uniform(-3,3), y+ln], fill=c+(a,), width=1)
        else:
            d.line([x, y, x+ln, y+rng.uniform(-3,3)], fill=c+(a,), width=1)
    return img

# wood planks (horizontal)
rng = random.Random(11)
img = noise_base(rng, (128, 92, 58), 16)
d = ImageDraw.Draw(img, "RGBA")
for i in range(6):
    y = i*S//6
    tone = rng.randint(-18, 18)
    d.rectangle([0, y, S, y+S//6], fill=(128+tone, 92+tone*2//3, 58+tone//2, 90))
    d.line([0, y, S, y], fill=(52, 36, 20, 255), width=4)
    d.line([0, y+3, S, y+3], fill=(190, 150, 105, 120), width=2)
    jx = rng.randint(60, 440)
    d.line([jx, y, jx, y+S//6], fill=(52,36,20,220), width=3)
    for _ in range(3):
        kx, ky = rng.uniform(20,S-20), y+rng.uniform(12,S//6-12)
        d.ellipse([kx-6,ky-4,kx+6,ky+4], outline=(70,48,28,180), width=2)
img = grain(img, rng, 420)
save("wood_planks", img)

# log bark / log wall (horizontal logs)
rng = random.Random(22)
img = noise_base(rng, (112, 80, 52), 14)
d = ImageDraw.Draw(img, "RGBA")
for i in range(5):
    y = i*S//5; h = S//5
    for yy in range(h):
        t = yy/h
        shade = int(70 + 95*math.sin(math.pi*t))
        d.line([0, y+yy, S, y+yy], fill=(shade+38, int(shade*0.72)+22, int(shade*0.46)+12, 255))
    d.line([0, y, S, y], fill=(38,26,16,255), width=5)
img = grain(img, rng, 700)
img = speckle(img, rng, 500, [(60,42,26),(170,132,92)], (1,2.5))
save("log_bark", img)

# shingles
rng = random.Random(33)
img = noise_base(rng, (96, 74, 58), 14)
d = ImageDraw.Draw(img, "RGBA")
row_h, col_w = 64, 64
for r in range(9):
    y = r*row_h - 16
    off = (r % 2) * col_w//2
    for c in range(-1, 9):
        x = c*col_w + off
        tone = rng.randint(-22, 22)
        d.rectangle([x+2, y, x+col_w-2, y+row_h+14], fill=(102+tone, 78+tone*2//3, 58+tone//2, 255),
                    outline=(48,36,26,255), width=3)
        d.line([x+2, y+row_h+10, x+col_w-2, y+row_h+10], fill=(40,30,20,255), width=5)
img = grain(img, rng, 500, vertical=True)
save("shingles", img)

# limestone blocks
rng = random.Random(44)
img = noise_base(rng, (196, 182, 152), 12, 1200)
d = ImageDraw.Draw(img, "RGBA")
for r in range(4):
    y = r*128; off = (r % 2)*128
    d.line([0, y, S, y], fill=(138,126,102,255), width=6)
    for c in range(-1, 3):
        x = c*256 + off
        d.line([x, y, x, y+128], fill=(138,126,102,255), width=6)
        tone = rng.randint(-12, 12)
        d.rectangle([x+4, y+4, x+252, y+124], fill=(196+tone,182+tone,152+tone,70))
img = speckle(img, rng, 2600, [(160,146,116),(224,212,184),(140,128,100)], (0.7,2.2))
save("limestone", img)

# plaster
rng = random.Random(55)
img = noise_base(rng, (226, 208, 182), 10, 1500)
img = speckle(img, rng, 1800, [(206,188,160),(240,228,204)], (0.7,2))
d = ImageDraw.Draw(img, "RGBA")
for _ in range(14):  # faint weather streaks
    x = rng.uniform(0, S); d.line([x, rng.uniform(0,200), x+rng.uniform(-6,6), rng.uniform(300,S)],
                                   fill=(180,162,134,36), width=rng.randint(2,6))
save("plaster", img)

# stone wall (irregular)
rng = random.Random(66)
img = Image.new("RGB", (S,S), (92,84,74))
d = ImageDraw.Draw(img, "RGBA")
y = 0
while y < S:
    h = rng.randint(52, 78); x = -rng.randint(0, 60)
    while x < S:
        w = rng.randint(70, 140); tone = rng.randint(-24, 26)
        base = (138+tone, 128+tone, 112+tone)
        d.rounded_rectangle([x+4, y+4, x+w-4, y+h-4], radius=14, fill=base+(255,),
                            outline=(70,64,54,255), width=4)
        d.rounded_rectangle([x+10, y+8, x+w-16, y+h//2], radius=10,
                            fill=(base[0]+22, base[1]+20, base[2]+16, 90))
        x += w
    y += h
img = speckle(img, rng, 2200, [(96,88,76),(176,166,148)], (0.7,2.4))
save("stone_wall", img)

# thatch (vertical strokes)
rng = random.Random(77)
img = noise_base(rng, (168, 138, 84), 16)
d = ImageDraw.Draw(img, "RGBA")
for _ in range(5200):
    x, y = rng.uniform(-5, S), rng.uniform(-30, S)
    ln = rng.uniform(36, 110); tone = rng.randint(-46, 46)
    d.line([x, y, x+rng.uniform(-5,5), y+ln],
           fill=(168+tone, 138+int(tone*0.8), 84+int(tone*0.5), rng.randint(90,200)), width=rng.randint(1,3))
for r in range(4):
    y = r*128+110
    d.line([0,y,S,y], fill=(96,76,44,150), width=7)
save("thatch", img)

# canvas
rng = random.Random(88)
img = noise_base(rng, (222, 206, 178), 8, 700)
d = ImageDraw.Draw(img, "RGBA")
for x in range(0, S, 3):
    d.line([x,0,x,S], fill=(200,184,152,42), width=1)
for y in range(0, S, 3):
    d.line([0,y,S,y], fill=(240,230,208,42), width=1)
for x in (0, 170, 341):
    d.line([x,0,x,S], fill=(168,150,118,200), width=3)
save("canvas", img)

# grass
rng = random.Random(99)
img = noise_base(rng, (96, 128, 62), 20, 1400)
d = ImageDraw.Draw(img, "RGBA")
for _ in range(6500):
    x, y = rng.uniform(0,S), rng.uniform(0,S); tone = rng.randint(-34, 44)
    d.line([x, y, x+rng.uniform(-3,3), y-rng.uniform(5,14)],
           fill=(92+tone//2, 132+tone, 60+tone//3, rng.randint(90,190)), width=1)
img = speckle(img, rng, 500, [(140,150,84),(70,100,48)], (1,3))
save("grass", img)

# dirt / road
rng = random.Random(111)
img = noise_base(rng, (146, 118, 86), 18, 1300)
img = speckle(img, rng, 3400, [(112,90,64),(182,154,116),(96,80,60),(200,180,148)], (0.7,3.2))
d = ImageDraw.Draw(img, "RGBA")
for _ in range(120):
    x,y = rng.uniform(0,S), rng.uniform(0,S); r = rng.uniform(3,9)
    d.ellipse([x-r,y-r*0.7,x+r,y+r*0.7], fill=(158,146,130,200), outline=(104,92,76,200))
save("dirt", img)

# pine foliage
rng = random.Random(122)
img = noise_base(rng, (52, 86, 52), 16, 900)
d = ImageDraw.Draw(img, "RGBA")
for _ in range(7000):
    x, y = rng.uniform(0,S), rng.uniform(0,S); tone = rng.randint(-26, 40)
    ang = rng.uniform(0, math.pi*2); ln = rng.uniform(6,16)
    d.line([x,y,x+math.cos(ang)*ln,y+math.sin(ang)*ln],
           fill=(48+tone//2, 92+tone, 50+tone//2, rng.randint(90,200)), width=1)
save("foliage_pine", img)

# broadleaf foliage
rng = random.Random(133)
img = noise_base(rng, (74, 118, 58), 18, 900)
d = ImageDraw.Draw(img, "RGBA")
for _ in range(2600):
    x, y = rng.uniform(0,S), rng.uniform(0,S); r = rng.uniform(4,10); tone = rng.randint(-28,42)
    d.ellipse([x-r,y-r*0.65,x+r,y+r*0.65], fill=(72+tone//2,122+tone,56+tone//2,rng.randint(110,220)))
save("foliage_broad", img)

# cloth (cloak)
rng = random.Random(144)
img = noise_base(rng, (104, 78, 66), 12, 800)
d = ImageDraw.Draw(img, "RGBA")
for x in range(0, S, 4):
    d.line([x,0,x,S], fill=(84,62,52,50), width=1)
for y in range(0, S, 4):
    d.line([0,y,S,y], fill=(130,102,86,44), width=1)
img = speckle(img, rng, 900, [(80,58,48),(138,110,92)], (0.7,2))
save("cloth", img)

# terracotta roof tile
rng = random.Random(155)
img = noise_base(rng, (164, 96, 66), 14)
d = ImageDraw.Draw(img, "RGBA")
for c in range(8):
    x = c*64
    for xx in range(64):
        t = xx/64; shade = int(40+70*math.sin(math.pi*t))
        d.line([x+xx,0,x+xx,S], fill=(150+shade//2, 84+shade//3, 56+shade//4, 255))
    d.line([x,0,x,S], fill=(96,52,36,255), width=4)
for r in range(4):
    d.line([0,r*128,S,r*128], fill=(110,62,42,190), width=6)
img = speckle(img, rng, 1200, [(130,74,50),(196,128,92)], (0.7,2.4))
save("roof_tile", img)

print("done", len(os.listdir(OUT)), "files in", OUT)
