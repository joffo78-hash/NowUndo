"""Echo de la fraction BR (id 59, meme valeur) apres Beat Repeat ON : ne vole plus la cible de mlfo. cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 techo_brf.py"""
import sys
sys.argv = ['x', '.', 'v327.jsfx']
src = open('tbrmod.py', encoding='utf-8').read()
exec(src.split("chk(A.v_br_on == 0 and A.v_br_sl == 0")[0])
C = 112000 + int(A.v_inst_idx) * 60
def wr(i, v): GM[b + 180] = i; GM[b + 181] = v
cmd(33); step(3)
chk(GM[C + 13] == 98, 'pad Beat Repeat ON -> id 98 annonce (id=%s)' % GM[C + 13])
n0 = GM[C + 14]; q = A.v_loop_quant
wr(59, q); step(3)
chk(GM[C + 13] == 98 and GM[C + 14] == n0, 'echo de la fraction (meme valeur %s) -> cible reste BR (id=%s, compteur %s -> %s)' % (q, GM[C + 13], n0, GM[C + 14]))
wr(59, 3); step(3)
chk(GM[C + 13] == 59 and A.v_loop_quant == 3, 'vrai changement de fraction (1/4) -> id 59 annonce (id=%s)' % GM[C + 13])
wr(22, 1.5); step(3)
chk(GM[C + 13] == 22, 'autre reglage (Volume) toujours annonce (id=%s)' % GM[C + 13])
print('TOUT OK' if ok else 'ECHECS')
