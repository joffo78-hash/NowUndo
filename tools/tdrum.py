import time
"""Banc du batteur NU_Drummer.jsfx (5 dec. 2026).
python3 tdrum.py <dossier tools> <NU_Drummer.jsfx>
Fait tourner @init / @slider / @block traduits en Python, avec une fausse boucle maitre (gmem 0..4 + bloc du looper)
ou la lecture de REAPER, et verifie les notes MIDI envoyees."""
import sys, re, importlib.util, os
HERE = sys.argv[1]; sys.path.insert(0, HERE)
import eel2py
SR = 48000.0
BLK = 128
N_K, N_S, N_CL, N_H, N_OH, N_PH, N_R, N_CR, N_TH, N_TM, N_TL = 36, 38, 39, 42, 46, 44, 51, 49, 50, 47, 43
NAMES = {36: 'K', 38: 'S', 39: 'C', 42: 'h', 46: 'o', 44: 'p', 51: 'r', 49: 'X', 50: 'T', 47: 'M', 43: 'L'}
FAILS = []

def check(cond, msg):
    print(('  ok   ' if cond else '  FAIL ') + msg)
    if not cond: FAILS.append(msg)

def load(path):
    src = open(path, encoding='utf-8').read()
    src = src[:src.index('\n@gfx')] + '\n'
    # 6 dec. (ld1) : fichiers simules : file_open / file_close / ld_read -> fonctions Python (Sim.files = {numero du slider: [nombres]})
    i0 = src.index('function ld_read()'); i1 = src.index('\n', i0)
    src = src[:i0] + 'function ld_read() ( ld_fread(); );' + src[i1:]
    src = src.replace('file_open(#lpath)', 'file_open(lsty)')   # 8 dec. : le banc choisit le fichier par le numero de style (slider 45)
    eel2py.BUILTIN['file_open'] = '_fopen'; eel2py.BUILTIN['file_close'] = '_fclose'; eel2py.BUILTIN['ld_fread'] = '_fread'
    tmp = os.path.join(HERE, '_drum_src.jsfx'); open(tmp, 'w', encoding='utf-8').write(src)
    eel2py.BUILTIN['midisend'] = '_msend'
    code, al = eel2py.translate(tmp, sections_wanted=('init', 'slider', 'block'), memn=800000, gmemn=210000)
    fn = os.path.join(HERE, '_gen_drum.py'); open(fn, 'w').write(code)
    spec = importlib.util.spec_from_file_location('gen_drum', fn)
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    return m, src

class Sim:
    def __init__(s, path, **sl):
        s.m, src = load(path)
        m = s.m
        s.ev = []; s.t = 0
        m._msend = lambda o, a, b, c: (s.ev.append((s.t + int(o), int(a), int(b), int(c))), 0.0)[1]
        s.files = {}; s.fh = None; s.reads = 0
        def fopen(x):
            k = int(x)
            if k not in s.files: return -1.0
            s.fh = iter(s.files[k]); return 7.0
        def fread():
            s.reads += 1
            return float(next(s.fh, 0.0))
        m._fopen = fopen; m._fclose = lambda h: 0.0; m._fread = fread
        m._time = time.perf_counter
        m.v_srate = SR; m.v_samplesblock = float(BLK); m.v_tempo = 120.0; m.v_ts_num = 4.0; m.v_play_state = 0.0
        m.v_beat_position = 0.0
        for mm in re.finditer(r'^slider\d+:([A-Za-z_][A-Za-z_0-9]*)=([-\d.]+)', src, re.M):
            setattr(m, 'v_' + mm.group(1).lower(), float(mm.group(2)))
        m.v_pfmt = 1.0   # 8 dec. : numerotation actuelle (Style appris = 20), sauf si le test donne pfmt=0
        for k, v in sl.items(): setattr(m, 'v_' + k, float(v))
        m.sec_init(); m.sec_slider()
        s.mlen = 0; s.mpos = 0; s.mcyc = 0; s.mstate = 2; s.reaper = False; s.rbeat = 0.0
    def master(s, beats, bpm=120.0):
        s.mlen = int(round(beats * 60.0 / bpm * SR)); s.m.v_tempo = bpm
        g = s.m.GM; g[0] = 1; g[1] = 5; g[2] = s.mlen; g[1000] = 5; g[1002] = 2; g[917] = bpm; g[918] = beats
    def run_beats(s, nb, bpm=120.0):
        n = int(nb * 60.0 / bpm * SR / BLK)
        g = s.m.GM; m = s.m
        for _ in range(n):
            if s.mlen > 0:
                g[3] = s.mpos; g[4] = s.mcyc; g[1002] = s.mstate
            if s.reaper:
                m.v_play_state = 1.0; m.v_beat_position = s.rbeat
            m.sec_block()
            s.t += BLK
            if s.mlen > 0:
                s.mpos += BLK
                if s.mpos >= s.mlen: s.mpos -= s.mlen; s.mcyc += 1
            if s.reaper: s.rbeat += BLK / SR * m.v_tempo / 60.0
    def ons(s):
        return [(t, b, c) for (t, a, b, c) in s.ev if 144 <= a < 160]

def grid(sim, bar0, nbars, bpm=120.0, t0=0, steps=16, swing_tol=0.55):
    """notes jouees -> {bar: {note: set(pas)}} (pas = double-croche la plus proche, tolerance swing / humain)"""
    spb = SR * 60.0 / bpm / 4.0
    out = {}
    for (t, n, v) in sim.ons():
        x = (t - t0) / spb
        st = int(x + 0.5)  # le swing et l'humain retardent : arrondi au plus proche
        b = st // steps
        if bar0 <= b < bar0 + nbars:
            out.setdefault(b, {}).setdefault(n, set()).add(st % steps)
    return out

def show(g, bars, steps=16):
    for b in bars:
        row = g.get(b, {})
        print('    mesure %d' % b)
        for n in (49, 46, 42, 51, 44, 50, 47, 43, 38, 39, 36):
            if n in row:
                print('      %s %s' % (NAMES[n], ''.join('x' if i in row[n] else '.' for i in range(steps))))

path = sys.argv[2]

print('1) Rock, boucle maitre 8 temps, 120 BPM, Fills 0 : grille stable, calage')
s = Sim(path, pers=0, fills=0, chat=40, human=0, varia=0)
s.master(8)
s.run_beats(4 * 16)
g = grid(s, 0, 16)
show(g, [2, 3])
check(all(0 in g[b].get(36, ()) and 8 in g[b].get(36, ()) for b in range(1, 16)), 'grosse caisse sur 1 et 3 a chaque mesure')
check(all({4, 12} <= g[b].get(38, set()) for b in range(1, 16)), 'caisse claire sur 2 et 4 a chaque mesure')
check(all(g[b] == g[b + 2] for b in range(1, 12) if b % 4 in (1, 2) and (b + 2) % 4 in (1, 2)) or all(g[b] == g[b + 4] for b in (1, 2, 5, 6, 9)), 'groove stable (meme mesure d une phrase a l autre, hors crash)')
# calage : sans humain, la grosse caisse du 1 tombe sur le debut de la boucle (+- 1 bloc)
spb_s = SR * 0.5 / 4
kt = [t for (t, n, v) in s.ons() if n == 36]
errs = [min(abs(t - k * spb_s) for k in range(0, 1100)) for t in kt]
check(max(errs) <= 2, 'calage sur la grille, ecart max %d samples' % max(errs))
offs = sum(1 for e in s.ev if 128 <= e[1] < 144); onn = len(s.ons())
check(abs(offs - onn) <= 4, 'note-off pour chaque note-on (%d / %d)' % (onn, offs))
check(all(e[1] in (144 + 9, 128 + 9) for e in s.ev), 'canal 10')
# envoi dans l'ordre dans chaque bloc
okord = True
for i in range(1, len(s.ev)):
    if s.ev[i][0] // BLK == s.ev[i - 1][0] // BLK and s.ev[i][0] < s.ev[i - 1][0]: okord = False
check(okord, 'offsets croissants dans un bloc')

print('2) Discret / bavard : densite')
dens = []
for c in (0, 50, 100):
    s = Sim(path, pers=2, fills=0, chat=c, human=0, varia=0); s.master(8); s.run_beats(4 * 16)
    dens.append(len(s.ons()))
    print('    Funk bavard %3d : %d notes / 16 mesures' % (c, dens[-1]))
check(dens[0] < dens[1] < dens[2], 'plus bavard = plus de notes')
s = Sim(path, pers=0, fills=0, chat=0, human=0, varia=0); s.master(8); s.run_beats(4 * 8)
g = grid(s, 0, 8)
check(all(g[b].get(42, set()) == {0, 4, 8, 12} for b in range(1, 8) if b % 4 != 0), 'Rock tout discret : charley en noires')

print('3) Fills')
for fv, exp_lo, exp_hi in ((0, 0, 0), (50, 2, 16), (100, 8, 16)):
    s = Sim(path, pers=0, fills=fv, chat=50, human=0, varia=0, phr=0); s.master(8); s.run_beats(4 * 64)
    g = grid(s, 0, 64)
    nf = sum(1 for b in range(64) if any(n in g.get(b, {}) for n in (50, 47, 43)))
    print('    Fills %3d : %d mesures avec toms sur 64 (phrase 4)' % (fv, nf))
    check(exp_lo <= nf <= exp_hi or (fv == 100 and nf >= exp_lo), 'Fills %d : nombre de fills plausible' % fv)
s = Sim(path, pers=0, fills=80, chat=60, human=0, varia=0, phr=0); s.master(8); s.run_beats(4 * 16)
g = grid(s, 0, 16)
fb = [b for b in range(16) if any(n in g.get(b, {}) for n in (50, 47, 43))]
show(g, fb[:1] + [fb[0] + 1] if fb else [])
check(all(b % 4 == 3 or 38 in g[b] for b in fb), 'les grands fills tombent en fin de phrase')
check(all(49 in g.get(b + 1, {}) for b in fb if b % 4 == 3 and b + 1 < 16), 'crash apres un fill de fin de phrase')

print('4) Personnalites (2 mesures chacune, bavard 50)')
for p, nm in [(i, n) for i, n in enumerate(['Rock', 'Pop', 'Funk', 'Hip-hop', 'Electro', 'Jazz', 'Shuffle', 'Reggae', 'Soul', 'Blues', 'Country', 'Latin', 'Afrobeat', 'Punk', 'Dance', 'Gospel', 'Nouvelle-Orleans', 'Highlife', 'Afro-cubain', 'Moyen-Orient']) if n]:
    s = Sim(path, pers=p, fills=0, chat=50, human=0, varia=0); s.master(8); s.run_beats(4 * 4)
    g = grid(s, 0, 4)
    print('  ' + nm); show(g, [1])
    check(len(s.ons()) > 20, '%s joue' % nm)
s = Sim(path, pers=5, fills=0, chat=50, human=0, varia=0); s.master(8); s.run_beats(4 * 4)
rt = [t for (t, n, v) in s.ons() if n == 51]
sw = [((t / (SR * 0.5)) % 1) for t in rt]
check(any(0.6 < x < 0.72 for x in sw), 'Jazz : ride sur la ride, croches ternaires (~2/3 du temps)')
check(any(n == 44 for (t, n, v) in s.ons()), 'Jazz : charley au pied')
s = Sim(path, pers=4, fills=0, chat=50, human=0, varia=0); s.master(8); s.run_beats(4 * 4)
# 8 dec. : styles ecrits a la main
s8 = Sim(path, pers=7, fills=0, chat=0, human=0, varia=0); s8.master(8); s8.run_beats(4 * 4)
g8 = grid(s8, 0, 4)
check(g8[1].get(36) == {8} and g8[1].get(37) == {8}, 'Reggae : one drop (grosse caisse + cross stick sur le 3 seulement)')
s15 = Sim(path, pers=14, fills=0, chat=50, human=0, varia=0); s15.master(8); s15.run_beats(4 * 4)
g15 = grid(s15, 0, 4)
check(g15[1].get(36) == {0, 4, 8, 12} and g15[1].get(38) == {4, 12} and {2, 6, 10, 14} <= g15[1].get(46, set()), 'Dance : 4 temps au sol, caisse claire 2 et 4, ouvert a contretemps')
s19 = Sim(path, pers=18, fills=0, chat=50, human=0, varia=0); s19.master(8); s19.run_beats(4 * 4)
rb = sorted(set(round(((t / (SR * 0.5)) % 1) * 6) / 6 for (t, n, v) in s19.ons() if n == 51))
check(rb == [0, 1 / 3, 2 / 3], 'Afro-cubain : cloche (ride) en triolets exacts (0, 1/3, 2/3 du temps) : %s' % rb)
s20 = Sim(path, pers=19, fills=0, chat=0, human=0, varia=0); s20.master(8); s20.run_beats(4 * 4)
g20 = grid(s20, 0, 4)
check(g20[1].get(36) == {0, 8} and g20[1].get(37) == {2, 6, 12}, 'Moyen-Orient : maqsum (doum 1 et 3, tek 1-et, 2-et, 4)')
# 8 dec. : ancien projet (pas de slider 35) : 7 = Style appris -> 20 ; 8 (Reggae) -> 7 ; 0 reste 0
for old, new in [(7, 20), (8, 7), (20, 19), (0, 0), (6, 6)]:
    so = Sim(path, pers=old, pfmt=0, fills=0, chat=50, human=0, varia=0)
    check(so.m.v_pers == new and so.m.v_pfmt == 1, 'ancien projet : personnalite %d -> %d' % (old, new))
s13 = Sim(path, pers=12, fills=0, chat=0, human=0, varia=0); s13.master(8); s13.run_beats(4 * 4)
s13b = Sim(path, pers=12, fills=0, chat=0, human=0, varia=0); s13b.master(8); s13b.run_beats(4 * 4)
check([o for o in s13.ons()] == [o for o in s13b.ons()], 'Afrobeat : meme reglage -> meme jeu (stable)')
g = grid(s, 0, 4)
check(g[1].get(36) == {0, 4, 8, 12} and 39 in g[1], 'Electro : 4 temps au sol + clap')

print('5) Arret du maitre, reprise, horloge REAPER')
s = Sim(path, pers=0, fills=0, chat=50, human=50, varia=0); s.master(8); s.run_beats(8)
n1 = len(s.ev); s.mstate = 0; s.run_beats(4)
on_after = [e for e in s.ev[n1:] if 144 <= e[1] < 160]
check(len(on_after) > 10, 'looper maitre en Stop : la batterie continue (%d notes en 4 temps)' % len(on_after))
s.mstate = 2; s.run_beats(4)
check(len(s.ons()) > len([e for e in s.ev[:n1] if 144 <= e[1] < 160]), 'reprise au Play du maitre')
# horloge du maitre figee (le maitre ne publie plus sa phase) : continue, reste sur la grille
s = Sim(path, pers=0, fills=0, chat=50, human=0, varia=0); s.master(8); s.run_beats(8)
frozen = s.mpos; n1 = len(s.ons())
mlen = s.mlen
def run_frozen(nb):
    n = int(nb * 0.5 * SR / BLK)
    for _ in range(n):
        s.m.GM[3] = frozen; s.m.sec_block(); s.t += BLK
run_frozen(8)
fz = s.ons()[n1:]
offz = [abs((t / (SR * 0.5)) * 4 - round((t / (SR * 0.5)) * 4)) for (t, n, v) in fz]
check(len(fz) > 20 and max(offz) * SR * 0.125 < 2, 'horloge du maitre figee : continue sur la grille (%d notes)' % len(fz))
s = Sim(path, pers=1, fills=30, chat=50, human=50, varia=0); s.reaper = True; s.run_beats(4 * 8)
check(len(s.ons()) > 60, 'sans maitre, suit la lecture de REAPER (%d notes)' % len(s.ons()))
s.reaper = False; s.m.v_play_state = 0.0; n1 = len(s.ev); s.run_beats(4)
check(not any(144 <= e[1] < 160 for e in s.ev[n1:]), 'REAPER arrete : silence')
# boucle de REAPER (retour en arriere) : pas de rafale
s = Sim(path, pers=0, fills=0, chat=50, human=0, varia=0); s.reaper = True; s.run_beats(8); n1 = len(s.ons())
s.rbeat = 0.0; s.run_beats(1)
check(len(s.ons()) - n1 < 12, 'saut arriere de REAPER : pas de rafale (%d notes sur 1 temps)' % (len(s.ons()) - n1))

print('7) Fills (6 dec.) : reglages par defaut, boucle de REAPER, bouton Fill')
s = Sim(path); s.master(8); s.run_beats(4 * 64)
g = grid(s, 0, 64)
fb = [b for b in range(64) if any(n in g.get(b, {}) for n in (50, 47, 43))]
print('    defaut (Fills 30, phrase 8) : mesures avec toms', fb)
check(len(fb) >= 8, 'reglages par defaut : des fills reguliers (%d sur 64 mesures)' % len(fb))
s = Sim(path); s.reaper = True
for k in range(16):
    s.rbeat = 0.0; s.run_beats(8)
nt = sum(1 for (t, n, v) in s.ons() if n in (50, 47, 43))
check(nt > 0, 'boucle de REAPER de 2 mesures : les fills arrivent quand meme (%d notes de toms)' % nt)
s = Sim(path, fills=0, chat=50, human=0); s.master(8); s.run_beats(4 * 2 + 0.5)
n1 = len(s.ons()); s.m.v_fillnow = 1.0; s.m.sec_slider(); s.run_beats(4)
nt = sum(1 for (t, n, v) in s.ons()[n1:] if n in (50, 47, 43))
check(nt > 0, 'bouton Fill (Fills a 0) : fill dans la mesure en cours (%d notes de toms)' % nt)
s.run_beats(4 * 8)
check(sum(1 for (t, n, v) in s.ons() if n in (50, 47, 43)) == nt, 'un seul fill par appui')
print('8) Boucle maitre + Play de REAPER (6 dec.) : les phrases repartent de la mesure de REAPER')
# 6 dec. (2) : la boucle maitre commande : REAPER en lecture a un autre tempo -> la batterie reste sur la boucle
s = Sim(path, human=0, fills=0); s.master(8); s.run_beats(4)
s.m.v_tempo = 112.0; s.reaper = True; s.rbeat = 0.0; n0 = len(s.ons()); s.run_beats(8)
offr = [abs((t / (SR * 0.5)) * 4 - round((t / (SR * 0.5)) * 4)) * SR * 0.125 for (t, n, v) in s.ons()[n0:]]
check(int(s.m.v_clk_kind) == 1 and max(offr) < 2 and abs(s.m.v_tbpm - 120) < 0.01,
      'Auto + REAPER a 112 BPM : reste sur la boucle maitre (%.1f BPM joues, ecart %.1f samples)' % (s.m.v_tbpm, max(offr)))
# le verrou du maitre disparait (looper seul arrete), REAPER arrete : continue seul sur la grille
s = Sim(path, human=0, fills=0); s.master(8); s.run_beats(8)
s.m.GM[0] = 0; s.mlen = 0; n0 = len(s.ons()); s.run_beats(8)
fz = s.ons()[n0:]
offz = [abs((t / (SR * 0.5)) * 4 - round((t / (SR * 0.5)) * 4)) * SR * 0.125 for (t, n, v) in fz]
check(len(fz) > 20 and max(offz) < 2 and int(s.m.v_m_free) == 1, 'plus de maitre, REAPER arrete : continue seul (%d notes, ecart %.1f)' % (len(fz), max(offz) if fz else -1))
s.m.v_run = 0.0; s.run_beats(2); s.m.v_run = 1.0; n0 = len(s.ons()); s.run_beats(4)
check(len(s.ons()) == n0, 'Marche coupee puis remise sans maitre : silence (horloge oubliee)')
s = Sim(path, human=0, fills=0); s.master(8); s.run_beats(4 * 3 + 2)
s.reaper = True; s.rbeat = 0.0; s.run_beats(1)
check(int(s.m.v_vbar) == 0, 'REAPER lance a 0 : mesure 1 de la phrase (vbar %d)' % s.m.v_vbar)
s.run_beats(4 * 2)
check(int(s.m.v_vbar) == 2, 'puis compte les mesures (vbar %d)' % s.m.v_vbar)
s.reaper = False; s.m.v_play_state = 0.0; s.run_beats(2)
s.reaper = True; s.rbeat = 20.0; s.run_beats(1)
check(int(s.m.v_vbar) == 5, 'REAPER relance a la mesure 6 : phrase en mesure 6 (vbar %d)' % s.m.v_vbar)
# 6 dec. (3) : Clear du maitre -> silence (meme REAPER en lecture), repart quand une boucle maitre rejoue
s = Sim(path, human=0, fills=0); s.master(8); s.reaper = True; s.run_beats(8)
s.m.GM[112000 + 12] += 1; s.m.GM[0] = 0; s.mstate = 0; n0 = len(s.ons()); s.run_beats(8)
check(len(s.ons()) == n0, 'Clear du maitre : la batterie s arrete (%d notes apres)' % (len(s.ons()) - n0))
s.master(8); s.mstate = 1; s.run_beats(2)
check(len(s.ons()) == n0, 'nouvelle boucle en REC : toujours silence')
s.mstate = 2; s.mpos = 0; s.run_beats(4)
check(len(s.ons()) > n0 + 8, 'la nouvelle boucle joue : la batterie repart (%d notes)' % (len(s.ons()) - n0))
# 6 dec. (dr1) : piste calculee a l'avance (phase du maitre par a-coups) -> voyant ; temps reel -> pas de voyant
s = Sim(path, human=0, fills=0); s.master(8); s.run_beats(8)
check(int(s.m.v_ant_warn) == 0, 'temps reel : pas de voyant FX anticipatif')
for k in range(400):
    if k % 4 == 0: s.m.GM[3] = (k * BLK) % s.mlen
    s.m.sec_block(); s.t += BLK
check(int(s.m.v_ant_warn) == 1, 'phase par a-coups (FX anticipatif) : voyant DECALE')
print('9) Tempo x2 de REAPER avec la boucle maitre (6 dec.)')
s = Sim(path, human=0, fills=0, chat=0); s.master(8); s.m.GM[918] = 8; s.run_beats(8)
n1 = len(s.ons()); s.run_beats(8); a1 = len(s.ons()) - n1
s.m.v_tempo = 240.0; s.run_beats(16, bpm=240.0); n2 = len(s.ons()); s.run_beats(16, bpm=240.0); a2 = len(s.ons()) - n2
check(1.7 < a2 / max(1, a1) < 2.3, 'tempo x2 : 2 fois plus de notes par boucle (%d -> %d)' % (a1, a2))
def lib_put(sim, path_txt):
    nums = [float(x) for x in open(path_txt).read().split()]
    m = sim.m; ver, ns_, nb_, nf_, ne_ = nums[:5]; k = 5
    for base, cnt in ((8000, ns_ * 4), (12000, nb_ * 2), (20000, nf_ * 3), (30000, ne_ * 3)):
        for i in range(int(cnt)): m.M[base + i] = nums[k]; k += 1
    m.v_lib_ok = 1.0; m.v_lib_nseg = ns_; m.v_lib_nbar = nb_; m.v_lib_nfill = nf_; m.v_lib_nev = ne_; m.v_lib_file = float(int(m.v_lsty + 0.5))
    return nums

print('10) Style appris (fichier Funk)')
FUNK = os.path.join(os.path.dirname(os.path.abspath(path)), 'Drummer', 'Funk.txt')
s = Sim(path, pers=20, fills=0, chat=50, human=0, loud=60, varia=0, phr=2); lib_put(s, FUNK); s.master(8)
lbars = {}
for k in range(8):
    s.run_beats(2); lbars[k] = int(s.m.v_cur_lbar); s.run_beats(2)
M = s.m.M
spb_s = SR * 0.5 / 4
ons = s.ons()
okc = True
for k in range(1, 7):
    lb_ = lbars[k]; nev = int(M[12000 + lb_ * 2 + 1])
    got = [o for o in ons if int(o[0] / spb_s + 0.5) // 16 == k]
    if len(got) != nev: okc = False; print('    mesure %d : %d notes jouees, %d dans la mesure apprise %d' % (k, len(got), nev, lb_))
check(okc, 'chaque mesure joue toutes les notes de la mesure apprise')
offg = []
for (t, n, v) in ons:
    x = t / (SR * 0.5)
    offg.append(min(abs(x * 4 - round(x * 4)) / 4, abs(x * 3 - round(x * 3)) / 3) * SR * 0.5)
check(max(offg) <= 2, 'Humain 0 : tout sur la grille (ecart max %.1f samples)' % max(offg))
s2 = Sim(path, pers=20, fills=0, chat=50, human=50, varia=0, phr=2); lib_put(s2, FUNK); s2.master(8); s2.run_beats(4 * 8)
offh = [abs((t / (SR * 0.5)) * 4 - round((t / (SR * 0.5)) * 4)) / 4 for (t, n, v) in s2.ons()]
check(0 < max(offh) < 0.13, 'Humain 50 : le jeu reel (ecarts jusqu a %.3f temps)' % max(offh))
dl = []
for c in (0, 100):
    s3 = Sim(path, pers=20, fills=0, chat=c, human=50, varia=0); lib_put(s3, FUNK); s3.master(8); s3.run_beats(4 * 8)
    dl.append(len(s3.ons()))
print('    Bavard 0 : %d notes, Bavard 100 : %d notes (8 mesures)' % tuple(dl))
check(dl[1] > dl[0] * 1.3, 'Bavard choisit des grooves plus charges')
s4 = Sim(path, pers=20, fills=100, chat=60, human=50, varia=0, phr=0); lib_put(s4, FUNK); s4.master(8); s4.run_beats(4 * 16)
g = grid(s4, 0, 16)
show(g, [2, 3, 4])
fb = [b for b in range(16) if b % 4 == 3]
check(sum(1 for b in fb if any(n in g.get(b, {}) for n in (50, 47, 43))) >= len(fb) - 1, 'fills appris en fin de phrase (toms)')
vv = [v for (t, n, v) in s4.ons()]
check(min(vv) >= 1 and max(vv) <= 127, 'velocites 1..127')
s5 = Sim(path, pers=20, fills=0, chat=50, human=0, varia=0); s5.master(8); s5.run_beats(8)
check(sum(1 for (t, n, v) in s5.ons() if n == 36) >= 2 and int(s5.m.v_psel) == 20, 'style appris illisible : le Funk integre joue (pas seulement les fills)')
# 8 dec. : moins de variation dans le style appris
def lbars(sim, nb):
    g = grid(sim, 0, nb)
    return [tuple(sorted((n, tuple(sorted(st))) for n, st in g.get(b, {}).items() if n != 49)) for b in range(nb)]
sv = Sim(path, pers=20, fills=0, chat=50, human=0, varia=0, phr=1); lib_put(sv, FUNK); sv.master(8); sv.run_beats(4 * 8)
lb0 = lbars(sv, 8)
check(len(set(lb0[1:8])) == 1, 'Style appris, Variation 0 : la meme mesure en boucle sur la phrase')
sv = Sim(path, pers=20, fills=0, chat=50, human=0, varia=40, phr=1); lib_put(sv, FUNK); sv.master(8); sv.run_beats(4 * 8)
lb1 = lbars(sv, 8)
check(lb1[2] == lb1[4] == lb1[6] and lb1[3] == lb1[5] == lb1[7], 'Style appris, Variation 40 : 2 mesures qui alternent (A B A B)')
sv = Sim(path, pers=20, fills=0, chat=50, human=0, varia=0, phr=1); lib_put(sv, FUNK); sv.master(8)
segs = []
for k in range(8):
    sv.m.v_lst_dchat = 0.4 if k % 2 else -0.4   # Bavard auto qui bouge a chaque mesure
    sv.run_beats(4); segs.append(int(sv.m.v_cur_seg))
check(len(set(segs[1:])) == 1, 'Style appris : le Bavard auto de l ecoute ne change pas de groove en pleine phrase %s' % segs)
print('11) Changement de style en arriere-plan (6 dec.)')
ROCK = os.path.join(os.path.dirname(os.path.abspath(path)), 'Drummer', 'Rock.txt')
fk = [float(x) for x in open(FUNK).read().split()]; rk = [float(x) for x in open(ROCK).read().split()]
s = Sim(path, pers=20, lsty=0, fills=0, chat=50, human=0, varia=0); s.files = {0: fk, 1: rk}; s.m.v_lib_file = -1.0; s.master(8)
s.run_beats(0.05)
check(int(s.m.v_ld_on) == 1 and int(s.m.v_lib_ok) == 0, 'chargement commence, pas tout lu d un coup (%d nombres lus sur %d)' % (s.reads, len(fk)))
nb = 0
while int(s.m.v_ld_on) and nb < 50000: s.run_beats(0.05); nb += 1
check(int(s.m.v_lib_ok) == 1 and int(s.m.v_ls) == 400000 and s.reads >= len(fk) - 1, 'Funk charge dans la banque B (%d nombres)' % s.reads)
ns_ = int(fk[1]); check(all(s.m.M[400000 + i] == fk[5 + i] for i in range(ns_ * 4)), 'segments du Funk bien recopies')
ne_ = int(fk[4]); check(all(s.m.M[422000 + i] == fk[len(fk) - ne_ * 3 + i] for i in range(ne_ * 3)), 'evenements du Funk bien recopies')
s.m.v_lsty = 1.0; s.m.sec_slider(); n0 = len(s.ons()); s.run_beats(0.05)
check(int(s.m.v_ld_on) == 1 and int(s.m.v_lib_ok) == 1 and int(s.m.v_ls) == 400000, 'Rock en chargement : le Funk continue de jouer')
nb = 0
while int(s.m.v_ld_on) and nb < 50000: s.run_beats(0.05); nb += 1
s.run_beats(2)
for b_ in range(8):
    n1 = len(s.ons()); s.run_beats(1)
    if len(s.ons()) == n1: break
check(len(s.ons()) > n1, 'pas de temps muet apres la bascule')
check(int(s.m.v_ls) == 8000 and int(s.m.v_lib_nseg) == int(rk[1]) and int(s.m.v_lib_ok) == 1, 'bascule sur le Rock (banque A, %d grooves)' % s.m.v_lib_nseg)
s.m.v_lsty = 5.0; s.m.sec_slider(); s.run_beats(0.1)
check(int(s.m.v_lib_ok) == 0 and int(s.m.v_lib_err) == 1, 'fichier introuvable : Funk integre + erreur')
print('12) Ecoute des loopers (6 dec.) : table rythmique gmem 200000')
def table(sim, i, lows, highs=None, ns=32, silent=()):
    g = sim.m.GM; b = 200000 + i * 300
    g[b + 1] = ns; g[b + 2] = 0; g[b + 3] = 1
    for k in range(ns):
        g[b + 10 + k] = 0.0 if (k // 16) in silent else (0.3 if k in lows else 0.02)
        g[b + 140 + k] = 0.0 if (k // 16) in silent else (highs[k] if highs else 0.05)
def kicks(sim, bars):
    g = grid(sim, 0, bars); return [sorted(g.get(b, {}).get(36, set())) for b in range(bars)]
base = Sim(path, pers=0, fills=0, chat=0, human=0, varia=0); base.master(8); base.run_beats(4 * 6)
kb = kicks(base, 6)
print('    Rock seul, grosse caisse :', kb[2], kb[3])
s = Sim(path, pers=0, fills=0, chat=0, human=0, varia=0, react=100, lmask=1); s.master(8); table(s, 0, {6, 13, 22, 29}); s.run_beats(4 * 6)
ku = kicks(s, 6)
print('    Unisson (attaques graves 6, 13, 22, 29) :', ku[2], ku[3])
check(6 in ku[2] and 13 in ku[2] and 6 in ku[3], 'Unisson : grosse caisse ajoutee sur les attaques graves des boucles (sauf pendant un fill)')
check(set(kb[2]) <= set(ku[2]), 'Unisson : le groove de base reste')
s = Sim(path, pers=0, fills=0, chat=0, human=0, varia=0, react=0, lmask=1); s.master(8); table(s, 0, {6, 13, 22, 29}); s.run_beats(4 * 6)
check(kicks(s, 6)[2:] == kb[2:], 'Reaction 0 : rien ne change')
s = Sim(path, pers=0, fills=0, chat=0, human=0, varia=0, react=100, lmask=2); s.master(8); table(s, 0, {6, 13, 22, 29}); s.run_beats(4 * 6)
check(kicks(s, 6)[2:] == kb[2:], 'looper pas choisi (L2 au lieu de L1) : rien ne change')
hit = [k for k in kb[2] if k > 0]
s = Sim(path, pers=0, fills=0, chat=0, human=0, varia=0, react=100, lmask=1, kmode=1); s.master(8)
table(s, 0, set(hit) | set(k + 16 for k in hit)); s.run_beats(4 * 6)
kc = kicks(s, 6)
print('    Complement (attaques graves sur', hit, ') :', kc[2], kc[3])
check(all(k not in kc[2] for k in hit) and 0 in kc[2], 'Complement : la grosse caisse laisse la place (garde le 1)')
check(kc[2] == [0], 'Complement : aigus reguliers = pas de Bavard auto (pas de grosse caisse en plus)')
s = Sim(path, pers=0, fills=0, chat=50, human=0, varia=0, react=100, lmask=1); s.master(8); table(s, 0, {0, 8}, silent=(1,)); s.run_beats(4 * 8)
g = grid(s, 0, 8)
tb_ = [b for b in range(2, 8) if any(n in g.get(b, {}) for n in (50, 47, 43))]
print('    boucle muette sur la 2e mesure du cycle : mesures avec toms', tb_)
check(all(b % 2 == 1 for b in tb_) and len(tb_) >= 2, 'fill quand les boucles se taisent (mesures muettes du cycle)')
hi_busy = [0.3 if k < 16 else 0.01 for k in range(32)]
s = Sim(path, pers=0, fills=0, chat=50, human=0, varia=0, react=100, lmask=1); s.master(8); table(s, 0, {0}, highs=hi_busy); s.run_beats(4 * 8)
g = grid(s, 0, 8)
nb_ = lambda b: sum(len(v) for v in g.get(b, {}).values())
print('    Bavard auto : notes par mesure (aigus charges sur les mesures paires)', [nb_(b) for b in range(2, 8)])
check(nb_(2) + nb_(4) + nb_(6) > nb_(3) + nb_(5) + nb_(7), 'Bavard auto : plus de notes quand les aigus des boucles sont charges')
print('13) Synchro Host du MSV3 (7 dec.) : joue comme avec un maitre')
s = Sim(path, pers=0, fills=0, chat=50, human=0, varia=0, lmask=1, react=50)
g = s.m.GM; mlen_h = int(round(4 * 0.5 * SR)); g[0] = 2; g[1] = 0; g[2] = mlen_h; g[3] = 12345
s.run_beats(4)
check(len(s.ons()) == 0, 'Host engage, REAPER arrete au depart : silence (%d notes)' % len(s.ons()))
s.reaper = True; s.rbeat = 0.0; t0 = s.t; s.run_beats(16)
on_h = [(t, n, v) for (t, n, v) in s.ons() if t >= t0]
offh = [abs(((t - t0) / (SR * 0.5)) * 4 - round(((t - t0) / (SR * 0.5)) * 4)) for (t, n, v) in on_h]
check(len(on_h) > 30 and max(offh) * SR * 0.125 < 2, 'REAPER joue : sur la grille de REAPER (%d notes)' % len(on_h))
check(int(s.m.v_clk_kind) == 1, 'horloge suivie comme un maitre (clk_kind %d)' % int(s.m.v_clk_kind))
check(int(s.m.v_lst_on) == 1, 'ecoute des loopers active sous Host')
# Stop de REAPER : curseur revenu a 0, la batterie continue seule sans saut
s.reaper = False; s.m.v_play_state = 0.0; s.m.v_beat_position = 0.0; n1 = len(s.ons()); s.run_beats(8)
st_ = s.ons()[n1:]
offs = [abs(((t - t0) / (SR * 0.5)) * 4 - round(((t - t0) / (SR * 0.5)) * 4)) for (t, n, v) in st_]
check(len(st_) > 15 and max(offs) * SR * 0.125 < 2, 'Stop de REAPER : continue seule, meme grille (%d notes)' % len(st_))
s.m.v_run = 0.0; n1 = len(s.ons()); s.run_beats(4)
check(len(s.ons()) == n1, 'Marche coupee : silence')

print('14) Percussions (8 dec.)')
PERC = (70, 54, 63, 64, 56, 75, 60)
s = Sim(path, pers=11, fills=0, chat=50, human=0, varia=0); s.master(8); s.run_beats(4 * 4)
check(not any(n in PERC for (t, n, v) in s.ons()), 'Percussions a 0 : aucune note de percussion')
s = Sim(path, pers=11, perc=50, fills=0, chat=50, human=0, varia=0); s.master(8); s.run_beats(4 * 4)
g = grid(s, 0, 4)
check(g[1].get(70, set()) >= {0, 2, 4, 6, 8, 10, 12, 14}, 'Latin, Percussions 50 : shaker sur toutes les croches %s' % sorted(g[1].get(70, set())))
check(63 in g[1], 'Latin, Percussions 50 : conga aigue')
n50 = sum(1 for (t, n, v) in s.ons() if n in PERC)
s = Sim(path, pers=11, perc=100, fills=0, chat=50, human=0, varia=0); s.master(8); s.run_beats(4 * 4)
n100 = sum(1 for (t, n, v) in s.ons() if n in PERC)
check(n100 > n50, 'Percussions 100 : plus bavardes (%d -> %d notes)' % (n50, n100))
s = Sim(path, pers=11, perc=25, fills=0, chat=50, human=0, varia=0); s.master(8); s.run_beats(4 * 4)
n25 = sum(1 for (t, n, v) in s.ons() if n in PERC)
check(0 < n25 < n50, 'Percussions 25 : moins de notes (%d)' % n25)
s = Sim(path, pers=11, perc=50, pchan=11, fills=0, chat=50, human=0, varia=0); s.master(8); s.run_beats(4 * 4)
pa = [a for (t, a, b, c) in s.ev if 144 <= a < 160 and b in PERC]; da = [a for (t, a, b, c) in s.ev if 144 <= a < 160 and b not in PERC]
check(pa and all(a == 144 + 10 for a in pa) and da and all(a == 144 + 9 for a in da), 'canal des percussions : 11 (batterie reste sur 10)')
s = Sim(path, pers=18, perc=50, fills=0, chat=50, human=0, varia=0); s.master(8); s.run_beats(4 * 4)
rb = sorted(set(round(((t / (SR * 0.5)) % 1) * 6) / 6 for (t, n, v) in s.ons() if n == 56))
check(rb == [0, 1 / 3, 2 / 3], 'Afro-cubain : cloche en triolets %s' % rb)
s = Sim(path, pers=12, perc=60, fills=100, chat=50, human=0, varia=0, phr=0); s.master(8); s.run_beats(4 * 16)
fb = [b for b in range(16) if any(n in grid(s, 0, 16).get(b, {}) for n in (50, 47, 43))]
gg = grid(s, 0, 16)
check(fb and all(70 in gg[b] for b in fb), 'pendant les fills, le shaker continue')
check(fb and all(not (63 in gg[b] and any(st >= 12 for st in gg[b][63])) for b in fb if b % 4 == 3), 'congas : se taisent pendant les grands fills')
s = Sim(path, pers=20, perc=50, fills=0, chat=50, human=0, varia=0); lib_put(s, FUNK); s.master(8); s.run_beats(4 * 4)
check(any(n == 70 for (t, n, v) in s.ons()) and any(n == 36 for (t, n, v) in s.ons()), 'Style appris + percussions : le fichier joue et le shaker aussi')
s = Sim(path, pers=1, perc=50, fills=30, chat=50, human=100, loud=100, varia=50); s.master(8); s.run_beats(4 * 16)
vv = [v for (t, n, v) in s.ons()]
check(min(vv) >= 1 and max(vv) <= 127, 'velocites 1..127 avec percussions')
print('6) Humain : velocites et decalages bornes')
s = Sim(path, pers=3, fills=50, chat=100, human=100, loud=100, varia=50); s.master(8); s.run_beats(4 * 32)
vv = [v for (t, n, v) in s.ons()]
check(min(vv) >= 1 and max(vv) <= 127, 'velocites 1..127 (%d..%d)' % (min(vv), max(vv)))
print('\n%s' % ('TOUT OK' if not FAILS else '%d ECHEC(S)' % len(FAILS)))
