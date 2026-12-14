"""Original Route 17 contact sounds and dashboard chime. Run with NumPy."""
from pathlib import Path
import wave
import numpy as np

out = Path(__file__).resolve().parents[1] / 'game' / 'assets' / 'audio'
fs = 48000
tau = 2 * np.pi
rng = np.random.default_rng(173401)


def band(t, low, high):
    # A circular filter lets us modulate the grinding loop without a seam.
    f = np.fft.rfftfreq(t.size, 1 / fs)
    b = 1 / np.sqrt((1 + (low / np.maximum(f, .01))**6) * (1 + (f / high)**8))
    a = np.fft.irfft(np.fft.rfft(rng.standard_normal(t.size)) * b, n=t.size)
    return a / a.std()


def save(name, a, gain=1):
    a = np.tanh(a * gain) * .82
    print(name, 'peak %.2f dB, rms %.2f dB' %
          (20 * np.log10(abs(a).max()), 10 * np.log10((a * a).mean())))
    with wave.open(str(out / (name + '.wav')), 'wb') as f:
        f.setparams((1, 2, fs, 0, 'NONE', 'no compression'))
        f.writeframes((a * 32767).astype('<i2').tobytes())


def fade(t, decay):
    return (1 - np.exp(-t * 3100)) * np.exp(-t * decay)


t = np.arange(round(1.52 * fs)) / fs
# Galvanised beam, bolts and the second flange.
a = .32 * band(t, 53, 332) * fade(t, 16) + .34 * band(t, 340, 4200) * fade(t, 33)
for hz, amplitude, damping in [(132, .34, 14), (247, .19, 8), (486, .14, 6),
                               (821, .12, 5.6), (1215, .09, 9), (2264, .095, 13)]:
    a += amplitude * np.sin(tau * hz * t + .7 * np.sin(t * 46)) * fade(t, damping)
a += .32 * np.roll(a, 2465)
save('rail', a, 1.5)

# Sheet metal buckling in succession, then loose fragments landing.
a = .45 * np.sin(tau * t * (56 + 68 * np.exp(-t * 19))) * fade(t, 9)
a += .35 * band(t, 36, 178) * fade(t, 7)
for delay, wet in [(0, 1), (.024, .82), (.064, .69), (.103, .59), (.166, .48), (.28, .34)]:
    x = np.maximum(0, t - delay)
    a += wet * (.36 * band(t, 174, 1780) + .21 * band(t, 890, 5120)) * fade(x, 27)
    a += wet * .13 * np.sin(tau * x * rng.uniform(240, 490) * (1 - .51 * x)) * fade(x, 13)
for i in range(91):
    start = int((.068 + rng.random()**2 * .83) * fs)
    x = t[:fs // 4]
    hz = rng.uniform(1710, 6900)
    a[start:start + x.size] += (.16 - start / fs * .12) * rng.uniform(.3, 1) * fade(x, rng.uniform(24, 124)) * (
        np.sin(tau * x * hz) + .41 * np.sin(tau * x * hz * 1.37))
save('crush', a, 1.36)

# Sliding steel and gritty tyre against stone, both seamless at 48 kHz.
t = np.arange(3 * fs) / fs
flutter = .84 + .20 * band(t, 1.5, 22) + .14 * np.sin(tau * 7 * t)
squeal = np.sin(tau * 857 * t + 4 * band(t, 3, 43))
squeal += .41 * np.sin(tau * 1540 * t + 7 * band(t, 2, 33))
a = .14 * band(t, 118, 558) + .107 * band(t, 668, 3620) + .12 * squeal
save('scrape', a * flutter)
save('grind', (.18 * band(t, 59, 288) + .07 * band(t, 275, 2716)) * flutter)

# A soft pair of pitched contacts for the stamp, tuned to the radio.
t = np.arange(fs) / fs
a = np.zeros_like(t)
for hz, start in [(587.33, 0), (880, .116)]:
    x = np.maximum(0, t - start)
    a += .27 * (np.sin(tau * hz * x) + .17 * np.sin(tau * hz * 2.01 * x)) * fade(x, 6.3)
save('stamp', a)
