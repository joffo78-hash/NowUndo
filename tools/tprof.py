"""Profil du @sample du looper (1er dec.) : nombre d'instructions EEL executees PAR ECHANTILLON, par ligne du JSFX et par fonction,
dans plusieurs situations (vide a l'arret, REC, lecture, overdub, pitch, slicer, cloud, MIDI). Mesure relative (lignes Python du banc
= instructions EEL), pas un temps CPU reel ; sert a trouver ce qui tourne pour rien.
cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tprof.py . v327.jsfx [top]"""
import sys, collections, re
import eel2py
eel2py.MARKS = True
src = open('tmidi.py').read()
exec(src[:src.index("GM[6011] = 7")].replace("load(path, 'tmidi')", "load(path, 'tprof')"))
TOP = int(sys.argv[3]) if len(sys.argv) > 3 else 12
GEN = '%s/_gen_tprof.py' % sys.argv[1]
JS = open(path, encoding='utf-8').read().split('\n')
# ligne du code genere -> ligne du JSFX (dernier "# @n" au-dessus, dans la meme fonction)
gmap = {}; cur = None
for i, l in enumerate(open(GEN).read().split('\n'), 1):
    s = l.strip()
    if l.startswith('def '): cur = None
    mm = re.match(r'# @(\d+)$', s)
    if mm: cur = int(mm.group(1))
    gmap[i] = cur
cnt = collections.Counter(); fcnt = collections.Counter(); IN = [False]
def lt(frame, ev, arg):
    if ev == 'line':
        cnt[gmap.get(frame.f_lineno)] += 1; fcnt[frame.f_code.co_name] += 1
    return lt
def gt(frame, ev, arg):
    return lt if (IN[0] and frame.f_code.co_filename.endswith('_gen_tprof.py')) else None
_ss = m.sec_sample
def ss():
    IN[0] = True
    try: _ss()
    finally: IN[0] = False
m.sec_sample = ss
RES = []
def measure(label, t=0.2):
    cnt.clear(); fcnt.clear(); n0 = N[0]
    sys.settrace(gt); secs(t); sys.settrace(None)
    ns = N[0] - n0; tot = sum(cnt.values()) / ns
    RES.append((label, tot))
    print('\n=== %s : %.0f instructions / echantillon (etat %d)' % (label, tot, int(m.v_state)))
    for ln, c in cnt.most_common(TOP):
        code = (JS[ln - 1].strip() if ln else '?')[:110]
        print('  %6.1f  L%-5s %s' % (c / ns, ln, code))
    print('  fonctions :', ', '.join('%s %.0f' % (f.replace('f_', ''), c / ns) for f, c in fcnt.most_common(8)))
step(2)
measure('VIDE, a l arret')
cmd(1); secs(0.1); measure('1er REC')
secs(1.5 - 0.3); cmd(1)
if m.v_state == 3: cmd(1)
secs(0.2); measure('LECTURE simple')
cmd(1); measure('OVERDUB'); cmd(1); secs(0.1)
bb = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
GM[bb + 181] = 7; GM[bb + 180] = 4; step(2); secs(0.2); measure('PITCH +7 (stretch)')
GM[bb + 181] = 0; GM[bb + 180] = 4; step(2); secs(0.2)
cmd(6); secs(0.6); measure('SLICER'); cmd(6); secs(0.2)
cmd(7); secs(0.3); measure('CLOUD'); cmd(7); secs(0.2)
cmd(3); secs(0.2); measure('ARRET avec une boucle')
print('\nRESUME :', ' | '.join('%s %.0f' % r for r in RES))
