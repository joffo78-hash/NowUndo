"""In / Out pousses par le module (gmem 112000+i*60+19/20) : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tio_push.py . v327.jsfx"""
import sys
exec(open('tio.py', encoding='utf-8').read().split("step(2); print('looper vide")[0])
G = 112000 + int(A.v_inst_idx) * 60
step(2); cmd(1); step(secs(2.0)); cmd(1); step(6); show('boucle enregistree')
ok = True
for v in (80, 70, 60, 55, 65):
    GM[G + 19] = v + 1.0; step(2); show('module pousse Out = %d' % v)
    ok &= abs(A.v_loop_start + A.v_loop_width - v / 100 * A.v_length) < 0.02 * A.v_length
    ok &= abs(A.v_io_out_pct - 100) < 0.01      # le slider n'est PAS reecrit (base du LFO gardee)
GM[G + 20] = 20 + 1.0; step(2); show('module pousse In = 20')
ok &= abs(A.v_loop_start - 0.2 * A.v_length) < 0.02 * A.v_length
GM[b + 162] = 0.9 * A.v_length; GM[b + 160] = 2; step(3); show('Twister : Out = 90 % (module fige)')
ok &= abs(A.v_loop_start + A.v_loop_width - 0.9 * A.v_length) < 0.02 * A.v_length
GM[G + 19] = 50 + 1.0; step(2); show('module pousse Out = 50')
ok &= abs(A.v_loop_start + A.v_loop_width - 0.5 * A.v_length) < 0.02 * A.v_length
GM[G + 19] = 0; GM[G + 20] = 0; step(5); show('modulation retiree (0)')
ok &= abs(A.v_loop_start + A.v_loop_width - 0.5 * A.v_length) < 0.02 * A.v_length
print('RESULTAT', 'OK' if ok else 'ECHEC')
