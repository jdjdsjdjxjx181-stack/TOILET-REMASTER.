#!/usr/bin/env python3
"""Generate original high-resolution map plates and game audio for TOILET REMASTER.
This tool is run by CI before Godot imports the project.
"""
from pathlib import Path
import math, random, wave, subprocess
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
MAP_DIR = ROOT / "assets" / "maps"
AUDIO_DIR = ROOT / "assets" / "audio"
MAP_DIR.mkdir(parents=True, exist_ok=True)
AUDIO_DIR.mkdir(parents=True, exist_ok=True)
W, H = 2176, 1000
SR = 44100
random.seed(20261225)
rng = np.random.default_rng(20261225)


def gradient(top, bottom, seed):
    local = np.random.default_rng(seed)
    y = np.linspace(0.0, 1.0, H, dtype=np.float32)[:, None, None]
    a = np.array(top, dtype=np.float32)[None, None, :]
    b = np.array(bottom, dtype=np.float32)[None, None, :]
    rgb = a * (1.0 - y) + b * y
    rgb = np.repeat(rgb, W, axis=1)
    noise = local.normal(0.0, 3.4, (H, W, 1)).astype(np.float32)
    return Image.fromarray(np.clip(rgb + noise, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def make_city():
    im = gradient((8, 17, 43), (18, 35, 67), 10)
    d = ImageDraw.Draw(im, "RGBA")
    # distant skyline and layered facades
    for i in range(43):
        x = i * 53 + random.randint(-18, 19)
        h = random.randint(150, 450)
        w = random.randint(34, 76)
        y = 520 - h
        base = random.choice([(12, 27, 56), (17, 37, 70), (22, 38, 67), (26, 42, 78)])
        d.polygon([(x, y), (x + 15, y - 16), (x + w + 15, y - 16), (x + w, y)], fill=tuple(min(255, c + 22) for c in base) + (255,))
        d.rectangle((x, y, x + w, 810), fill=base + (255,), outline=(43, 82, 122, 220), width=3)
        for wy in range(y + 20, 800, 34):
            for wx in range(x + 8, x + w - 5, 23):
                color = (42, 175, 232, 175) if (wx + wy + i) % 3 else (221, 153, 74, 175)
                d.rounded_rectangle((wx, wy, wx + 11, wy + 18), radius=2, fill=color)
    # central open plaza with tile seams, perimeter clutter only
    d.polygon([(0, 485), (480, 410), (1080, 425), (1640, 410), (W, 505), (W, H), (0, H)], fill=(12, 28, 51, 135))
    for y in range(510, H, 64):
        d.line((0, y, W, y), fill=(71, 108, 139, 55), width=2)
    for x in range(0, W, 92):
        d.line((x, 440, x, H), fill=(66, 104, 139, 42), width=2)
    for i in range(42):
        side = i % 2
        x = random.randint(12, 355) if side == 0 else random.randint(W - 370, W - 25)
        y = random.randint(485, 880)
        ww = random.randint(48, 135)
        hh = random.randint(35, 95)
        d.rectangle((x, y, x + ww, y + hh), fill=(13, 27, 47, 235), outline=(56, 106, 146, 205), width=3)
        d.line((x + 7, y + 13, x + ww - 7, y + 13), fill=(33, 187, 240, 150), width=4)
        d.rectangle((x + 11, y + 25, x + ww - 11, y + hh - 8), fill=(5, 15, 30, 180))
    for i in range(76):
        x = random.randint(20, W - 20)
        y = random.randint(90, 960)
        color = (37, 185, 252, 170) if i % 2 else (168, 71, 244, 155)
        d.line((x, y, x, y + random.randint(14, 42)), fill=color, width=3)
        d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=(223, 250, 255, 195))
    im = im.filter(ImageFilter.GaussianBlur(0.25))
    im.save(MAP_DIR / "city_arena.png", optimize=True, compress_level=7)


def make_desert():
    im = gradient((177, 115, 64), (83, 49, 37), 20)
    d = ImageDraw.Draw(im, "RGBA")
    for i in range(10):
        y = 125 + i * 87
        shift = random.randint(-60, 60)
        col = (211 - i * 9, 146 - i * 7, 81 - i * 3, 155)
        pts = [(0, y + shift), (340, y - 70 + shift), (720, y + 12 + shift), (1130, y - 55 + shift), (1540, y + 20 + shift), (1900, y - 60 + shift), (W, y + shift), (W, H), (0, H)]
        d.polygon(pts, fill=col)
        d.line(pts[:7], fill=(255, 207, 142, 135), width=4)
    for side in (0, 1):
        for i in range(18):
            x = random.randint(0, 360) if side == 0 else random.randint(W - 360, W - 45)
            y = random.randint(230, 930)
            rw, rh = random.randint(48, 135), random.randint(54, 180)
            d.polygon([(x, y + rh), (x + 4, y + rh // 3), (x + rw // 3, y), (x + rw, y + rh // 4), (x + rw, y + rh)], fill=(105, 61, 46, 238), outline=(230, 163, 101, 190))
            d.line((x + rw // 3, y + 12, x + rw // 2, y + rh // 2), fill=(250, 193, 128, 120), width=4)
    # ruins and broken walls near edges
    for i in range(22):
        x = random.randint(45, W - 170)
        y = random.randint(180, 900)
        ww, hh = random.randint(55, 130), random.randint(34, 78)
        d.polygon([(x, y), (x + 18, y - 14), (x + ww + 18, y - 14), (x + ww, y)], fill=(160, 105, 68, 220))
        d.rectangle((x, y, x + ww, y + hh), fill=(94, 63, 48, 220), outline=(227, 162, 107, 195), width=3)
        d.rectangle((x + 12, y + 12, x + ww - 12, y + hh - 8), fill=(42, 43, 48, 145))
    # cactus silhouettes and rock clusters
    for i in range(24):
        x, y = random.randint(30, W - 30), random.randint(120, 940)
        d.rounded_rectangle((x - 9, y - 44, x + 9, y + 28), radius=8, fill=(37, 104, 67, 245), outline=(117, 174, 103, 210), width=2)
        d.rounded_rectangle((x - 29, y - 10, x - 10, y + 9), radius=7, fill=(38, 105, 66, 245))
        d.rounded_rectangle((x + 10, y - 29, x + 28, y - 9), radius=7, fill=(38, 105, 66, 245))
    for i in range(220):
        x, y = random.randint(0, W), random.randint(100, H)
        d.line((x, y, x + random.randint(16, 80), y - 2), fill=(255, 224, 172, random.randint(20, 75)), width=2)
    im = im.filter(ImageFilter.GaussianBlur(0.18))
    im.save(MAP_DIR / "desert_arena.png", optimize=True, compress_level=7)


def make_orbital():
    im = gradient((5, 10, 31), (13, 29, 55), 30)
    d = ImageDraw.Draw(im, "RGBA")
    for i in range(2600):
        x, y = random.randint(0, W), random.randint(0, H)
        r = random.choice((1, 1, 1, 2, 3))
        col = (114, 191, 246, random.randint(40, 175)) if i % 3 else (185, 119, 252, random.randint(35, 150))
        d.ellipse((x - r, y - r, x + r, y + r), fill=col)
    d.ellipse((1530, -180, 2300, 600), fill=(36, 81, 137, 65), outline=(66, 145, 209, 120), width=9)
    d.ellipse((1600, -110, 2240, 520), outline=(125, 179, 236, 78), width=18)
    for y in range(65, H, 126):
        for x in range(0, W, 174):
            skew = 22
            d.polygon([(x, y), (x + skew, y - 13), (x + 158 + skew, y - 13), (x + 158, y + 94)], fill=(17, 38, 64, 225), outline=(66, 113, 150, 185))
            d.line((x + 10, y + 13, x + 143, y + 13), fill=(89, 153, 190, 100), width=2)
            d.line((x + 12, y + 77, x + 144, y + 77), fill=(2, 10, 25, 155), width=5)
            if (x + y) // 10 % 3 == 0:
                d.rounded_rectangle((x + 25, y + 28, x + 64, y + 47), radius=5, fill=(31, 188, 237, 150))
                d.rounded_rectangle((x + 85, y + 28, x + 134, y + 47), radius=5, fill=(132, 71, 225, 125))
    for side in (0, 1):
        y0 = 55 if side == 0 else 825
        for i in range(8):
            x = i * 282 + random.randint(-15, 15)
            y = y0 + random.randint(-20, 20)
            ww, hh = random.randint(120, 210), random.randint(65, 120)
            d.polygon([(x, y), (x + 22, y - 22), (x + ww + 22, y - 22), (x + ww, y)], fill=(45, 70, 99, 245), outline=(130, 176, 208, 220))
            d.rectangle((x, y, x + ww, y + hh), fill=(19, 37, 62, 245), outline=(86, 132, 170, 205), width=4)
            for k in range(3):
                d.rectangle((x + 18 + k * 42, y + 23, x + 42 + k * 42, y + 52), fill=(39, 183, 226, 160))
    for i in range(45):
        x, y = random.randint(0, W), random.choice((random.randint(30, 230), random.randint(770, 970)))
        d.line((x, y, x, y + 36), fill=(62, 214, 255, 160), width=4)
        d.ellipse((x - 6, y - 6, x + 6, y + 6), fill=(208, 250, 255, 220))
    im = im.filter(ImageFilter.GaussianBlur(0.15))
    im.save(MAP_DIR / "orbital_arena.png", optimize=True, compress_level=7)


def music_track(name, duration, chords, bpm, seed):
    n = int(SR * duration)
    t = np.arange(n, dtype=np.float32) / SR
    mix = np.zeros(n, dtype=np.float32)
    segment_len = duration / len(chords)
    beat = 60.0 / bpm
    for section, notes in enumerate(chords):
        start = int(section * segment_len * SR)
        end = int((section + 1) * segment_len * SR)
        tt = t[start:end] - (start / SR)
        local = np.zeros(end - start, dtype=np.float32)
        for j, freq in enumerate(notes):
            local += (0.22 / (j + 1)) * np.sin(2 * np.pi * freq * tt + 0.17 * j)
            local += (0.07 / (j + 1)) * np.sin(2 * np.pi * freq * 2.01 * tt + 0.31 * j)
        pulse = 0.84 + 0.16 * np.sin(2 * np.pi * tt / beat)
        arp_gate = (np.sin(2 * np.pi * tt / (beat / 2)) > 0).astype(np.float32)
        arp = 0.11 * np.sin(2 * np.pi * notes[0] * 2.0 * tt) * arp_gate
        mix[start:end] += (local * pulse + arp)
    fade = int(SR * 2.0)
    mix[:fade] *= np.linspace(0, 1, fade, dtype=np.float32)
    mix[-fade:] *= np.linspace(1, 0, fade, dtype=np.float32)
    peak = max(float(np.max(np.abs(mix))), 0.001)
    mix = (mix / peak * 0.28).astype(np.float32)
    stereo = np.stack((mix, mix * 0.93), axis=1)
    wav_path = AUDIO_DIR / (name + ".wav")
    with wave.open(str(wav_path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes((stereo * 32767).astype("<i2").tobytes())
    ogg_path = AUDIO_DIR / (name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav_path), "-c:a", "libvorbis", "-b:a", "256k", "-map_metadata", "-1", str(ogg_path)], check=True)
    wav_path.unlink()


def fx(name, duration, mode):
    n = int(SR * duration)
    t = np.arange(n, dtype=np.float32) / SR
    local_rng = np.random.default_rng(abs(hash(name)) % (2**32))
    if mode == "click":
        sig = np.sin(2 * np.pi * (700 - 380 * t / duration) * t) * np.exp(-t * 29)
    elif mode == "upgrade":
        sig = np.sin(2 * np.pi * (380 + 900 * t / duration) * t) * np.exp(-t * 6)
        sig += 0.4 * np.sin(2 * np.pi * (760 + 1150 * t / duration) * t) * np.exp(-t * 8)
    elif mode == "spawn":
        sig = np.sin(2 * np.pi * (220 + 160 * t / duration) * t) * np.exp(-t * 4)
        sig += 0.06 * local_rng.normal(size=n) * np.exp(-t * 7)
    elif mode == "stun":
        sig = np.sin(2 * np.pi * (900 - 500 * t / duration) * t) * np.exp(-t * 5)
    elif mode == "boss":
        sig = np.sin(2 * np.pi * (70 + 15 * np.sin(t * 7)) * t) * np.exp(-t * 1.7)
        sig += 0.18 * local_rng.normal(size=n) * np.exp(-t * 2)
    else:
        sig = np.sin(2 * np.pi * 880 * t) * np.exp(-t * 8)
        sig += 0.4 * np.sin(2 * np.pi * 1320 * t) * np.exp(-np.maximum(t - 0.07, 0) * 10)
    fade = max(1, int(SR * 0.025))
    sig[:fade] *= np.linspace(0, 1, fade)
    sig[-fade:] *= np.linspace(1, 0, fade)
    wav_path = AUDIO_DIR / (name + ".wav")
    with wave.open(str(wav_path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes((np.clip(sig * 0.55, -0.9, 0.9) * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav_path), "-c:a", "libvorbis", "-b:a", "96k", "-map_metadata", "-1", str(AUDIO_DIR / (name + ".ogg"))], check=True)
    wav_path.unlink()


def main():
    make_city()
    make_desert()
    make_orbital()
    music_track("city_synthwave", 180, [[110,164.81,220],[98,146.83,196],[130.81,164.81,196],[87.31,130.81,174.61]], 96, 1)
    music_track("desert_pulse", 180, [[92.5,138.59,185],[82.41,123.47,164.81],[110,146.83,185],[98,130.81,164.81]], 104, 2)
    music_track("orbital_ambient", 180, [[65.41,98,130.81],[73.42,110,146.83],[87.31,130.81,174.61],[69.30,103.83,138.59]], 82, 3)
    music_track("boss_theme", 180, [[55,82.41,110],[61.74,92.5,123.47],[73.42,110,146.83],[55,82.41,110]], 112, 4)
    music_track("boss_theme_2", 180, [[65.41,98,130.81],[73.42,110,146.83],[82.41,123.47,164.81],[55,82.41,110]], 124, 5)
    music_track("boss_theme_3", 180, [[49,73.42,98],[58.27,87.31,116.54],[65.41,98,130.81],[43.65,65.41,87.31]], 136, 6)
    for args in [("ui_click",0.13,"click"),("unit_upgrade",0.7,"upgrade"),("enemy_spawn",0.32,"spawn"),("enemy_stun",0.4,"stun"),("boss_entrance",1.8,"boss"),("credit_pickup",0.42,"coin"),("wave_clear",1.0,"upgrade"),("base_alert",1.1,"boss")]:
        fx(*args)
    files = [p for p in (ROOT / "assets").rglob("*") if p.is_file()]
    total = sum(p.stat().st_size for p in files)
    print("Generated %d assets (%.2f MB)" % (len(files), total / (1024*1024)))


if __name__ == "__main__":
    main()
