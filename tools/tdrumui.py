# 8 dec. : banc de la FENETRE du batteur (NU_Drummer @gfx) : clics simules sur les menus, barres, boutons, style appris < >.
# Les chaines et le dessin ne sont pas simules (0) : on verifie les reglages ecrits. Usage : python tdrumui.py <tools> <NU_Drummer.jsfx>
import sys, os, re, importlib.util
HERE = sys.argv[1]; sys.path.insert(0, HERE)
import eel2py
path = sys.argv[2]
FAILS = []
def check(c, m):
    print(('  ok   ' if c else '  FAIL ') + m)
    if not c: FAILS.append(m)
src = open(path, encoding='utf-8').read().replace('\r\n', '\n')
tmp = os.path.join(HERE, '_drumui_src.jsfx'); open(tmp, 'w', encoding='utf-8').write(src)
for k, v in {'gfx_showmenu': '_menu', 'strcpy_fromslider': '_sfs', 'strlen': '_strlen', 'sliderchange': '_zero',
             'slider_automate': '_zero', 'gfx_measurestr': '_zero'}.items(): eel2py.BUILTIN[k] = v
code, al = eel2py.translate(tmp, sections_wanted=('init', 'slider', 'block', 'gfx'), memn=800000, gmemn=210000)
fn = os.path.join(HERE, '_gen_drumui.py'); open(fn, 'w').write(code)
spec = importlib.util.spec_from_file_location('gen_drumui', fn); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
NFILES = 18
st = {'menu': 0, 'menus': 0}
def menu(x): st['menus'] += 1; return float(st['menu'])
m._menu = menu
m._sfs = lambda a, b: 0.0
m._strlen = lambda a: 0.0 if m.v_slider19 >= NFILES else 5.0   # nom vide apres le dernier fichier
m._zero = getattr(m, '_zero', lambda *a: 0.0)
for mm in re.finditer(r'^slider(\d+):([A-Za-z_][A-Za-z_0-9]*)=([-\d.]+)', src, re.M):
    setattr(m, 'v_' + mm.group(2).lower(), float(mm.group(3)))
m.v_slider19 = 5.0
m.v_srate = 48000.0; m.v_samplesblock = 128.0; m.v_tempo = 120.0; m.v_ts_num = 4.0
m.v_gfx_w = 760.0; m.v_gfx_h = 540.0
m.sec_init(); m.sec_slider(); m.sec_block()
def frame(x=0, y=0, cap=0):
    m.v_mouse_x = float(x); m.v_mouse_y = float(y); m.v_mouse_cap = float(cap); m.sec_gfx()
def click(x, y, cap=1):
    frame(x, y, cap); frame(x, y, 0)
frame()
# Personnalite : colonne 1, ligne 0 (uy = 50), boite a x 10 + 104
for item, want in [(9, 8), (21, 20), (1, 0), (16, 15)]:
    st['menu'] = item; click(150, 58); m.sec_block()
    check(int(m.v_pers) == want and int(m.v_pp) == (want if want != 20 else int(m.v_pp)), 'menu Personnalite : element %d -> pers %d (lu %d)' % (item, want, m.v_pers))
st['menu'] = 0; click(150, 58)
check(int(m.v_pers) == 15, 'menu ferme sans choix : rien ne change')
# barre Bavard (ligne 1 : y 71..91), de x 114 a 114 + 92
click(114 + 46, 80); check(abs(m.v_chat - 50) <= 2, 'barre Bavard : clic au milieu -> %g' % m.v_chat)
click(114 + 46, 80, 2); check(m.v_chat == 40, 'clic droit -> defaut 40')
frame(114, 80, 1); frame(114 + 92, 80, 1); frame(114 + 92, 80, 0); check(m.v_chat == 100, 'glisser jusqu au bout -> 100')
# Marche
r0 = m.v_run; click(262 + 30, 58); check(m.v_run == 1 - r0, 'bouton Marche bascule')
click(262 + 30, 58)
click(262 + 82 + 30, 58); check(m.v_fill_req == 1, 'bouton Fill !')
# style appris > et < (ligne 4 de la colonne 2 : y 134)
m.v_pers = 20.0; m.sec_block()
y4 = 50 + 21 * 4 + 8; xr = 262 + 240 - 10; xl = 262 + 104 + 10
click(xr, y4); frame(); m.sec_block(); check(int(m.v_slider19) == 6, 'style appris > : fichier suivant (6)')
m.v_slider19 = float(NFILES - 1); frame(xr, y4, 1); check(m.v_lf_probe == 1, 'apres le dernier : essai en cours')
m.sec_block(); check(m.v_lib_file != m.v_slider19, 'pendant l essai, pas de chargement')
frame(); check(int(m.v_slider19) == 0 and m.v_lf_probe == 0, 'apres le dernier : retour au premier (0)')
click(xl, y4); check(int(m.v_slider19) == NFILES - 1, 'style appris < depuis le premier : dernier fichier (%d)' % m.v_slider19)
click(xl, y4); check(int(m.v_slider19) == NFILES - 2, 'style appris < : precedent')
# onglet Notes MIDI : grosse caisse (y 80)
click(760 - 100 + 40, 34); check(m.v_ui_page == 1, 'onglet Notes MIDI')
click(10 + 104 + 92 * 0 + 1, 88); check(m.v_n_k <= 2, 'note grosse caisse : clic a gauche -> %g' % m.v_n_k)
click(10 + 104 + 50, 88, 2); check(m.v_n_k == 36, 'clic droit -> 36')
click(760 - 196 + 40, 34); check(m.v_ui_page == 0, 'retour onglet Batteur')
print('\n' + ('TOUT OK' if not FAILS else '%d ECHEC(S)' % len(FAILS)))
