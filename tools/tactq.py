"""Action Quantize (10 dec. 52). cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tactq.py . v327.jsfx"""
import sys, math, re, importlib.util
sys.path.insert(0, sys.argv[1])
import bench, eel2py
from bench import SR, BLK
path = sys.argv[2]
# midirecv simule : file d'evenements en 13 900 000 (status / d1 / d2)
MQ = 13900000
pat = [("qa_m = 127900000;", "qa_m = 13950000;"), ("mem_budget = 120000000;", "mem_budget = 12000000;"), ("cl_mem = 120000500;", "cl_mem = 11700000;"),
       ("frz_l = 120100000; frz_max = 3600000;", "frz_l = 11800000; frz_max = 1000000;"),
       ("while (midirecv(mo_off, mo_m1, mo_m2, mo_m3)) (",
        "while (mq_i < mq_n ? ( mo_off = 0; mo_m1 = %d[mq_i * 3]; mo_m2 = %d[mq_i * 3 + 1]; mo_m3 = %d[mq_i * 3 + 2]; mq_i += 1; 1; ) : 0) (" % (MQ, MQ, MQ))]
code, al = eel2py.translate(path, patches=pat)
fn = '%s/_gen_tactq.py' % sys.argv[1]; open(fn, 'w').write(code)
spec = importlib.util.spec_from_file_location('gen_tactq', fn); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
A = m; GM = m.GM; M = m.M
m.v_srate = float(SR); m.v_samplesblock = float(BLK); m.v_tempo = 120.0; m.v_ts_num = 4.0; m.v_play_state = 0.0
for mm in re.finditer(r'^slider\d+:([A-Za-z_][A-Za-z_0-9]*)=([-\d.]+)', open(path, encoding='utf-8').read(), re.M):
    setattr(m, 'v_' + mm.group(1).lower(), float(mm.group(2)))
T0 = 100.0; m._clock[0] = T0
m.v_manual_id = 1.0; m.sec_init(); m.sec_slider()
N = [0]
def step(k=1, ev=()):
    for j in range(k):
        n0 = N[0]; m._clock[0] = T0 + n0 / SR
        if j == 0 and ev:
            for q, (a, b, c) in enumerate(ev): M[MQ + q * 3] = a; M[MQ + q * 3 + 1] = b; M[MQ + q * 3 + 2] = c
            m.v_mq_n = float(len(ev)); m.v_mq_i = 0.0
        else: m.v_mq_n = 0.0; m.v_mq_i = 0.0
        m.sec_block()
        for i in range(BLK):
            n = n0 + i; m._clock[0] = T0 + n / SR
            x = 0.3 * math.sin(2 * math.pi * 220 * n / SR); m.v_spl0 = x; m.v_spl1 = x; m.sec_sample()
        N[0] = n0 + BLK
def cmd(c):
    b = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200; GM[b + 48] = c; step(2)
def par(i, v):
    b = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200; GM[b + 181] = v; GM[b + 180] = i; step(2)
def on(n): return (144, n, 100)
def off(n): return (128, n, 0)

def cmda(c, a):
    b = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200; GM[b + 49] = a; GM[b + 48] = c; step(2)
fails = 0
def chk(l, got, want):
    global fails
    ok = abs(got - want) < 1e-6
    if not ok: fails += 1
    print('OK  ' if ok else 'FAUX', l, got, '(attendu %s)' % want)
cmd(1); step(int(2.0 * SR / BLK)); cmd(1); step(4)
L = m.v_length
print('longueur boucle', L, 'etat', m.v_state)
def frac():
    return ((m.v_pos - m.v_eff_start) / m.v_eff_len) if m.v_eff_len > 0 else 0
def till(pred, maxblk):
    for k in range(maxblk):
        step(1)
        if pred(): return k + 1
    return -1
# 1. Instant = comportement normal
par(73, 0)
r0 = m.v_rev_on; cmd(4); chk('Instant : reverse bascule tout de suite', m.v_rev_on, 1.0 - r0)
cmd(4); chk('Instant : re-bascule', m.v_rev_on, r0)
# 2. 1/4 de cycle : le reverse attend la prochaine frontiere
par(73, 3); chk('act_q = 3 (1/4)', m.v_act_q, 3.0)
r0 = m.v_rev_on; cmd(4)
chk('1/4 : pas encore applique juste apres l appui', m.v_rev_on, r0)
n = till(lambda: m.v_rev_on != r0, int(2.5 * L / BLK))
f = frac()
print('   frontiere atteinte apres', n, 'blocs, fraction du cycle', round(f, 4))
ok = n > 0 and (min(abs(f * 4 - round(f * 4)), 1) < 0.08)
chk('1/4 : applique sur une frontiere de quart de cycle', 1.0 if ok else 0.0, 1.0)
cmd(4)  # annule (instant restant ?) : on remet l etat de depart avec une bascule differee
till(lambda: m.v_rev_on == r0, int(2.5 * L / BLK))
chk('1/4 : retour a l etat de depart', m.v_rev_on, r0)
# 3. 1 cycle : au prochain tour
par(73, 4); r0 = m.v_rev_on; cmd(4); chk('1 cycle : pas applique tout de suite', m.v_rev_on, r0)
till(lambda: m.v_rev_on != r0, int(2.5 * L / BLK)); f = frac()
chk('1 cycle : applique au debut du cycle (fraction ~0)', 1.0 if (f < 0.05 or f > 0.95) else 0.0, 1.0)
cmd(4); till(lambda: m.v_rev_on == r0, int(2.5 * L / BLK))
# 4. 2 cycles : jamais avant un tour complet, au plus 2 tours
par(73, 5); r0 = m.v_rev_on; cmd(4)
n = till(lambda: m.v_rev_on != r0, int(3.5 * L / BLK))
chk('2 cycles : applique (au plus 2 tours)', 1.0 if 0 < n <= int(2.2 * L / BLK) else 0.0, 1.0)
cmd(4); till(lambda: m.v_rev_on == r0, int(3.5 * L / BLK))
# 5. pas de pitch en attente
par(73, 3); m.v_pitch_scale = 0.0; m.v_pitch = 0.0
cmda(21, 12); chk('pitch +12 en attente (pitch inchange)', m.v_pitch, 0.0)
till(lambda: m.v_pitch != 0.0, int(2.5 * L / BLK)); chk('pitch +12 applique sur la frontiere', m.v_pitch, 12.0)
cmda(21, -12); till(lambda: m.v_pitch == 0.0, int(2.5 * L / BLK))
# 6. In externe en attente
par(73, 3); s0 = m.v_loop_start
b = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
GM[b + 161] = L * 0.25; GM[b + 160] = 1; step(2)
chk('In externe en attente : loop_start inchange', m.v_loop_start, s0)
n = till(lambda: m.v_loop_start != s0, int(2.5 * L / BLK))
chk('In externe applique a la frontiere', 1.0 if n > 0 else 0.0, 1.0)
GM[b + 161] = 0; GM[b + 160] = 4; step(3)   # pleine boucle (instant : on repasse a 0 d abord)
par(73, 0); GM[b + 160] = 4; step(3)
# 6b. masque des actions en attente (voyants) : 1 reverse, 2 pitch, 8 In / Out ; retombe a 0 une fois executees
par(73, 3); step(2); i_ = int(m.v_inst_idx)
cmd(4); chk('masque : reverse en attente = 1', GM[127100 + i_], 1.0)
cmda(21, 1); chk('masque : reverse + pitch = 3', GM[127100 + i_], 3.0)
till(lambda: GM[127100 + i_] == 0.0, int(3.5 * L / BLK)); chk('masque retombe a 0 quand tout est execute', GM[127100 + i_], 0.0)
cmda(21, -1); till(lambda: m.v_pitch == 0.0, int(3.5 * L / BLK)); par(73, 0)
# 6c. pitch / vitesse ABSOLUS (ids 3 / 4 / 69 / 74 / 75) quantises, derniere valeur gagne
B_ = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
par(73, 3); m.v_pitch = 0.0; step(2); par(69, 7); chk('knob pitch (id 69) : en attente (pitch inchange)', m.v_pitch, 0.0)
chk('retour publie = valeur EN ATTENTE (7)', GM[B_ + 4], 7.0)
# un controleur qui relit le retour et le reecrit (echo) ne doit rien changer
for k in range(6): par(69, GM[B_ + 4]); step(1)
chk('apres echos : toujours en attente', m.v_pitch, 0.0)
par(69, 9); par(69, 11); chk('derniere valeur gagne (retour = 11)', GM[B_ + 4], 11.0)
till(lambda: m.v_pitch != 0.0, int(2.5 * L / BLK)); chk('knob applique a la frontiere = derniere valeur', m.v_pitch, 11.0)
chk('retour = valeur reelle apres application', GM[B_ + 4], 11.0)
for k in range(4): par(69, GM[B_ + 4]); step(1)
step(int(2.5 * L / BLK)); chk('echos apres application : pas de boucle (pitch reste 11)', m.v_pitch, 11.0)
chk('file vide', GM[127100 + int(m.v_inst_idx)], 0.0)
par(69, 3); till(lambda: m.v_pitch == 3.0, int(2.5 * L / BLK)); chk('retour a 3', m.v_pitch, 3.0)
par(74, 7); par(74, 9); chk('rush pitch (id 74) : en attente', m.v_pitch, 3.0)
chk('masque pitch', GM[127100 + int(m.v_inst_idx)], 2.0)
till(lambda: m.v_pitch == 9.0, int(2.5 * L / BLK)); chk('pitch applique sur la frontiere = derniere valeur (9)', m.v_pitch, 9.0)
par(69, 2); par(69, 2); par(69, 4); step(int(1.5 * L / BLK)); chk('knob tenu : aucune boucle de rejeu (pitch = 4 apres 1,5 cycle)', m.v_pitch, 4.0); chk('knob tenu : file vide', GM[127100 + int(m.v_inst_idx)], 0.0)
par(74, 5); chk('rush pitch 5 (id 74) : en attente', m.v_pitch, 4.0)
till(lambda: m.v_pitch == 5.0, int(2.5 * L / BLK)); chk('rush pitch 5 applique sur la frontiere', m.v_pitch, 5.0)
par(75, 2); chk('rush speed 2 (id 75) : en attente', m.v_speed, 1.0)
till(lambda: m.v_speed == 2.0, int(2.5 * L / BLK)); chk('rush speed 2 applique sur la frontiere', m.v_speed, 2.0)
par(3, 1); chk('knob speed (id 3) : en attente', m.v_speed, 2.0)
till(lambda: m.v_speed == 1.0, int(2.5 * L / BLK)); chk('knob speed applique', m.v_speed, 1.0)
par(73, 0); par(74, 0); chk('Instant : id 74 immediat', m.v_pitch, 0.0)
par(75, 1); chk('Instant : id 75 immediat', m.v_speed, 1.0)
# 6d. autres actions de jeu : mute (37), cloud (7), slicer (6), beat repeat (33), warp (38), dub A/D (39)
par(73, 3)
for name, c, fn in (('mute 37', 37, lambda: m.v_lp_mute), ('cloud 7', 7, lambda: m.v_cloud_on), ('dub A/D 39', 39, lambda: m.v_dub_raw)):
    v0 = fn(); cmd(c); chk(name + ' en attente', fn(), v0)
    till(lambda: fn() != v0, int(2.5 * L / BLK)); chk(name + ' applique sur la frontiere', 1.0 if fn() != v0 else 0.0, 1.0)
    cmd(c); till(lambda: fn() == v0, int(3.5 * L / BLK)); chk(name + ' retour', fn(), v0)
# rec / dub (cmd 1) : bascule dub en attente
s0 = m.v_state; cmd(1); chk('REC / DUB sur boucle : en attente (etat inchange)', m.v_state, s0)
till(lambda: m.v_state != s0, int(3.5 * L / BLK)); chk('overdub entre sur la frontiere', 1.0 if m.v_state == 3.0 else 0.0, 1.0)
cmd(1); till(lambda: m.v_state == 2.0, int(3.5 * L / BLK)); chk('retour en lecture', m.v_state, 2.0)
par(73, 0)
# 6e. un 2e appui identique pendant l attente ANNULE l action en attente (pas d empilement)
par(73, 3); r0 = m.v_rev_on; cmd(4); chk('reverse en attente', GM[127100 + int(m.v_inst_idx)], 1.0)
cmd(4); chk('2e appui : annule (file vide)', GM[127100 + int(m.v_inst_idx)], 0.0)
step(int(2.5 * L / BLK)); chk('rien ne s est applique', m.v_rev_on, r0)
cmda(21, 1); cmda(21, 1); chk('pas de pitch : 2 appuis = 2 pas (pas d annulation)', GM[127100 + int(m.v_inst_idx)], 2.0)
till(lambda: m.v_pitch == 2.0, int(4.5 * L / BLK)); chk('2 pas appliques', m.v_pitch, 2.0)
step(2); chk('file vide ensuite', GM[127100 + int(m.v_inst_idx)], 0.0)
cmda(21, -1); cmda(21, -1); till(lambda: m.v_pitch == 0.0, int(4.5 * L / BLK)); par(73, 0)
# 7. repasser en Instant libere les actions en attente
par(73, 5); r0 = m.v_rev_on; cmd(4); chk('en attente (2 cycles)', m.v_rev_on, r0)
par(73, 0); step(2); chk('repasse en Instant : part tout de suite', m.v_rev_on, 1.0 - r0)
cmd(4); chk('retour etat de depart', m.v_rev_on, r0)
# 8. Clear avec une action en attente : abandonnee
par(73, 5); cmd(4); cmd(2); step(3)
r1 = m.v_rev_on; step(int(3.5 * L / BLK))
chk('Clear : l action en attente est abandonnee (reverse inchange)', m.v_rev_on, r1)
par(73, 3); step(2); chk('act_q publie en gmem 127000+i', GM[127000 + int(m.v_inst_idx)], 3.0)
par(73, 0); step(2); chk('act_q publie : retour Instant', GM[127000 + int(m.v_inst_idx)], 0.0)
# 9. One-Shot termine : la tete ne bouge plus, une action quantisee ne doit pas rester coincee (voyant bloque / file pleine)
par(73, 0); cmd(1); step(int(2.0 * SR / BLK)); cmd(1); step(4); L = m.v_length; cmd(18); step(int(1.2 * L / BLK))
till(lambda: m.v_one_shot_playing == 0.0, int(3.0 * L / BLK))
print('   os_on', m.v_os_on, 'playing', m.v_one_shot_playing, 'state', m.v_state)
par(73, 3); r0 = m.v_rev_on; cmd(4)
n = till(lambda: m.v_rev_on != r0 or GM[127100 + int(m.v_inst_idx)] == 0.0, int(3.0 * L / BLK))
chk('One-Shot arrete : l action ne reste pas coincee (file vide)', GM[127100 + int(m.v_inst_idx)], 0.0)
par(73, 0); cmd(45) if False else None
# 10. Bascule EXCLU (cmd 26 : depart arme en lecture) : le looper repart de son DEBUT, horloge reinitialisee
par(73, 0); cmd(2); step(4); cmd(1); step(int(2.0 * SR / BLK)); cmd(1); step(4); L = m.v_length
cmd(3); step(4); chk('arrete', m.v_state, 0.0)
m.v_pos = L * 0.6; m.v_clk_cyc = 5.0
M[int(m.v_part_sp) + int(m.v_active_part) - 1] = -1.0   # aucun repere de synchro : l armement part tout de suite
GM[0] = 0.0; GM[1] = 0.0
M[int(m.v_part_sp) + int(m.v_active_part) - 1] = -1.0
cmd(26); step(4)
chk('depart arme : en lecture', m.v_state, 2.0)
print('   pos apres depart', round(m.v_pos), 'clk_cyc', m.v_clk_cyc)
chk('repart du DEBUT (pas de la phase 60 %)', 1.0 if m.v_pos < L * 0.2 else 0.0, 1.0)
chk('compteur de cycles remis a 0', 1.0 if m.v_clk_cyc <= 1.0 else 0.0, 1.0)
# 11. (11 dec. 83) Multiply : la boucle s'allonge sans jamais reboucler -> en 1 / 2 / 4 cycles la file restait coincee (voyant qui clignote, actions suivantes instantanees)
par(73, 0); cmd(2); step(4); cmd(1); step(int(0.5 * SR / BLK)); cmd(1); step(4); L = m.v_length; cmd(13); step(10)
chk('Multiply en cours (etat 6)', m.v_state, 6.0)
for aq in (4, 5, 6):
    par(73, aq); cmd(21); q = int(m.v_qa_n)
    n = till(lambda: int(m.v_qa_n) == 0, int(40.0 * L / BLK))
    chk('Multiply, act_q %d : la file se vide (en %.1f cycles de la boucle de depart)' % (aq, n * BLK / L if n > 0 else -1), 1.0 if n > 0 else 0.0, 1.0)
    chk('Multiply, act_q %d : l action n est pas coincee, voyant eteint' % aq, GM[127100 + int(m.v_inst_idx)], 0.0)
    par(73, 0); step(4)
# 12. (11 dec. 83) Link P/S n'est PAS quantise (ni le Scaler) : instantane meme en Action Quantize
par(73, 0); step(2); cmd(2); step(4); cmd(1); step(int(0.5 * SR / BLK)); cmd(1); step(4)
for aq in (3, 5):
    par(73, aq); l0 = m.v_link_on; cmd(8)
    chk('Link P/S instantane (act_q %d)' % aq, m.v_link_on, 1.0 - l0)
    chk('Link P/S : rien en file (act_q %d)' % aq, float(m.v_qa_n), 0.0)
    cmd(8); par(70, 4); step(2); chk('Scaler change tout de suite (act_q %d)' % aq, m.v_pitch_scale, 4.0); chk('Scaler : rien en file', float(m.v_qa_n), 0.0); par(70, 0)
par(73, 0); step(2)
# 13. (11 dec. 84) journal des evenements (gmem 127400 + inst * 40) : mise en file, rejeu, refus
par(73, 0); step(2); cmd(2); step(4); cmd(1); step(int(0.5 * SR / BLK)); cmd(1); step(4); L = m.v_length
eb = 127400 + int(m.v_inst_idx) * 40; c0 = int(GM[eb])
par(73, 3); cmd(4); step(2)
chk('journal : 1 evenement (mise en file)', GM[eb] - c0, 1.0)
k = int(c0) % 12; chk('journal : code 1, cmd 4', GM[eb + 1 + k * 3] * 1000 + GM[eb + 2 + k * 3], 1004.0)
till(lambda: int(m.v_qa_n) == 0, int(2.0 * L / BLK))
chk('journal : le rejeu est note (code 4)', GM[eb + 1 + int(c0 + 1) % 12 * 3], 4.0)
c1 = int(GM[eb]); m.v_state = 7.0   # etat hors 2..6 : refus note avec l etat
cmd(4); chk('journal : refus qa_ok note (code 3)', GM[eb + 1 + int(c1) % 12 * 3], 3.0)
m.v_state = 2.0; par(73, 0); step(4)
# 14. (11 dec. 85) une boite parametre gardee occupee (+180 reecrit a chaque bloc) ne doit pas bloquer la file
par(73, 4); step(2); b14 = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
cmd(4); chk('boite occupee : reverse en file', float(m.v_qa_n), 1.0)
for _ in range(int(2.5 * L / BLK)):
    GM[b14 + 181] = 0.5; GM[b14 + 180] = 5; step(1)
chk('boite occupee : la file se vide quand meme', float(m.v_qa_n), 0.0)
GM[b14 + 180] = 0; step(2); par(73, 0); step(4)
# 15. (12 dec. 87) MODULATION / automation de REAPER (slider ecrit hors du JSFX) : mise en file, appliquee a la frontiere
par(73, 4); step(2); cmd(0) if False else None
p0 = float(m.v_pitch); s0 = float(m.v_speed)
m.v_pitch = p0 + 5.0; step(1)
chk('modulation pitch : la valeur tenue reste', float(m.v_pitch), p0)
chk('modulation pitch : en file', float(m.v_qa_n), 1.0)
for k in range(20):
    m.v_pitch = p0 + 5.0 + 0.1 * k; step(1)       # le LFO ecrit a chaque bloc : une seule entree (derniere valeur gagne)
chk('modulation pitch : toujours 1 entree', float(m.v_qa_n), 1.0)
till(lambda: int(m.v_qa_n) == 0, int(2.5 * L / BLK))
chk('modulation pitch : appliquee a la frontiere (derniere valeur)', abs(float(m.v_pitch) - (p0 + 6.9)) < 0.2 and 1.0 or 0.0, 1.0)
m.v_speed = 1.5; step(1)
chk('modulation vitesse : la valeur tenue reste', float(m.v_speed), s0)
till(lambda: int(m.v_qa_n) == 0, int(2.5 * L / BLK))
chk('modulation vitesse : appliquee', float(m.v_speed), 1.5)
par(73, 0); step(2); m.v_pitch = 0.0; m.v_speed = 1.0; step(4)
par(73, 0); step(2); m.v_pitch = 3.0; step(2)
chk('Instant : la modulation passe tout de suite', float(m.v_pitch), 3.0)
m.v_pitch = 0.0; step(4)
# 16. (12 dec. 88) modulation de TOUS les reglages continus (mix, feedback, cloud, out vol...) : en file, appliquee a la frontiere
par(73, 4); step(2)
for nm, val in (('mix', 0.3), ('feedback', 0.5), ('cloud_density', 0.9), ('out_vol', 0.4), ('br_mix', 0.2)):
    h = float(getattr(m, 'v_' + nm)); setattr(m, 'v_' + nm, val); step(1)
    chk('modulation %s : la valeur tenue reste' % nm, float(getattr(m, 'v_' + nm)), h)
chk('modulation : 5 reglages en file', float(m.v_qa_n), 5.0)
for k in range(10):
    m.v_feedback = 0.5 + 0.01 * k; step(1)
chk('modulation : une entree par reglage (feedback fusionne)', float(m.v_qa_n), 5.0)
till(lambda: int(m.v_qa_n) == 0, int(2.5 * L / BLK))
for nm, val in (('mix', 0.3), ('feedback', 0.59), ('cloud_density', 0.9), ('out_vol', 0.4), ('br_mix', 0.2)):
    chk('modulation %s : appliquee' % nm, float(getattr(m, 'v_' + nm)), val)
par(73, 0); step(2); m.v_mix = 0.7; step(2)
chk('Instant : la modulation de mix passe tout de suite', float(m.v_mix), 0.7)
m.v_mix = 1.0; m.v_feedback = 1.0; m.v_cloud_density = 0.5; m.v_out_vol = 1.0; m.v_br_mix = 1.0; step(4)
# 17. (12 dec. 89) cmd 56 / 57 : retour immediat sur un looper ARRETE (EXCLU), depuis le DEBUT (et non en phase avec l'horloge)
for c17, st17 in ((56, 2.0), (57, 3.0)):
    par(73, 0); step(2); cmd(2); step(4); cmd(1); step(int(0.5 * SR / BLK)); cmd(1); step(4)
    step(37); cmd(3); step(2)
    b17 = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
    GM[b17 + 48] = c17; step(2)
    chk('cmd %d : etat voulu' % c17, float(m.v_state), st17)
    chk('cmd %d : repart du debut' % c17, 1.0 if float(m.v_pos) < 1500 else 0.0, 1.0)
    cmd(2); step(4)
# 18. (12 dec. 90) EXCLU : le moment de bascule = fin de cycle du looper EN ROUTE (son propre cycle, pas le maitre)
par(73, 0); step(2); cmd(2); step(4); cmd(1); step(int(0.5 * SR / BLK)); cmd(1); step(4); L18 = m.v_length
b18 = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
cnt = 128000 + int(m.v_inst_idx) * 3 + (int(m.v_active_part) - 1); c0 = GM[cnt]
GM[b18 + 49] = 1; GM[b18 + 48] = 25; step(2)
chk('cmd 25 arg 1 : toujours en route (arme)', float(m.v_state), 2.0)
till(lambda: float(m.v_state) == 0.0, int(1.5 * L18 / BLK))
chk('cmd 25 arg 1 : arrete sur SON cycle (moins d une boucle)', float(m.v_state), 0.0)
chk('cmd 25 arg 1 : arret publie (compteur)', GM[cnt] - c0, 1.0)
# looper qui suit un autre : part quand le compteur du looper 2 (index 1) change, depuis le debut
src_cnt = 128000 + 1 * 3 + (int(m.v_active_part) - 1)
GM[b18 + 49] = 2; GM[b18 + 48] = 26; step(2)
step(30); chk('cmd 26 arg 2 : attend (looper 2 toujours en route)', float(m.v_state), 0.0)
GM[src_cnt] += 1; step(3)
chk('cmd 26 arg 2 : part quand le looper 2 s arrete', float(m.v_state), 2.0)
chk('cmd 26 arg 2 : depuis le debut', 1.0 if float(m.v_pos) < 2000 else 0.0, 1.0)
cmd(2); step(4)
# 19. (12 dec. 91) cmd 58 : REC arme sur looper VIDE, part quand le looper en route (2) s arrete a la fin de son cycle
par(73, 0); step(2); cmd(2); step(4)
b19 = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
src19 = 128000 + 1 * 3 + (int(m.v_active_part) - 1)
GM[b19 + 49] = 2; GM[b19 + 48] = 58; step(2)
step(30); chk('cmd 58 : attend (looper 2 toujours en route)', float(m.v_state), 0.0)
GM[src19] += 1; step(3)
chk('cmd 58 : REC demarre quand le looper 2 s arrete', 1.0 if float(m.v_state) in (1.0, 7.0, 8.0) else 0.0, 1.0)
cmd(2); step(4)
# 20. (12 dec. 93) depart depuis le debut (56 / 57 et departs armes) : l'horloge VIVANTE master_pos1 repart a 0 et reste coherente avec la tete
for c20 in (56, 57):
    par(73, 0); step(2); cmd(2); step(4); cmd(1); step(int(0.5 * SR / BLK)); cmd(1); step(4)
    step(37); cmd(3); step(2)
    b20 = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
    GM[b20 + 48] = c20; step(2)
    chk('cmd %d : horloge vivante (master_pos1) repartie de 0' % c20, 1.0 if float(m.v_master_pos1) < 2000 else 0.0, 1.0)
    chk('cmd %d : horloge et tete coherentes (ecart < 1 bloc)' % c20, 1.0 if abs(float(m.v_master_pos1) - float(m.v_pos)) < 1024 else 0.0, 1.0)
    cmd(2); step(4)
# 21. (12 dec. 94) arret sur SON cycle : coupe AVANT le bouclage (pas d amorce du debut de boucle)
par(73, 0); step(2); cmd(2); step(4); cmd(1); step(int(0.5 * SR / BLK)); cmd(1); step(4); L21 = m.v_length
b21 = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
GM[b21 + 49] = 1; GM[b21 + 48] = 25
wrapped_playing = 0; pprev = float(m.v_pos); stopped21 = 0; last_pos = pprev
for _ in range(int(2.2 * L21 / BLK)):
    step(1)
    if float(m.v_state) == 0.0: stopped21 = 1; break
    if float(m.v_pos) < pprev - L21 * 0.5: wrapped_playing = 1
    pprev = float(m.v_pos); last_pos = pprev
chk('arret propre : il s arrete', float(stopped21), 1.0)
chk('arret propre : jamais bouclé en lecture avant l arret (pas d amorce)', float(wrapped_playing), 0.0)
chk('arret propre : coupe dans le dernier bloc du cycle', 1.0 if last_pos > L21 - 3 * BLK else 0.0, 1.0)
cmd(2); step(4)
print('TOUT OK' if fails == 0 else '%d ECHEC(S)' % fails)
