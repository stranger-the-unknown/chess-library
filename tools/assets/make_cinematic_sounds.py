"""Synthesize dry mono cues for the 3D board. Requires numpy and ffmpeg.

Run after make_sounds.py. Movement fits one step, the approach ends before
the 1.056 s contact frame. The contact cue is also usable on its own.
"""
from pathlib import Path
import subprocess
import wave

import numpy as np

RATE = 44100
ROOT = Path(__file__).resolve().parents[2] / 'assets' / 'sounds'
PAWNS = ('boots', 'steel', 'sand', 'leaves')
SOFT = PAWNS + ('cloak', 'elf')
WALKS = SOFT + ('march', 'tread', 'hover', 'robe')
STEPS = WALKS + ('wings', 'glide', 'roll', 'drive', 'tank', 'gallop')
APPROACH = ('armor', 'guard', 'scout', 'infantry', 'rider', 'spell', 'elephant',
            'dragon', 'tracks', 'rotor', 'drone', 'bow', 'charge', 'volley', 'cannon')
CONTACT = ('take', 'clash', 'impact', 'check')


class Cue:
    def __init__(self, name, duration):
        self.samples = np.zeros(round(duration * RATE))
        self.rng = np.random.default_rng(list(name.encode()))

    def mix(self, at, y, level):
        start = round(at * RATE)
        dst = self.samples[start:start + len(y)]
        dst += y[:len(dst)] * level

    def sound(self, at, duration, freq, level, *, end=None, band=None,
              decay=0, pulse=0):
        t = np.arange(round(duration * RATE)) / RATE
        if band:
            f = np.fft.rfftfreq(len(t), 1 / RATE)
            spectrum = np.fft.rfft(self.rng.normal(size=t.size))
            spectrum *= np.exp(-.5 * ((f - freq) / band)**2) * f / (f + 150)
            y = np.fft.irfft(spectrum, n=t.size)
            y /= y.std() * 2.8
        else:
            phase = freq * t + .5 * ((end or freq) - freq) * t**2 / duration
            y = np.sin(2 * np.pi * phase)
        if decay:
            env = np.minimum(1, t / .002) * np.exp(-decay*t)
            env *= np.minimum(1, (duration - t) / .025)
        else:
            env = np.sin(np.pi * t / duration)**1.3
        if pulse:
            env *= .68 + .32 * np.sin(2 * np.pi * pulse * t)
        self.mix(at, y * env, level)

    def knock(self, at, freq, level):
        self.sound(at, .13, freq, level, end=freq*.72, decay=32)
        self.sound(at, .08, freq*2.45, level*.48, decay=54)
        self.sound(at, .07, 1450, level*.8, band=850, decay=63)

    def walk(self, name):
        s = self.sound
        if name == 'boots':
            # Two tight heel strikes. Stagger the ranks, then let the
            # soles slap together. Keep the gap between the two beats dry.
            for beat, gain in [(.003, 1), (.239, .95)]:
                for j in range(10):
                    at = beat + self.rng.uniform(0, .019)
                    g = self.rng.uniform(.68, 1.1) * gain
                    s(at, .095, 156+5*j, .34*g, band=95, decay=30)
                    s(at, .058, 780, .24*g, band=520, decay=48)
                    s(at+.031, .074, 475, .31*g, band=195, decay=39)
                    s(at+.032, .068, 2230, .31*g, band=1510, decay=58)
                    s(at+.041, .098, 1560, .055*g, band=1150, decay=19)
                s(beat+.008, .122, 130, .51*gain, end=68, decay=22)
                s(beat+.039, .095, 310, .32*gain, end=160, decay=42)
                s(beat+.073, .073, 1200, .18*gain, band=980, decay=35)
            return
        if name == 'hover':
            s(.01, .36, 324, .33, band=114, pulse=36)
            s(.02, .33, 1410, .052, band=445, pulse=36)
            s(.03, .32, 510, .09, band=155)
            return
        if name == 'robe':
            s(.005, .33, 490, .31, band=210)
            s(.075, .246, 1260, .065, band=430)
            s(.18, .16, 267, .11, end=199)
            return
        if name == 'cloak':
            s(.014, .34, 342, .28, band=127)
            s(.046, .18, 970, .084, band=410)
            s(.146, .176, 1460, .048, band=480)
            s(.17, .187, 236, .13, band=69)
            return
        # Step spacing, body resonance, and the soft texture of the surface.
        gap, body, texture, width = {
            'steel': (.198, 248, 473, 147),
            'sand': (.208, 209, 375, 152),
            'leaves': (.187, 261, 558, 181),
            'march': (.185, 206, 405, 149),
            'tread': (.213, 166, 308, 106),
            'elf': (.178, 276, 441, 139),
        }[name]
        # A soft midrange impact followed by material-specific detail.
        # Keep it short so the second step stays distinct on a phone.
        for at, gain in [(.042, 1), (gap + .031, .93)]:
            s(at, .069, 840, .15*gain, band=335)
            if name == 'leaves':
                for i in range(4):
                    s(at+.013*i, .043, 1360+180*i, .053*gain, band=515)
            elif name == 'elf':
                s(at+.009, .081, 1250, .093*gain, band=365)
                s(at+.033, .085, 1720, .039*gain, band=430)
            elif name == 'sand':
                s(at+.016, .104, 1600, .084*gain, band=600, pulse=65)
            elif name == 'steel':
                s(at+.029, .077, 1690, .069*gain, band=290)
                s(at+.048, .094, 1240, .045*gain, band=114)
            else:
                s(at+.012, .063, 1310 if name == 'march' else 1100,
                  .105*gain, band=450)
        if name in PAWNS or name == 'elf':
            # A padded footfall has a rounded onset and no pitched chirp.
            for at, pitch in [(.012, 1), (gap, .92)]:
                s(at, .144, body*pitch, .38, band=77)
                s(at+.022, .153, texture*pitch, .15, band=width)
            if name == 'elf':
                s(.03, .33, 387, .13, band=125)
            return
        for at, pitch, gain in [(.006, 1, .86), (gap, .91, 1)]:
            s(at, .117, body*pitch, .14*gain, end=body*pitch*.69)
            s(at, .092, body*1.35, .33*gain, band=118)
            s(at+.029, .136, texture, .17*gain, band=width)
            if name == 'march':
                s(at+.064, .069, 312, .16, band=114)
            if name == 'tread':
                s(at+.023, .16, 232, .19, band=58)

    def steps(self, material, start=0):
        for at, f in [(start, 217), (start+.174, 189)]:
            self.knock(at, f, .23)
            if material == 'steel':
                for ratio in (6.2, 9.8, 13.7):
                    self.sound(at+.018, .15, f*ratio, .044, decay=26)
            elif material == 'sand':
                self.sound(at, .153, 970, .3, band=640, decay=16)
                self.sound(at+.034, .112, 2350, .095, band=1000)
            elif material == 'leaves':
                for i in range(7):
                    self.sound(at+i*.014, .043, 1800+i*240, .13, band=1100)
            else:
                self.sound(at+.032, .1, 425, .24, band=215, decay=25)

    def wing(self, at, duration):
        self.sound(at, duration, 345, .56, band=215)
        self.sound(at+.05, duration*.78, 1370, .19, band=710)

    def tank(self, duration):
        # Layer a rough idle, rising engine harmonics and two slightly
        # offset runs of metal links. Midrange survives phone speakers.
        t = np.arange(round(duration * RATE)) / RATE
        x = t / duration
        revs = 32 + 13*np.sin(np.pi*x)**.7 + 1.8*np.sin(17*x)
        phase = 2*np.pi*np.cumsum(revs)/RATE
        motor = sum(np.sin(i*phase + self.rng.uniform(-3,3))*v
                    for i,v in [(1,.22),(2,.28),(3,.21),(4,.14),(5,.14),
                                (6,.10),(8,.09),(11,.06),(14,.045),(17,.03)])
        env = np.minimum(1,t/.035) * np.minimum(1,(duration-t)/.088)
        self.mix(0, np.tanh(motor*1.6)*env, .45)
        s = self.sound
        s(0, duration, 200, .61, band=146, pulse=35)
        s(0, duration, 607, .21, band=325, pulse=17)
        at = .008
        i = 0
        while at < duration - .041:
            for offset, gain in [(0,1),(.024,.53)]:
                gain *= self.rng.uniform(.75,1.12)
                s(at+offset, .058, 425+32*(i%3), .37*gain, band=215, decay=50)
                s(at+offset, .048, 2040, .41*gain, band=1180, decay=64)
                s(at+offset, .085, 961+46*(i%3), .103*gain, decay=39)
                s(at+offset+.003, .067, 1774, .076*gain, decay=47)
            at += .084 - .021*np.sin(np.pi*at/duration)
            i += 1

    def contact(self, name):
        self.knock(.003, 268 if name == 'impact' else 340, .39)
        self.sound(.004, .21, 740, .46, band=510, decay=22)
        if name == 'check':
            # A single hit, then the familiar check pitch after the transient.
            self.sound(.105, .35, 1245, .195, decay=9)
            self.sound(.105, .21, 2490, .045, decay=20)
        elif name == 'clash':
            for f in (945, 1525, 2615):
                self.sound(.013, .24, f, .066, decay=16)
        elif name == 'impact':
            self.sound(.012, .26, 205, .25, end=87, decay=14)
        else:
            self.knock(.065, 551, .20)

    def compose(self, name):
        s = self.sound
        if name in CONTACT:
            self.contact(name)
        elif name in WALKS:
            self.walk(name)
        elif name == 'volley':
            self.walk('boots')
            # Short, distinct transients tied to Encounter.volley. Leave
            # the final impact/check to the board at 1.056 s.
            for i, phase in enumerate((.335, .380, .425, .470, .515)):
                at = 1.920 * phase
                gain = (1, .81, .94, .84, 1)[i]
                s(at, .070, 1430, .56*gain, band=1260, decay=65)
                s(at, .082, 370, .88*gain, band=265, decay=37)
                s(at+.004, .074, 188, .32*gain, end=88, decay=35)
                s(at+.023, .052, 2590, .12*gain, band=670, decay=39)
        elif name == 'tank':
            self.tank(.403)
        elif name == 'cannon':
            self.tank(.845)
            at = 1.920 * .442
            s(at, .11, 960, .85, band=830, decay=38)
            s(at, .195, 213, 1.22, band=142, decay=15)
            s(at+.006, .185, 106, .64, end=45, decay=14)
            s(at+.042, .144, 353, .46, band=240, decay=17)
        elif name in ('armor', 'guard', 'scout', 'infantry'):
            self.steps(dict(armor='steel', guard='sand', scout='leaves',
                            infantry='boots')[name])
            # A brief preparatory sound and one movement towards contact.
            if name == 'infantry':
                self.knock(.55, 475, .18)
                self.knock(.61, 774, .13)
            elif name == 'armor':
                s(.49, .19, 1350, .068, decay=15)
            s(.66, .31, 1190 if name != 'scout' else 1950, .31, band=810)
        elif name in ('gallop', 'rider'):
            for at, f in [(.001, 253), (.08, 312), (.211, 225), (.284, 293)]:
                self.knock(at, f, .3)
            if name == 'rider':
                self.knock(.51, 232, .29)
                s(.663, .31, 920, .38, band=610)
        elif name in ('wings', 'dragon'):
            self.wing(0, .32)
            if name == 'dragon':
                s(.24, .68, 263, .57, band=115, pulse=24)
                s(.39, .59, 865, .32, band=470, pulse=24)
        elif name == 'elephant':
            self.knock(0, 162, .39)
            self.knock(.34, 143, .43)
            for n, level in [(1, .11), (2, .064), (3, .033)]:
                s(.33, .56, n*294, level, end=n*469, pulse=11)
        elif name == 'bow':
            s(0, .48, 652, .13, band=270)
            for f in (327, 658, 1003):
                s(.54, .25, f, .078, end=f*.78, decay=18)
            s(.57, .37, 1750, .24, band=810)
        elif name in ('glide', 'spell'):
            s(0, .29, 980, .21, band=580)
            self.knock(.18, 421, .16)
            if name == 'spell':
                for i, f in enumerate((554, 831, 1108)):
                    s(.28+i*.126, .37, f, .072, decay=8)
                s(.58, .38, 1220, .18, band=500)
        elif name in ('roll', 'charge', 'drive', 'tracks', 'drone', 'rotor'):
            d = .36 if name in STEPS else .94
            speed = dict(roll=0, charge=0, drive=28, tracks=23, drone=62, rotor=14)[name]
            s(0, d, 426 if name == 'drone' else 259, .43, band=139, pulse=speed)
            if name in ('drone', 'rotor'):
                s(.04, d-.08, 1490 if name == 'drone' else 1120,
                  .063, band=425, pulse=speed)
                s(.02, d-.04, 386 if name == 'drone' else 170, .12,
                  end=510 if name == 'drone' else 138, pulse=speed)
            else:
                for i in range(round(d/.09)):
                    self.knock(.008+i*.088, 204+35*(i % 3), .13)
        else:
            raise ValueError(name)

    def write(self, name):
        y = self.samples
        y[-882:] *= np.linspace(1, 0, 882)
        # Match the strongest 80 ms across sparse and sustained sounds.
        power = np.cumsum(y*y)
        rms = np.sqrt(max(power[3528:] - power[:-3528]) / 3528)
        level = .099 if name in WALKS else .153 if name in CONTACT else .123
        if name == 'boots':
            level = .125
        elif name in SOFT:
            level = .094
        y *= min(.83 / abs(y).max(), level / rms)
        wav = ROOT / 'wav' / ('3d-' + name + '.wav')
        with wave.open(str(wav), 'wb') as out:
            out.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
            out.writeframes((y * 32767).astype('<i2').tobytes())
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(wav),
                        '-b:a', '128k', str(ROOT / (wav.stem + '.mp3'))], check=True)


if __name__ == '__main__':
    for name in STEPS + APPROACH + CONTACT:
        cue = Cue(name, 1.046 if name in ('volley', 'cannon') else .99 if name in APPROACH else .46 if name == 'check' else
                  .32 if name in CONTACT else .40 if name in WALKS else .41)
        cue.compose(name)
        cue.write(name)
