"""Beat Repeat module par LFO, pousse par le module (gmem 112000+i*60+21) : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tbr_push.py . v327.jsfx"""
import sys
exec(open('tbrmod.py', encoding='utf-8').read().split("cmd(1); step(secs(2.0))")[0])
G = 112000 + int(A.v_inst_idx) * 60
cmd(1); step(secs(2.0)); cmd(1); step(6)
chk(A.v_br_on == 0, 'boucle enregistree : BR off')
GM[G + 21] = 0.3 + 1; step(3); chk(A.v_br_on == 0, 'LFO 0,3 : reste off')
GM[G + 21] = 0.7 + 1; step(3); chk(A.v_br_on == 1, 'LFO 0,7 : ON')
chk(A.v_br_sl == 0, 'slider 78 pas reecrit (base du LFO gardee)')
GM[G + 21] = 0.9 + 1; step(3); chk(A.v_br_on == 1, 'LFO 0,9 : reste ON')
GM[G + 21] = 0.2 + 1; step(3); chk(A.v_br_on == 0, 'LFO 0,2 : OFF')
for k in range(6):
    v = 0.8 if k % 2 == 0 else 0.1
    GM[G + 21] = v + 1; step(2); chk(A.v_br_on == (1 if v > 0.5 else 0), 'LFO %.1f : %s' % (v, 'ON' if v > 0.5 else 'OFF'))
cmd(33); step(3); chk(A.v_br_on == 1, 'pad BR pendant le LFO (bas) : ON')
GM[G + 21] = 0.15 + 1; step(3); chk(A.v_br_on == 1, 'LFO toujours bas : le pad garde la main')
GM[G + 21] = 0.6 + 1; step(3); GM[G + 21] = 0.1 + 1; step(3); chk(A.v_br_on == 0, 'LFO repasse haut puis bas : OFF')
GM[G + 21] = 0; step(3); cmd(33); step(3); chk(A.v_br_on == 1, 'modulation retiree : pad normal')
print('RESULTAT', 'OK' if ok else 'ECHEC')
