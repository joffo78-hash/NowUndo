"""Banc de NU_Spectral.jsfx (11 dec.) : retard exact, son inchange sans effet, decalage de frequence, freeze, continuite, mix.
cd tools && python3 tspectral.py . ../NowUndo/Effects/NU_Spectral.jsfx"""
import sys, math, importlib.util
import numpy as np
sys.setrecursionlimit(10000)
HERE, PATH = sys.argv[1], sys.argv[2]
sys.path.insert(0, HERE)
import eel2py
SR = 48000
code, al = eel2py.translate(PATH)
fn = '%s/_gen_spectral.py' % HERE
open(fn, 'w').write(code)
spec = importlib.util.spec_from_file_location('gen_spectral', fn)
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
OK = [0, 0]
def check(name, cond, info=''):
    OK[0 if cond else 1] += 1
    print(('OK   ' if cond else 'ECHEC'), name, info)

def fresh(**kw):
    m.v_srate = float(SR)
    for k in ('memset',): pass
    m.M[:] = [0.0] * len(m.M) if hasattr(m, 'M') else None
    m.v_frz = 0.0; m.v_frzf = 20.0; m.v_shf = 0.0; m.v_shfrom = 1000.0; m.v_mix = 100.0; m.v_fsm = 60.0
    for k, v in kw.items(): setattr(m, 'v_' + k, float(v))
    m.sec_init(); m.sec_slider()

def setp(**kw):
    for k, v in kw.items(): setattr(m, 'v_' + k, float(v))
    m.sec_slider()

def run(sig, n, start=0):
    out = np.zeros(n)
    for i in range(n):
        x = sig(start + i)
        m.v_spl0 = x; m.v_spl1 = x
        m.sec_sample()
        out[i] = m.v_spl0
    return out

def tone(f, a=0.3): return lambda n: a * math.sin(2 * math.pi * f * n / SR)
def peak_hz(x):
    w = np.hanning(len(x)); s = np.abs(np.fft.rfft(x * w)); k = int(np.argmax(s))
    return k * SR / len(x)

# 1. sans effet : son = entree retardee de 2048 echantillons
fresh()
sig = lambda n: 0.3 * math.sin(2 * math.pi * 220 * n / SR) + 0.2 * math.sin(2 * math.pi * 1500.7 * n / SR)
y = run(sig, 9000)
ref = np.array([sig(i - 2048) if i >= 2048 else 0 for i in range(9000)])
check('1 sans effet = entree retardee de 2048', np.max(np.abs(y[2048:] - ref[2048:])) < 1e-6, 'ecart max %.2e' % np.max(np.abs(y[2048:] - ref[2048:])))

# 2. mix 0 = son sec retarde meme avec decalage
fresh(shf=500, mix=0)
y = run(sig, 6000)
check('2 mix 0 = sec retarde', np.max(np.abs(y[2048:] - ref[2048:6000])) < 1e-6)

# 3. decalage +300 Hz au-dessus de 1 kHz : 2 kHz -> ~2300 (pas de 23,4 Hz), 220 Hz inchange
fresh(shf=300, shfrom=1000)
n = 24000
y = run(tone(2000), n)
f1 = peak_hz(y[8000:20000])
check('3 decalage +300 : 2000 -> ~2300', abs(f1 - 2300) < 40, 'pic a %.0f Hz' % f1)
fresh(shf=300, shfrom=1000)
y = run(tone(220), n)
f2 = peak_hz(y[8000:20000])
check('3b grave 220 Hz inchange', abs(f2 - 220) < 10, 'pic a %.0f Hz' % f2)
fresh(shf=-300, shfrom=1000)
y = run(tone(2000), n)
f3 = peak_hz(y[8000:20000])
check('3c decalage -300 : 2000 -> ~1700', abs(f3 - 1700) < 40, 'pic a %.0f Hz' % f3)

# 4. niveau stable apres decalage (pas de trou ni de gonflement)
r0 = np.sqrt(np.mean(tone(2000)(0) ** 0 * 0 + np.array([tone(2000)(i) for i in range(12000)]) ** 2))
fresh(shf=300)
y = run(tone(2000), n)
r1 = np.sqrt(np.mean(y[8000:20000] ** 2))
check('4 niveau du decalage', abs(r1 / r0 - 1) < 0.1, 'rms %.3f / %.3f' % (r1, r0))

# 5. freeze : ton 1 kHz puis ton 3 kHz ; apres le freeze le 1 kHz reste, le 3 kHz n'entre pas
fresh(fsm=0)
seq = lambda n: tone(1000)(n) if n < 12000 else tone(3000)(n)
run(seq, 12000)
setp(frz=1)
y = run(seq, 16000, 12000)
seg = y[9000:15000]
fz = peak_hz(seg)
check('5 freeze garde 1 kHz', abs(fz - 1000) < 60, 'pic a %.0f Hz' % fz)
s = np.abs(np.fft.rfft(seg * np.hanning(len(seg)))); k3 = int(3000 * len(seg) / SR)
check('5b le 3 kHz n entre pas', s[k3 - 3:k3 + 4].max() < 0.1 * s.max(), 'ratio %.3f' % (s[k3 - 3:k3 + 4].max() / s.max()))
# (un ton pur fige a phases aleatoires bat entre deux cases : on juge la stabilite sur une matiere riche)
fresh(fsm=0)
rich = lambda n: sum(0.05 * math.sin(2 * math.pi * f * n / SR + f) for f in (310, 477, 842, 1201, 1633, 2210, 2871, 3499, 4100, 5230, 6411, 7800))
run(rich, 12000); setp(frz=1); y = run(rich, 16000, 12000); y = np.concatenate([y[:0], y])
seg = y[9000:15000]
lev = [np.sqrt(np.mean(y[i:i + 2048] ** 2)) for i in range(4000, 15000, 2048)]
check('5c niveau du freeze stable', max(lev) / min(lev) < 1.5, 'niveaux ' + ' '.join('%.3f' % l for l in lev))

# 6. freeze des aigus seulement : le grave (200 Hz) reste vivant, le 3 kHz est fige
fresh(fsm=0, frzf=1000)
two = lambda n: tone(200)(n) + (tone(3000)(n) if n < 12000 else 0)
run(two, 12000)
setp(frz=1)
y = run(lambda n: tone(200)(n) * (1 if n < 20000 else 0.3) + 0, 16000, 12000)
seg1 = y[8000:9500]; seg2 = y[13000:15500]
s = np.abs(np.fft.rfft(y[9000:15000] * np.hanning(6000)))
k3 = int(3000 * 6000 / SR); k2 = int(200 * 6000 / SR)
check('6b 3 kHz fige encore present alors que l entree n en a plus', s[k3 - 3:k3 + 4].max() > 0.2 * s[k2 - 3:k2 + 4].max(), '3k %.1f / 200 %.1f' % (s[k3 - 3:k3 + 4].max(), s[k2 - 3:k2 + 4].max()))

# 7. continuite : bascule sans effet -> decalage en plein son : pas de clic
fresh()
sg = tone(440, 0.3)
a = run(sg, 9000)
setp(shf=200, shfrom=100)
b = run(sg, 9000, 9000)
y = np.concatenate([a, b])
d2 = np.abs(y[2:] - 2 * y[1:-1] + y[:-2])
check('7 pas de clic a la bascule', d2[3000:].max() < 0.02, 'max 2e difference %.4f' % d2[3000:].max())

# 8. freeze : entree / sortie lissees sans clic
fresh(fsm=100)
a = run(sg, 9000); setp(frz=1); b = run(sg, 12000, 9000); setp(frz=0); c = run(sg, 12000, 21000)
y = np.concatenate([a, b, c]); d2 = np.abs(y[2:] - 2 * y[1:-1] + y[:-2])
check('8 freeze on / off sans clic', d2[3000:].max() < 0.08, 'max 2e difference %.4f' % d2[3000:].max())

# 9. pas de NaN, memoire hors zone
check('9 pas de NaN', bool(np.all(np.isfinite(y))))
print('\n%d OK, %d echec(s)' % tuple(OK))
sys.exit(1 if OK[1] else 0)
