"""Build the 3D board cues. Requires numpy, gst-launch-1.0 and lamemp3enc.

Run after make_sounds.py. The duel approach and impact are separate so that
skipping an animation also skips its impact. No external recordings.
"""
from pathlib import Path
import subprocess
import wave

import numpy as np

RATE = 44100
ROOT = Path(__file__).resolve().parents[2] / 'assets' / 'sounds'
rng = np.random.default_rng(43)


def mix(at, signal, volume):
    start = round(at * RATE)
    dst = track[start:start + len(signal)]
    dst += signal[:len(dst)] * volume


def tone(at, duration, start, end, level, noise=0, decay=0, flutter=0):
    t = np.arange(round(duration * RATE)) / RATE
    phase = 2 * np.pi * np.cumsum(start + (end - start) * t / duration) / RATE
    if noise:
        freq = np.fft.rfftfreq(len(t), 1 / RATE)
        spectrum = np.fft.rfft(rng.normal(size=t.size)) / (1 + (freq / noise) ** 3)
        spectrum *= freq / (freq + 50)
        y = np.fft.irfft(spectrum, n=t.size)
        y = y / (y.std() * 2.7) + .27 * np.sin(phase)
    else:
        y = np.sin(phase) + .18 * np.sin(phase * 2.005)
    if decay:
        env = np.minimum(1, t / .004) * np.exp(-t * decay) * np.minimum(1, (duration - t) / .05)
    else:
        env = np.sin(np.pi * t / duration) ** .8
    if flutter:
        env *= .64 + .36 * np.sin(2 * np.pi * flutter * t)
    mix(at, y * env, level)


def wood(at, name, level):
    with wave.open(str(ROOT / 'wav' / (name + '.wav'))) as src:
        y = np.frombuffer(src.readframes(src.getnframes()), dtype='<i2').astype(float)
    mix(at, y / abs(y).max(), level)


def render(name, duration):
    global track
    track = np.zeros(round(duration * RATE))
    if name in ('march', 'gallop', 'drive', 'take'):
        if name == 'drive':
            tone(0, .38, 85, 155, .31, 690, flutter=28)
            for at in (.02, .10, .18, .26):
                tone(at, .10, 170, 84, .23, 1450, 26)
        elif name == 'gallop':
            for at in (.005, .085, .218, .298):
                tone(at, .14, 195, 73, .45, 1200, 23)
                wood(at, 'move-opponent', .21)
        elif name == 'march':
            for at in (0, .185):
                tone(at, .21, 150, 62, .39, 820, 13)
                tone(at + .02, .14, 840, 510, .09, 3600, 17)
            wood(.185, 'move-self', .34)
        else:
            tone(0, .24, 520, 112, .22, 2100)
            tone(.122, .25, 134, 45, .36, 630, 10)
            wood(.12, 'capture', .52)
    elif name in ('clash', 'impact'):
        tone(0, .43, 100, 35, .5, 630, 10)
        tone(0, .18, 134, 45, .23, decay=19)
        wood(.012, 'capture', .46)
        for i, freq in enumerate((1046, 1568) if name == 'clash' else (587, 880)):
            tone(.18 + i * .094, .35, freq, freq, .085, decay=9)
        wood(.66, 'move-self', .23)
    elif name in ('armor', 'dragon', 'rider', 'elephant'):
        for at in (.035, .375):
            tone(at, .37, 105, 42, .39, 420)
        if name == 'dragon':
            tone(.34, .70, 74, 34, .62, 930, flutter=19)
            tone(.46, .58, 132, 65, .33, 2100)
        elif name == 'elephant':
            tone(.24, .8, 228, 498, .32, 860, flutter=13)
            tone(.42, .62, 470, 592, .12, flutter=9)
        elif name == 'rider':
            tone(.5, .54, 550, 180, .18, 1900)
        else:
            tone(.25, .28, 1420, 1370, .13, decay=15)
            tone(.63, .41, 420, 85, .45, 2350)
    elif name == 'spell':
        tone(.035, .62, 330, 520, .16, 480)
        tone(.69, .33, 670, 145, .24, decay=15)
        tone(.70, .32, 1360, 410, .22, 2500)
    elif name == 'drone':
        tone(0, 1.04, 186, 260, .25, 830, flutter=47)
        tone(.69, .33, 1280, 460, .109)
        for at in (.51, .607):
            tone(at, .09, 880, 900, .1)
    else:
        if name == 'rotor':
            tone(0, 1.04, 87, 65, .44, 370, flutter=14)
            tone(.05, .98, 137, 114, .11, 1070, flutter=28)
        elif name == 'tracks':
            tone(0, 1.04, 52, 102, .34, 400, flutter=29)
            for i in range(9):
                tone(.06 + i * .095, .12, 110, 63, .2, 1250, 28)
        tone(.62, .42, 320, 74, .28, 1100)
    for delay, gain in ((.048, .09), (.091, .06), (.156, .04)):
        n = int(delay * RATE)
        track[n:] += gain * track[:-n]
    track[:] = np.tanh(track * 1.65)
    track[-882:] *= np.linspace(1, 0, 882)
    track *= .85 / abs(track).max()
    wav = ROOT / 'wav' / ('3d-' + name + '.wav')
    with wave.open(str(wav), 'wb') as out:
        out.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        out.writeframes((track * 32767).astype('<i2').tobytes())
    subprocess.run(['gst-launch-1.0', '-q', 'filesrc', 'location=' + str(wav), '!',
                    'wavparse', '!', 'lamemp3enc', 'target=bitrate', 'bitrate=128',
                    'cbr=true', '!', 'filesink', 'location=' + str(ROOT / (wav.stem + '.mp3'))],
                   check=True)


if __name__ == '__main__':
    for cue in ('march', 'drive', 'gallop', 'take'):
        render(cue, .42)
    for cue in ('armor', 'rider', 'spell', 'elephant', 'dragon', 'tracks', 'rotor', 'drone'):
        render(cue, 1.04)
    for cue in ('clash', 'impact'):
        render(cue, .84)
