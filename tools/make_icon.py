# -*- coding: utf-8 -*-
"""Génère l'icône 1024x1024 de l'application (compteur stylisé + « OBD »).
Usage : python tools/make_icon.py
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "OBDClio", "Resources", "Assets.xcassets", "AppIcon.appiconset", "AppIcon.png")

S = 2048  # dessin en 2x puis réduction (anticrénelage)
img = Image.new("RGB", (S, S), (10, 10, 12))
draw = ImageDraw.Draw(img)

# Fond : dégradé radial sombre
for r in range(S, 0, -8):
    t = r / S
    c = int(12 + 30 * (1 - t) ** 1.6)
    draw.ellipse([S / 2 - r, S * 0.45 - r, S / 2 + r, S * 0.45 + r], fill=(c, c, c + 4))

cx, cy, radius = S / 2, S * 0.53, S * 0.36
start_deg, end_deg = 135, 405  # arc de 270°


def arc_points(r, a0, a1, steps=400):
    pts = []
    for i in range(steps + 1):
        a = math.radians(a0 + (a1 - a0) * i / steps)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


# Piste du compteur (arcs pleins, sans artefacts)
track_w = int(S * 0.055)
box = [cx - radius - track_w / 2, cy - radius - track_w / 2, cx + radius + track_w / 2, cy + radius + track_w / 2]
draw.arc(box, start_deg, end_deg, fill=(45, 45, 50), width=track_w)

# Arc actif (dégradé ambre -> orange), par pas de 1° qui se chevauchent
value_deg = start_deg + 270 * 0.72
deg = start_deg
while deg < value_deg:
    t = (deg - start_deg) / (value_deg - start_deg)
    color = (255, int(205 - 120 * t ** 2), int(20 + 10 * t))
    draw.arc(box, deg, min(deg + 1.6, value_deg), fill=color, width=track_w)
    deg += 1

# Zone rouge
inner = track_w * 0.22
red_box = [box[0] + inner, box[1] + inner, box[2] - inner, box[3] - inner]
draw.arc(red_box, start_deg + 270 * 0.84, end_deg, fill=(205, 38, 38), width=int(track_w * 0.56))

# Graduations
for i in range(0, 28):
    a = math.radians(start_deg + 270 * i / 27)
    major = i % 3 == 0
    r1 = radius - track_w * (1.1 if major else 0.9)
    r2 = r1 - S * (0.06 if major else 0.03)
    draw.line([(cx + r1 * math.cos(a), cy + r1 * math.sin(a)), (cx + r2 * math.cos(a), cy + r2 * math.sin(a))],
              fill=(230, 230, 230) if major else (130, 130, 135), width=int(S * (0.012 if major else 0.007)))

# Aiguille
needle_a = math.radians(value_deg)
tip = (cx + (radius - track_w * 1.4) * math.cos(needle_a), cy + (radius - track_w * 1.4) * math.sin(needle_a))
base_w = S * 0.028
perp = needle_a + math.pi / 2
p1 = (cx + base_w * math.cos(perp), cy + base_w * math.sin(perp))
p2 = (cx - base_w * math.cos(perp), cy - base_w * math.sin(perp))
tail = (cx - S * 0.06 * math.cos(needle_a), cy - S * 0.06 * math.sin(needle_a))
draw.polygon([p1, tip, p2, tail], fill=(255, 70, 40))
draw.ellipse([cx - S * 0.05, cy - S * 0.05, cx + S * 0.05, cy + S * 0.05], fill=(235, 235, 235))
draw.ellipse([cx - S * 0.022, cy - S * 0.022, cx + S * 0.022, cy + S * 0.022], fill=(30, 30, 34))

# Texte « OBD »
font = None
for name in ["segoeuib.ttf", "arialbd.ttf", "DejaVuSans-Bold.ttf"]:
    for folder in [r"C:\Windows\Fonts", "/usr/share/fonts/truetype/dejavu", "/Library/Fonts"]:
        path = os.path.join(folder, name)
        if os.path.exists(path):
            font = ImageFont.truetype(path, int(S * 0.17))
            break
    if font:
        break
if font is None:
    font = ImageFont.load_default()
text = "OBD"
bbox = draw.textbbox((0, 0), text, font=font)
tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
draw.text((cx - tw / 2 - bbox[0], S * 0.80 - th / 2 - bbox[1]), text, font=font, fill=(255, 196, 20))

img = img.resize((1024, 1024), Image.LANCZOS)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
img.save(OUT, "PNG")
print("Icône écrite :", OUT)
