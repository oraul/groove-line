#!/usr/bin/env python3
"""Makes every sound of the game as short WAV files in assets/audio/, then checks them and prints a table.

Instrument samples hold one note each; src/systems/audio/score.gd names the note and the game reaches the
others by changing the playback speed. Everything is synthesised here, nothing is recorded.

Usage: tools/make_audio.py            write and check the files
       tools/make_audio.py --check    only check the files that are there
"""
import os
import struct
import sys

import numpy as np

RATE = 22050
WIND_RATE = 11025
PEAK = 10 ** (-3 / 20)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(7)


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def time(sec, rate=RATE):
    return np.arange(int(sec * rate)) / rate


def edges(x, fade_in=0.002, fade_out=0.02):
    """Starts and ends at zero, so nothing clicks."""
    x = x - np.mean(x)
    a, b = max(2, int(fade_in * RATE)), max(2, int(fade_out * RATE))
    x[:a] *= 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, a))
    x[-b:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, b))
    return x


def noise(n, low, high, rate=RATE):
    """Noise with soft band edges. It is periodic over its length."""
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / rate)
    f[0] = 1e-3
    spec *= 1 / (1 + (low / f) ** 4) / (1 + (f / high) ** 4)
    x = np.fft.irfft(spec, n)
    return x / np.max(np.abs(x))


def sweep(freq):
    """A sine whose frequency follows the array `freq`."""
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE)


def partials(t, f, parts):
    """Sum of decaying sines: (frequency ratio, level, seconds to fall to a third)."""
    x = np.zeros_like(t)
    for ratio, level, decay in parts:
        if f * ratio < RATE * 0.46:
            x += level * np.sin(2 * np.pi * f * ratio * t) * np.exp(-t / decay)
    return x


# ---------------------------------------------------------------- instruments

def bell():
    t = time(1.2)
    return edges(partials(t, hz(79), [(1, 1, .5), (2, .22, .32), (2.756, .34, .2), (5.404, .16, .09), (8.93, .05, .04)]), .002, .15)


def cymbal():
    t = time(.45)
    x = noise(len(t), 4200, 9500) * np.exp(-t / .13)
    x += .12 * partials(t, 1, [(3130, 1, .1), (4370, 1, .12), (5210, 1, .09), (6890, 1, .1)])
    return edges(x, .003, .12)


def tom():
    t = time(.45)
    f = hz(48) * (1 + .35 * np.exp(-t / .018))
    x = sweep(f) * np.exp(-t / .14) + .3 * sweep(f * 1.59) * np.exp(-t / .05) + .22 * sweep(f * 2.3) * np.exp(-t / .035)
    return edges(x + .12 * noise(len(t), 300, 2500) * np.exp(-t / .012), .002, .08)


def kick():
    t = time(.24)
    x = sweep(52 + 130 * np.exp(-t / .025)) * np.exp(-t / .08)
    return edges(x + .14 * noise(len(t), 800, 3000) * np.exp(-t / .006), .002, .05)


def snare():
    t = time(.2)
    return edges(.6 * sweep(185 + 60 * np.exp(-t / .01)) * np.exp(-t / .04) + .8 * noise(len(t), 1200, 6500) * np.exp(-t / .05), .002, .04)


def tambourine():
    t = time(.18)
    shake = np.exp(-t / .03) + .5 * np.exp(-((t - .045) / .012) ** 2)
    x = noise(len(t), 5000, 9500) + .25 * partials(t, 1, [(6100, 1, 1), (7350, 1, 1), (8420, 1, 1)])
    return edges(x * shake, .003, .04)


def pluck():
    t = time(.85)
    parts = []
    for n in range(1, 18):
        level = abs(np.sin(np.pi * n * .19)) / n ** 1.15
        parts.append((n * np.sqrt(1 + .00012 * n * n), level, .42 / (1 + .32 * (n - 1))))
    x = partials(t, hz(69), parts)
    return edges(x + .05 * noise(len(t), 500, 4000) * np.exp(-t / .008), .002, .15)


def violin():
    t = time(1.1)
    f = hz(76) * (1 + .0045 * np.sin(2 * np.pi * 5.6 * t) * np.clip((t - .18) / .3, 0, 1))
    phase = 2 * np.pi * np.cumsum(f) / RATE
    x = np.zeros_like(t)
    for n in range(1, 15):
        fn = hz(76) * n
        body = .5 + np.exp(-((fn - 500) / 260) ** 2) + .7 * np.exp(-((fn - 1500) / 600) ** 2) + .5 * np.exp(-((fn - 2900) / 700) ** 2)
        x += body / n ** 1.25 * np.sin(n * phase + n * n * .7)
    env = np.minimum(1, t / .09) ** 1.3 * (.85 + .15 * np.exp(-t / .3))
    return edges((x + .03 * noise(len(t), 1500, 5000)) * env, .01, .16)


def brass():
    t = time(1.5)
    f = hz(67) * (1 - .012 * np.exp(-t / .03)) * (1 + .002 * np.sin(2 * np.pi * 5 * t) * np.clip((t - .4) / .4, 0, 1))
    phase = 2 * np.pi * np.cumsum(f) / RATE
    # The tone opens up during the attack and then settles: high partials arrive late.
    bright = 2.2 + 3.8 * np.minimum(1, t / .07) * (.55 + .45 * np.exp(-t / .35))
    x = np.zeros_like(t)
    for n in range(1, 16):
        x += np.exp(-(n - 1) / bright) * np.sin(n * phase + .3 * n)
    env = np.minimum(1, t / .045) * (.72 + .28 * np.exp(-t / .3))
    return edges(x * env, .008, .2)


def epiano():
    t = time(.9)
    f = 2 * np.pi * hz(60) * t
    x = np.sin(f + 1.5 * np.exp(-t / .28) * np.sin(f)) * np.exp(-t / .5)
    x += .16 * np.sin(14 * f) * np.exp(-t / .035) + .15 * np.sin(2 * f) * np.exp(-t / .3)
    return edges(x, .003, .18)


def synth():
    t = time(1.0)
    x = np.zeros_like(t)
    cut = 3 + 6 * np.exp(-t / .3)
    for detune in (-.0018, .0018):
        for n in range(1, 24):
            x += np.exp(-(n / cut) ** 2 * .5) / n * np.sin(2 * np.pi * hz(60) * n * (1 + detune) * t + n)
    return edges(x * np.minimum(1, t / .03) * (.75 + .25 * np.exp(-t / .25)), .01, .3)


# ---------------------------------------------------------------- effects

def notes(sec, seq, voice):
    """Lays short notes one after the other: seq holds (start, midi, level)."""
    x = np.zeros(int(sec * RATE))
    for start, midi, level in seq:
        i = int(start * RATE)
        t = np.arange(len(x) - i) / RATE
        x[i:] += level * voice(t, hz(midi)) * np.minimum(1, t / .003)
    return x


def mallet(t, f, ring=.14):
    return partials(t, f, [(1, 1, ring), (2, .12, ring * .6), (3.9, .15, ring * .2)])


def place():
    t = time(.11)
    return edges(sweep(130 + 110 * np.exp(-t / .015)) * np.exp(-t / .03) + .18 * noise(len(t), 400, 2200) * np.exp(-t / .008), .002, .03)


def build_done():
    return edges(notes(.36, [(0, 79, .7), (.09, 84, 1)], lambda t, f: mallet(t, f, .09)), .002, .08)


def remove():
    t = time(.15)
    return edges(sweep(170 + 230 * np.exp(-t / .045)) * np.exp(-t / .05), .003, .04)


def tap():
    t = time(.045)
    return edges(sweep(620 + 260 * np.exp(-t / .006)) * np.exp(-t / .011), .002, .012)


def error():
    return edges(notes(.25, [(0, 57, 1), (.1, 53, 1)], lambda t, f: partials(t, f, [(1, 1, .06), (2, .35, .05), (3, .25, .04)])), .003, .05)


def milestone():
    return edges(notes(.7, [(0, 72, .7), (.09, 76, .7), (.18, 79, .8), (.29, 84, 1)], lambda t, f: mallet(t, f, .2)), .002, .15)


def alert():
    return edges(notes(.36, [(0, 81, 1), (.13, 76, .9)], lambda t, f: partials(t, f, [(1, 1, .08), (2, .25, .05)])), .003, .08)


def collapse():
    t = time(.5)
    x = sweep(150 + 200 * np.exp(-t / .16)) * np.exp(-t / .17)
    thud = np.maximum(0, t - .2)
    return edges(x + 1.1 * np.sin(2 * np.pi * 85 * thud) * np.exp(-thud / .06) * (t > .2), .006, .1)


def arrive():
    return edges(notes(.45, [(0, 67, .8), (.1, 72, .8), (.2, 76, 1)], lambda t, f: mallet(t, f, .1)), .002, .1)


def scan():
    t = time(.48)
    ping = np.zeros_like(t)
    for start, level in ((0, 1), (.15, .38), (.3, .14)):
        s = np.maximum(0, t - start)
        ping += level * np.sin(2 * np.pi * 1175 * s) * np.exp(-s / .045) * np.minimum(1, s / .004)
    return edges(ping, .003, .08)


def ship():
    t = time(.7)
    n = len(t)
    swell = np.sin(np.pi * np.minimum(1, t / .7) ** .7) ** 2
    mix = t / t[-1]
    x = (noise(n, 150, 600) * (1 - mix) + .9 * noise(n, 700, 2600) * mix) * swell
    return edges(x + .35 * sweep(70 + 160 * mix ** 2) * swell, .02, .15)


def wind():
    """A breath of wind that swells and fades. Two of them, half a length apart, always add up to the same
    loudness, so the game can lay them end over end without a seam."""
    t = time(3, WIND_RATE)
    n = len(t)
    x = noise(n, 180, 520, WIND_RATE) + .22 * noise(n, 500, 1300, WIND_RATE)
    return x * np.sin(np.pi * t / t[-1])


# name: (maker, expected pitch in Hz or None)
SOUNDS = {
    "bell": (bell, hz(79)), "cymbal": (cymbal, None), "tom": (tom, hz(48)), "kick": (kick, None),
    "snare": (snare, None), "tambourine": (tambourine, None), "pluck": (pluck, hz(69)), "violin": (violin, hz(76)),
    "brass": (brass, hz(67)), "epiano": (epiano, hz(60)), "synth": (synth, hz(60)),
    "sfx_place": (place, None), "sfx_build_done": (build_done, None), "sfx_remove": (remove, None), "sfx_tap": (tap, None),
    "sfx_error": (error, None), "sfx_milestone": (milestone, None), "sfx_alert": (alert, None), "sfx_collapse": (collapse, None),
    "sfx_arrive": (arrive, None), "sfx_scan": (scan, hz(86)), "sfx_ship": (ship, None), "wind": (wind, None),
}


def write(name, x):
    rate = WIND_RATE if name == "wind" else RATE
    data = np.round(x / np.max(np.abs(x)) * PEAK * 32767).astype("<i2").tobytes()
    chunks = b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, rate, rate * 2, 2, 16)
    chunks += b"data" + struct.pack("<I", len(data)) + data
    with open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.write(b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks)


def read(name):
    raw = open(os.path.join(OUT, name + ".wav"), "rb").read()
    rate = struct.unpack("<I", raw[24:28])[0]
    at = raw.index(b"data", 36)
    return rate, np.frombuffer(raw[at + 8:], "<i2") / 32768, len(raw)


def pitch(x, rate, near):
    """The strongest frequency within a fourth of `near`, by a long padded FFT."""
    n = 1 << 18
    spec = np.abs(np.fft.rfft(x * np.hanning(len(x)), n))
    f = np.fft.rfftfreq(n, 1 / rate)
    band = (f > near * .75) & (f < near * 1.33)
    return f[band][np.argmax(spec[band])]


def check():
    bad = 0
    total = 0
    print("%-15s %6s %6s %7s %7s %7s %7s %9s %9s %6s" % ("name", "sec", "KB", "peak dB", "rms dB", "first", "last", "want Hz", "got Hz", "cents"))
    for name, (_, want) in SOUNDS.items():
        rate, x, size = read(name)
        total += size
        peak = 20 * np.log10(np.max(np.abs(x)))
        rms = 20 * np.log10(np.sqrt(np.mean(x ** 2)))
        ok = abs(peak + 3) < .1 and abs(np.mean(x)) < .01 and abs(x[0]) < .003 and abs(x[-1]) < .003
        tail = ""
        if want:
            got = pitch(x, rate, want)
            cents = 1200 * np.log2(got / want)
            ok = ok and abs(cents) < 15
            tail = "%9.1f %9.1f %6.1f" % (want, got, cents)
        bad += not ok
        print("%-15s %6.2f %6.1f %7.2f %7.1f %7.4f %7.4f %s %s" % (name, len(x) / rate, size / 1024, peak, rms, x[0], x[-1], tail, "" if ok else "  BAD"))
    print("total %.0f KB, %d bad" % (total / 1024, bad))
    return bad == 0


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    if "--check" not in sys.argv:
        for key, entry in SOUNDS.items():
            write(key, entry[0]())
    sys.exit(0 if check() else 1)
