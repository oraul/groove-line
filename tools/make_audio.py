#!/usr/bin/env python3
"""Makes every sound of the game as short WAV files in assets/audio/, then checks them and prints a table.

Instrument samples hold one note each; src/systems/audio/score.gd names the note and the game reaches the
others by changing the playback speed. Everything is synthesised here, nothing is recorded.

Usage: tools/make_audio.py            write and check the files
       tools/make_audio.py NAME ...   write only these, then check all
       tools/make_audio.py --check    only check the files that are there
"""
import os
import struct
import sys

import numpy as np

RATE = 22050
WIND_RATE = 11025
# Rumbles and gusts hold nothing high, so they are kept at the lowest rate a browser accepts.
LOW_RATE = 8000
PEAK = 10 ** (-3 / 20)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(7)


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def time(sec, rate=RATE):
    return np.arange(int(sec * rate)) / rate


def edges(x, fade_in=0.002, fade_out=0.02, rate=RATE):
    """Starts and ends at zero, so nothing clicks."""
    x = x - np.mean(x)
    a, b = max(2, int(fade_in * rate)), max(2, int(fade_out * rate))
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


def sweep(freq, rate=RATE):
    """A sine whose frequency follows the array `freq`."""
    return np.sin(2 * np.pi * np.cumsum(freq) / rate)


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


def xylophone():
    t = time(.42)
    x = partials(t, hz(76), [(1, 1, .1), (3, .3, .04), (6.2, .1, .015)])
    return edges(x + .08 * noise(len(t), 900, 4000) * np.exp(-t / .004), .002, .08)


def harp():
    """Rounder than the plucked guitar: a finger, not a pick, and a long ring."""
    t = time(1.0)
    x = partials(t, hz(72), [(n, 1 / n ** 1.9, .45 / (1 + .5 * (n - 1))) for n in range(1, 9)])
    return edges(x * np.minimum(1, t / .006), .004, .25)


def reed():
    """An accordion: two reeds a hair apart."""
    t = time(.9, WIND_RATE)
    x = np.zeros(len(t))
    for detune in (-.002, .002):
        for n in range(1, 13):
            x += (1 if n % 2 else .6) / n ** .95 * np.sin(2 * np.pi * hz(67) * n * (1 + detune) * t + n)
    return edges(x * np.minimum(1, t / .05), .015, .15, WIND_RATE)


def sax():
    t = time(.9)
    f = hz(67) * (1 - .02 * np.exp(-t / .04)) * (1 + .005 * np.sin(2 * np.pi * 5 * t) * np.clip((t - .25) / .3, 0, 1))
    phase = 2 * np.pi * np.cumsum(f) / RATE
    x = np.zeros_like(t)
    for n in range(1, 14):
        fn = hz(67) * n
        x += (.25 + np.exp(-((fn - 700) / 350) ** 2) + .6 * np.exp(-((fn - 1900) / 500) ** 2)) / n ** .7 * np.sin(n * phase + .5 * n)
    env = np.minimum(1, t / .035) * (.75 + .25 * np.exp(-t / .2))
    return edges((x + .08 * noise(len(t), 1200, 5000)) * env, .008, .16)


def organ():
    """Pipes an octave and a fifth apart, all speaking at once."""
    t = time(1.3, WIND_RATE)
    x = np.zeros(len(t))
    for ratio, level in ((.5, .5), (1, 1), (2, .7), (3, .35), (4, .4), (6, .15), (8, .15)):
        x += level * np.sin(2 * np.pi * hz(60) * ratio * t + ratio)
    x += .05 * noise(len(t), 800, 3000, WIND_RATE) * np.exp(-t / .05)
    return edges(x * np.minimum(1, t / .06), .02, .3, WIND_RATE)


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


def storm():
    """A gust that swells, howls a little and falls off."""
    t = time(2.2, LOW_RATE)
    n = len(t)
    swell = np.sin(np.pi * np.minimum(1, t / 2.2) ** .8) ** 1.5
    howl = 1 + .5 * np.sin(2 * np.pi * 1.7 * t + 1.5 * np.sin(2 * np.pi * .6 * t))
    x = noise(n, 160, 700, LOW_RATE) + .5 * noise(n, 900, 2400, LOW_RATE) * howl
    x += .25 * sweep(330 + 90 * np.sin(2 * np.pi * .7 * t - 1), LOW_RATE) * noise(n, 2, 12, LOW_RATE)
    return edges(x * swell, .1, .3, LOW_RATE)


def thunder():
    t = time(1.9, LOW_RATE)
    n = len(t)
    crack = noise(n, 500, 3000, LOW_RATE) * np.exp(-t / .05)
    roll = noise(n, 70, 260, LOW_RATE) * (np.exp(-t / .5) + .7 * np.exp(-((t - .55) / .16) ** 2) + .4 * np.exp(-((t - 1.0) / .2) ** 2))
    return edges(np.tanh(1.6 * (.8 * crack + 1.2 * roll)), .003, .4, LOW_RATE)


def meteor():
    """Something falls past and hits the ground."""
    t = time(1.25, WIND_RATE)
    n = len(t)
    fall = np.clip(t / .62, 0, 1)
    whoosh = (noise(n, 900, 3500, WIND_RATE) * (1 - fall) + noise(n, 250, 1100, WIND_RATE) * fall) * fall ** 2 * (t < .62)
    whoosh += .3 * sweep(1500 - 1150 * fall, WIND_RATE) * fall ** 2 * (t < .62)
    s = np.maximum(0, t - .62)
    hit = np.sin(2 * np.pi * np.cumsum(48 + 90 * np.exp(-s / .04)) / WIND_RATE) * np.exp(-s / .16) + .6 * noise(n, 120, 900, WIND_RATE) * np.exp(-s / .1)
    return edges(np.tanh(1.3 * (.7 * whoosh + 1.5 * hit * (t >= .62) * np.minimum(1, s / .003))), .02, .15, WIND_RATE)


def radio():
    """Two short tones and the hiss of an open channel."""
    t = time(.5, WIND_RATE)
    n = len(t)
    x = np.zeros(n)
    for start, midi in ((.03, 84), (.14, 79)):
        s = t - start
        x += np.sin(2 * np.pi * hz(midi) * s) * (s > 0) * (s < .09) * np.sin(np.pi * np.clip(s / .09, 0, 1)) ** .5
    hiss = noise(n, 1200, 3600, WIND_RATE) * (.16 + .3 * (t > .25) * np.exp(-np.maximum(0, t - .25) / .06))
    return edges(np.tanh(1.5 * x) + hiss * (t < .46), .005, .05, WIND_RATE)


def discover():
    x = notes(.72, [(0, 79, .6), (.09, 84, .7), (.18, 88, .9)], lambda t, f: mallet(t, f, .15))
    t = time(.72)
    x[:len(t)] += .05 * noise(len(t), 6000, 9500) * np.clip(t / .18, 0, 1) * np.exp(-np.maximum(0, t - .18) / .12)
    return edges(x, .002, .18)


def event():
    """A soft knock, twice."""
    t = time(.3, WIND_RATE)
    x = np.zeros(len(t))
    for start, level in ((0, 1), (.13, .8)):
        s = np.maximum(0, t - start)
        x += level * (np.sin(2 * np.pi * 392 * s) + .5 * np.sin(2 * np.pi * 1010 * s) * np.exp(-s / .01)) * np.exp(-s / .035) * (t >= start)
    return edges(x, .002, .05, WIND_RATE)


def cheer():
    """A few voices calling out together: buzzing sources through two vowel bands."""
    t = time(1.0, WIND_RATE)
    n = len(t)
    x = np.zeros(n)
    for k, (base, at) in enumerate([(210, 0), (262, .05), (320, .03), (175, .08), (390, .11)]):
        s = np.clip(t - at, 0, None)
        f = base * (1 + .28 * np.sin(np.pi * np.clip(s / .75, 0, 1)) + .012 * np.sin(2 * np.pi * (5 + k * .7) * t))
        ph = 2 * np.pi * np.cumsum(f) / WIND_RATE + k
        v = np.zeros(n)
        for h in range(1, 13):
            fh = base * 1.15 * h
            if fh < 4600:
                v += (.12 / h + np.exp(-((fh - 750) / 230) ** 2) + .5 * np.exp(-((fh - 1250) / 260) ** 2)) * np.sin(h * ph)
        x += v * np.minimum(1, s / .06) * np.exp(-np.maximum(0, s - .45) / .16)
    return edges(x + .4 * noise(n, 700, 2600, WIND_RATE) * np.sin(np.pi * t) ** 2, .02, .15, WIND_RATE)


def launch():
    """The rumble of a cabin leaving, rising as it goes."""
    t = time(2.7, LOW_RATE)
    n = len(t)
    k = t / t[-1]
    swell = np.minimum(1, t / .35) * (1 - k) ** .8
    low = noise(n, 60, 240, LOW_RATE) * (1 - .6 * k) + .5 * noise(n, 250, 1300, LOW_RATE) * k
    return edges((low + .3 * sweep(65 + 260 * k ** 2, LOW_RATE) + .15 * sweep(131 + 520 * k ** 2, LOW_RATE)) * swell, .03, .3, LOW_RATE)


# ---------------------------------------------------------------- places

def hum():
    """Machines far off: a chord of C and G with a slow throb, swelling and fading like the wind."""
    t = time(2, LOW_RATE)
    x = np.zeros(len(t))
    for f, level in ((65.5, .5), (98, .6), (131, 1), (131.5, .7), (196, .5), (262, .28), (393, .1)):
        x += level * np.sin(2 * np.pi * f * t + f)
    x = x * (1 + .15 * np.sin(2 * np.pi * 4 * t)) + .5 * noise(len(t), 90, 420, LOW_RATE)
    return x * np.sin(np.pi * t / t[-1])


def clatter():
    """Two rollers of a belt."""
    t = time(.16, WIND_RATE)
    x = np.zeros(len(t))
    for start, level, f in ((0, 1, 1650), (.07, .6, 1380)):
        s = np.maximum(0, t - start)
        x += level * (np.sin(2 * np.pi * f * s) + .6 * noise(len(t), 800, 3600, WIND_RATE)) * np.exp(-s / .012) * (t >= start)
    return edges(x, .002, .03, WIND_RATE)


def canyon():
    """Wind over the mouth of a bottle: narrow bands that wander."""
    t = time(2.4, LOW_RATE)
    n = len(t)
    x = sum(level * noise(n, f * .94, f * 1.06, LOW_RATE) for f, level in ((196, 1), (294, .7), (440, .35)))
    return (x + .15 * noise(n, 200, 900, LOW_RATE)) * np.sin(np.pi * t / t[-1])


def bubble():
    t = time(.2, WIND_RATE)
    return edges(sweep(170 + 420 * (t / .2) ** 2, WIND_RATE) * np.sin(np.pi * np.minimum(1, t / .16)) ** 2 * (t < .16), .006, .03, WIND_RATE)


def ice():
    """Thin ice ringing."""
    t = time(.45)
    return edges(partials(t, 1, [(2093, 1, .16), (3136, .5, .12), (4710, .35, .07), (6272, .2, .05)]) * np.minimum(1, t / .015), .01, .2)


def cricket():
    """A small electronic insect: three quick pulses."""
    t = time(.14, WIND_RATE)
    pulses = np.sin(np.pi * np.clip(t / .045 % 1, 0, 1)) ** 2 * (t < .135)
    return edges(np.sin(2 * np.pi * 4186 * t) * pulses, .003, .01, WIND_RATE)


def block():
    """A soft wooden tick for the smallest machines."""
    t = time(.12, WIND_RATE)
    return edges(partials(t, hz(72), [(1, 1, .028), (2.6, .3, .01)]) + .12 * noise(len(t), 500, 2500, WIND_RATE) * np.exp(-t / .004), .002, .03, WIND_RATE)


# name: (maker, expected pitch in Hz or None)
SOUNDS = {
    "bell": (bell, hz(79)), "cymbal": (cymbal, None), "tom": (tom, hz(48)), "kick": (kick, None),
    "snare": (snare, None), "tambourine": (tambourine, None), "pluck": (pluck, hz(69)), "violin": (violin, hz(76)),
    "brass": (brass, hz(67)), "epiano": (epiano, hz(60)), "synth": (synth, hz(60)),
    "xylophone": (xylophone, hz(76)), "harp": (harp, hz(72)), "reed": (reed, hz(67)), "sax": (sax, hz(67)), "organ": (organ, hz(60)),
    "sfx_place": (place, None), "sfx_build_done": (build_done, None), "sfx_remove": (remove, None), "sfx_tap": (tap, None),
    "sfx_error": (error, None), "sfx_milestone": (milestone, None), "sfx_alert": (alert, None), "sfx_collapse": (collapse, None),
    "sfx_arrive": (arrive, None), "sfx_scan": (scan, hz(86)), "sfx_ship": (ship, None), "wind": (wind, None),
    "sfx_storm": (storm, None), "sfx_thunder": (thunder, None), "sfx_meteor": (meteor, None), "sfx_radio": (radio, None),
    "sfx_discover": (discover, None), "sfx_event": (event, None), "sfx_cheer": (cheer, None), "sfx_launch": (launch, None),
    "hum": (hum, None), "clatter": (clatter, None), "canyon": (canyon, None), "bubble": (bubble, None), "ice": (ice, hz(96)),
    "cricket": (cricket, hz(108)), "block": (block, hz(72)),
}
# Everything not listed here is kept at RATE.
RATES = {
    "wind": WIND_RATE, "sfx_storm": LOW_RATE, "sfx_thunder": LOW_RATE, "sfx_launch": LOW_RATE, "hum": LOW_RATE, "canyon": LOW_RATE,
    "sfx_meteor": WIND_RATE, "sfx_radio": WIND_RATE, "sfx_event": WIND_RATE, "sfx_cheer": WIND_RATE,
    "clatter": WIND_RATE, "cricket": WIND_RATE, "bubble": WIND_RATE, "block": WIND_RATE,
    "reed": WIND_RATE, "organ": WIND_RATE,
}
LIMIT_KB = 1100


def write(name, x):
    rate = RATES.get(name, RATE)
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
    print("total %.0f KB of %d, %d bad" % (total / 1024, LIMIT_KB, bad))
    return bad == 0 and total <= LIMIT_KB * 1024


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    if "--check" not in sys.argv:
        for key, entry in SOUNDS.items():
            if len(sys.argv) == 1 or key in sys.argv:
                write(key, entry[0]())
    sys.exit(0 if check() else 1)
