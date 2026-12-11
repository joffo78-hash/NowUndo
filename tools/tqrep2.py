"""30 nov. : Replace (sans Auto) en Slicer ecrit bien. Usage : cd tools && python3 tqrep2.py . [frac] [rnd] [trans] [rev] [all] [lat]
frac = vitesse 0.9997 (longueur de fragment non entiere : la file restait bloquee avant le correctif)."""
import sys, math
sys.path.insert(0, '.')
import bench
from bench import *
path=__import__('os').environ.get('JS','v327.jsfx')
VAR=sys.argv[2:]
A=load(path,'tqr2'); bench.jsfx_path_of[A]=path; GM=A.GM
MODE=['drums']
def sig(k):
    if MODE[0]=='drums': return sig_drums(k)
    if MODE[0]=='sine': return 0.4*math.sin(k*0.03)
    return 0.0
class R(Run):
    def __init__(s,m,sg,i):
        bench.jsfx_path_of[m]=path; Run.__init__(s,m,sg); m.v_manual_id=float(i); m.sec_init(); m.sec_slider()
ra=R(A,sig,1)
def step(nb=1): ra.run(BLK*nb)
def base(): return 1000+int(A.v_inst_idx)*600+(int(A.v_active_part)-1)*200
def cmd(c): GM[base()+48]=c; step(1)
cmd(1); step(int(1.0*SR/BLK)); cmd(1); MODE[0]='none'; step(40)
A.v_src_auto=0; A.v_slider56=0; A.v_slicer_src=1; A.v_slider31=1
if 'rnd' in VAR: A.v_slicer_mode=0; A.v_slider13=0
else: A.v_slicer_mode=1; A.v_slider13=1
if 'lat' in VAR: GM[955]=2000
if 'trans' in VAR: A.v_slicer_src=0; A.v_slider31=0; A.v_src_auto=1; A.v_slider56=1
if 'frac' in VAR: A.v_speed=0.9997; A.v_slider1=0.9997
if 'rev' in VAR: A.v_rev_on=1
if 'all' in VAR: A.v_slicer_mode=5; A.v_slider13=5
cmd(6); step(int(1.0*SR/BLK))
print('dens', A.v_dens_occ, 'lat', A.v_lat_samps, 'state', A.v_state, 'pm', A.v_play_mode, 'tc', A.v_trans_count)
L=int(A.v_length); b=int(A.v_left_buf); before=[A.M[b+k] for k in range(L)]
MODE[0]='sine'; cmd(9); print('state after 9', A.v_state); step(int(0.3*SR/BLK)); q=int(A.v_sq_q); print([A.M[q+i] for i in range(16)], A.v_sl_lo, A.v_sl_hi, A.v_sq_sz); step(int(1.2*SR/BLK)); print('qt',A.v_sq_qt,'qh',A.v_sq_qh); cmd(9); MODE[0]='none'; step(int(0.3*SR/BLK))
b2=int(A.v_left_buf); print('buf',b,b2); after=[A.M[b2+k] for k in range(L)]
print('changed samples', sum(1 for k in range(L) if abs(after[k]-before[k])>1e-6), 'of', L)
print('file traitee :', 'OK' if A.v_sq_qh == A.v_sq_qt else 'FAIL (bloquee)')
