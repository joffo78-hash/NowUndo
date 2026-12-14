"""Apprentissage des styles du batteur NU_Drummer.jsfx (6 dec. 2026).

python3 drum_learn.py <dossier groove (avec info.csv)> <dossier de sortie>

Lit le Groove MIDI Dataset (Magenta, CC BY 4.0 : https://magenta.withgoogle.com/datasets/groove) et ecrit un fichier de
style par genre (texte, UN nombre par ligne, lu par le JSFX avec file_var ; la disposition ci-dessous est
logique, les nombres sont ecrits les uns sous les autres) :

  1                                   version
  nseg nbars nfill nev                nombres
  nseg x : premiere_mesure nb_mesures densite bpm      (segments de 4 mesures consecutives d'un meme fichier, tries
                                                        par densite croissante : Discret -> Bavard)
  nbars x : premier_evenement nb_evenements
  nfill x : premier_evenement nb_evenements densite     (une mesure de fill, triee par densite croissante)
  nev x : position voix velocite      (position en temps dans la mesure, -0.125..4 ; une note jouee juste avant le 1
                                       appartient a la mesure suivante, en position negative)

Voix : 0 grosse caisse, 1 caisse claire, 2 fantome (caisse claire douce), 3 charley ferme, 4 ouvert, 5 pied, 6 ride,
7 crash, 8 tom aigu, 9 tom medium, 10 tom basse, 11 rim (cross stick).
"""
import csv, os, sys, struct, random

# notes Roland TD-11 du dataset -> voix du batteur
MAP = {36: 0, 38: 1, 40: 1, 37: 11, 42: 3, 22: 3, 46: 4, 26: 4, 44: 5, 51: 6, 59: 6, 53: 6,
       49: 7, 55: 7, 57: 7, 52: 7, 48: 8, 50: 8, 47: 9, 45: 9, 43: 10, 58: 10}
GHOST = 40          # caisse claire plus douce = fantome
SEG = 4             # mesures par segment
MAX_SEG = 120       # segments par style (au plus)
MAX_FILL = 240
NAMES = {'rock': 'Rock', 'funk': 'Funk', 'jazz': 'Jazz', 'latin': 'Latin', 'hiphop': 'Hip-hop', 'soul': 'Soul',
         'afrobeat': 'Afrobeat', 'afrocuban': 'Afro-cubain', 'neworleans': 'Nouvelle-Orleans', 'pop': 'Pop',
         'punk': 'Punk', 'reggae': 'Reggae', 'dance': 'Dance', 'country': 'Country', 'gospel': 'Gospel',
         'blues': 'Blues', 'highlife': 'Highlife', 'middleeastern': 'Moyen-Orient'}
# styles sans fills : fills empruntes a un style proche
FILL_FROM = {'afrobeat': 'afrocuban', 'blues': 'rock', 'dance': 'pop', 'highlife': 'afrocuban', 'middleeastern': 'latin'}


def vlq(b, i):
    v = 0
    while True:
        c = b[i]; i += 1; v = (v << 7) | (c & 127)
        if c < 128: return v, i


def read_midi(path):
    b = open(path, 'rb').read()
    if b[:4] != b'MThd': raise ValueError('pas un fichier MIDI')
    fmt, ntr, div = struct.unpack('>HHH', b[8:14])
    i = 8 + struct.unpack('>I', b[4:8])[0]
    notes = []
    for _ in range(ntr):
        if b[i:i + 4] != b'MTrk': break
        ln = struct.unpack('>I', b[i + 4:i + 8])[0]; j = i + 8; end = j + ln; t = 0; rs = 0
        while j < end:
            d, j = vlq(b, j); t += d
            st = b[j]
            if st == 0xFF:
                l, k = vlq(b, j + 2); j = k + l; continue
            if st in (0xF0, 0xF7):
                l, k = vlq(b, j + 1); j = k + l; continue
            if st & 0x80: rs = st; j += 1
            hi = rs & 0xF0
            if hi in (0xC0, 0xD0): j += 1; continue
            d1, d2 = b[j], b[j + 1]; j += 2
            if hi == 0x90 and d2 > 0: notes.append((t / div, d1, d2))
        i = end
    return sorted(notes)


def to_bars(notes):
    """notes (temps, note, velocite) -> {mesure: [(position, voix, velocite)]}"""
    bars = {}
    for (bt, n, v) in notes:
        if n not in MAP: continue
        voice = MAP[n]
        if voice == 1 and v < GHOST: voice = 2
        slot = int(bt * 4 + 0.5)              # double-croche la plus proche (un coup juste avant le 1 = mesure suivante)
        bar = slot // 16
        pos = round(bt - bar * 4, 3)
        bars.setdefault(bar, []).append((pos, voice, v))
    for k in bars: bars[k].sort()
    return bars


def learn(root, out):
    rows = list(csv.DictReader(open(os.path.join(root, 'info.csv'), encoding='utf-8')))
    rnd = random.Random(1)
    beats = {}; fills = {}
    for x in rows:
        if x['time_signature'] != '4-4': continue
        st = x['style'].split('/')[0]
        notes = read_midi(os.path.join(root, x['midi_filename']))
        bars = to_bars(notes)
        if not bars: continue
        if x['beat_type'] == 'fill':
            # derniere mesure qui a des notes avant sa fin (le crash d'arrivee sur le 1 suivant n'en fait pas partie)
            full = [k for k in sorted(bars) if any(p < 3.875 for (p, _, _) in bars[k]) and len(bars[k]) >= 3]
            if full:
                k = full[-1]
                ev = [e for e in bars[k] if e[0] < 3.97]
                fills.setdefault(st, []).append(ev)
        else:
            nb = max(bars) + 1
            segs = []
            for s0 in range(0, nb - SEG + 1, SEG):
                seg = [bars.get(s0 + k, []) for k in range(SEG)]
                if all(len(b) >= 4 for b in seg): segs.append(seg)
            rnd.shuffle(segs)
            if segs: beats.setdefault(st, []).append([(seg, float(x['bpm'])) for seg in segs])
    os.makedirs(out, exist_ok=True)
    report = []
    for st in sorted(beats):
        # a tour de role dans chaque fichier (varier batteurs et morceaux), jusqu'a MAX_SEG
        per = beats[st]; segs = []; k = 0
        while len(segs) < MAX_SEG and any(k < len(p) for p in per):
            for p in per:
                if k < len(p) and len(segs) < MAX_SEG: segs.append(p[k])
            k += 1
        segs.sort(key=lambda s: sum(len(b) for b in s[0]) / SEG)
        fl = list(fills.get(st) or fills.get(FILL_FROM.get(st, ''), []))
        if len(fl) > MAX_FILL:
            rnd.shuffle(fl); fl = fl[:MAX_FILL]
        fl.sort(key=len)
        ev = []; bar_tab = []; seg_tab = []; fill_tab = []
        for seg, bpm in segs:
            seg_tab.append((len(bar_tab), SEG, round(sum(len(b) for b in seg) / SEG, 2), bpm))
            for b in seg:
                bar_tab.append((len(ev), len(b))); ev += b
        for f in fl:
            fill_tab.append((len(ev), len(f), len(f))); ev += f
        lines = ['1', '%d %d %d %d' % (len(seg_tab), len(bar_tab), len(fill_tab), len(ev))]
        lines += ['%d %d %g %g' % s for s in seg_tab]
        lines += ['%d %d' % b for b in bar_tab]
        lines += ['%d %d %d' % f for f in fill_tab]
        lines += ['%g %d %d' % e for e in ev]
        name = NAMES.get(st, st)
        with open(os.path.join(out, name + '.txt'), 'w', encoding='ascii', newline='\n') as fh:
            # 6 dec. : UN nombre par ligne (file_var de REAPER lit un nombre par ligne en mode texte)
            fh.write('\n'.join(x for ln in lines for x in ln.split()) + '\n')
        report.append((name, len(seg_tab), len(bar_tab), len(fill_tab), len(ev)))
    return report


if __name__ == '__main__':
    for r in learn(sys.argv[1], sys.argv[2]):
        print('%-18s %4d segments  %4d mesures  %4d fills  %6d notes' % r)
