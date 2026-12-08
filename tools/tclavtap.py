"""9 dec. : clavier a entree fixe (anneau gmem 147000). Usage : cd tools && python3 tclavtap.py <dossier temporaire>
Simule NU_Clavier (clavier 1 et 2) + 3 taps (IN1..IN3) : MIDI recu = file en memoire (mem 900000), MIDI envoye = mem 910000."""
import sys, importlib.util
sys.path.insert(0, '.')
import eel2py
D = sys.argv[1]
RECV = ("while (midirecv(o, m1, m2, m3)) (",
        "while (q_i < q_n ? ( o = qb[q_i*5]; m1 = qb[q_i*5+1]; m2 = qb[q_i*5+2]; m3 = qb[q_i*5+3]; midi_bus = qb[q_i*5+4]; q_i += 1; 1; ) : 0) (")
def load(path, tag, extra=()):
    code, _ = eel2py.translate(path, patches=[RECV] + list(extra), memn=1000000, gmemn=200000)
    fn = '%s/_gen_%s.py' % (D, tag); open(fn, 'w').write(code)
    sp = importlib.util.spec_from_file_location(tag, fn); m = importlib.util.module_from_spec(sp); sp.loader.exec_module(m); return m
SEND = ("midisend(ob[i * 4], ob[i * 4 + 1], ob[i * 4 + 2], ob[i * 4 + 3]);",
        "sb[s_n*3] = ob[i * 4 + 1]; sb[s_n*3+1] = ob[i * 4 + 2]; sb[s_n*3+2] = ob[i * 4 + 3]; s_n += 1;")
G = None
def mk(path, tag, extra=()):
    m = load(path, tag, extra)
    global G
    if G is None: G = m._gmem if hasattr(m, '_gmem') else None
    return m
import re
src = open('eel2py.py').read()
taps, kbs = [], []
for k in (1, 2, 3):
    m = load('../NowUndo/NU_MidiTap.jsfx', 'tap%d' % k, [SEND]); m.v_inst = float(k); taps.append(m)
for n in (1, 2):
    m = load('../NowUndo/NU_Clavier.jsfx', 'kb%d' % n); m.v_kb = float(n); kbs.append(m)
# gmem partage : tous les modules pointent sur le meme tableau
GNAME = "GM"
shared = getattr(taps[0], GNAME)
for m in taps[1:] + kbs: setattr(m, GNAME, shared)
MNAME = 'M'
T = [0.0]
for m in taps + kbs:
    m.v_srate = 48000.0; m.v_samplesblock = 128.0; m.v_qb = 900000.0; m.v_sb = 910000.0
    if hasattr(m, '_clock'): m._clock[0] = 0.0
    m.sec_init()
def block(kbmsgs=(), own=()):
    T[0] += 128 / 48000
    for m in kbs + taps:
        if hasattr(m, '_clock'): m._clock[0] = T[0]
    for n, m in enumerate(kbs):
        msgs = [x for x in kbmsgs if x[0] == n + 1]
        mem = getattr(m, MNAME)
        for i, (_, a, b, c) in enumerate(msgs): mem[900000 + i * 5:900000 + i * 5 + 5] = [0, a, b, c, 0]
        m.v_q_n = float(len(msgs)); m.v_q_i = 0.0
        m.sec_block()
    res = []
    for k, m in enumerate(taps):
        msgs = [x for x in own if x[0] == k + 1]
        mem = getattr(m, MNAME)
        for i, (_, a, b, c) in enumerate(msgs): mem[900000 + i * 5:900000 + i * 5 + 5] = [0, a, b, c, 0]
        m.v_q_n = float(len(msgs)); m.v_q_i = 0.0; m.v_s_n = 0.0
        m.sec_block()
        res.append([tuple(int(mem[910000 + j * 3 + q]) for q in range(3)) for j in range(int(m.v_s_n))])
    return res
fails = 0
def ck(c, msg):
    global fails
    print(("OK   " if c else "ECHEC") + " " + msg)
    if not c: fails += 1
def on_in(res): return [k + 1 for k, r in enumerate(res) if any(x[0] & 240 == 144 and x[2] > 0 for x in r)]
shared[6062] = 2.0            # entree selectionnee = IN2
shared[129911] = 3.0          # clavier 1 = toujours IN3
shared[129912] = 0.0          # clavier 2 = entree selectionnee
block(); block()
r = block([(1, 144, 60, 100)]); ck(on_in(r) == [3], "clavier 1 (fixe IN3), IN2 selectionnee : joue IN3 seulement %s" % on_in(r))
r = block([(1, 128, 60, 0)]); ck(any(x[:2] == (128, 60) for x in r[2]), "note-off du clavier 1 sur IN3")
shared[6062] = 0.0
r = block([(1, 144, 62, 90)]); ck(on_in(r) == [3], "aucune entree selectionnee : clavier 1 joue toujours IN3 %s" % on_in(r))
r = block([(2, 144, 64, 90)]); ck(on_in(r) == [], "clavier 2 (selection), rien de selectionne : rien %s" % on_in(r))
shared[6062] = 1.0
r = block([(2, 144, 65, 90)]); ck(on_in(r) == [1], "clavier 2 suit la selection (IN1) %s" % on_in(r))
r = block(own=[(2, 144, 67, 90)]); ck(on_in(r) == [], "MIDI propre de IN2 (bus 0), IN1 selectionnee : rien %s" % on_in(r))
r = block(own=[(1, 144, 67, 90)]); ck(on_in(r) == [1], "MIDI propre de IN1 selectionnee : joue %s" % on_in(r))
shared[129951] = 1.0
r = block(own=[(1, 144, 69, 90)]); ck(on_in(r) == [], "IN1 dont l'entree MIDI est un clavier coche : MIDI propre ignore %s" % on_in(r))
shared[129911] = 1.0
r = block([(1, 144, 70, 90)]); ck(on_in(r) == [1], "clavier 1 passe sur IN1 : joue IN1 %s" % on_in(r))
# 9 dec. (2) : MIDI de la piste (controleur choisi dans REAPER) : 129960+n = 1 joue, 2 se tait, 0 = entree selectionnee
shared[129951] = 0.0; shared[6062] = 1.0
shared[129962] = 1.0; shared[129963] = 2.0
r = block(own=[(2, 144, 72, 90), (3, 144, 72, 90)]); ck(on_in(r) == [2], "meme controleur sur IN2 / IN3 : seule IN2 (active) joue, sans etre selectionnee %s" % on_in(r))
shared[129962] = 2.0; shared[129963] = 1.0
r = block(own=[(2, 144, 74, 90), (3, 144, 74, 90)]); ck(on_in(r) == [3], "IN3 devient active : seule IN3 joue %s" % on_in(r))
r = block(own=[(2, 128, 72, 0)]); ck(any(x[:2] == (128, 72) for x in r[1]), "IN2 relache sa note tenue (note-off transmis)")
# 9 dec. : All Notes Off demande par le Launchpad (synthe active en page 2) : gmem 129970+n = compteur
def ano(res): return [k + 1 for k, r in enumerate(res) if sum(1 for x in r if x[0] & 240 == 176 and x[1] == 123) == 16 and sum(1 for x in r if x[0] & 240 == 176 and x[1] == 64 and x[2] == 0) == 16]
r = block(); ck(ano(r) == [], "sans demande : aucun All Notes Off %s" % ano(r))
shared[129972] += 1.0
r = block(); ck(ano(r) == [2], "IN2 activee en page 2 : son instrument recoit All Notes Off + sustain relache, les autres rien %s" % ano(r))
r = block(); ck(ano(r) == [], "une seule fois %s" % ano(r))
print("TOUT OK" if fails == 0 else "%d echec(s)" % fails)
