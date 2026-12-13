"""Journal Action Quantize du Launchpad (VL.aq_poll, 11 dec. 84) : extrait la fonction du script et la teste avec un faux reaper.
cd tools && python3 taq_diag.py"""
import lupa.lua54 as L, tempfile, os
src = open('../NowUndo/Scripts/V3.21/virtuallaunchpad_main.lua', encoding='utf-8').read()
a = src.index('VL.AQ_NAME'); b = src.index('\nend\n', src.index('function VL.aq_poll')) + 5
block = src[a:b]
tmp = tempfile.mkdtemp()
lua = L.LuaRuntime(unpack_returned_tuples=True)
lua.execute('VL = {}')
lua.globals().TMP = tmp
lua.execute('''
GM = {}
reaper = { gmem_read = function(i) return GM[i] or 0 end, GetResourcePath = function() return TMP end }
''')
lua.execute(block)
ok = [0, 0]
def chk(name, cond):
    ok[0 if cond else 1] += 1; print('OK  ' if cond else 'FAUX', name)
eb = 127400 + 2 * 40   # looper 3
lua.execute('GM[%d] = 5' % eb)                       # 5 evenements deja la avant le 1er passage
lua.execute('VL.aq_poll(3, 2, 0)')
chk('1er passage : rien d ecrit', not os.path.exists(tmp + '/Dripsody_aq_diag.txt'))
def ev(n, code, a, b):
    k = n % 12
    lua.execute('GM[%d] = %d; GM[%d] = %d; GM[%d] = %d; GM[%d] = %d' % (eb + 1 + k * 3, code, eb + 2 + k * 3, a, eb + 3 + k * 3, b, eb, n + 1))
ev(5, 1, 4, 1); ev(6, 4, 4, 0); ev(7, 3, 21, 7 + 100 * 5 + 10000 * 1); ev(8, 2, 1, 8); ev(9, 5, 8, 9)
lua.execute('VL.aq_poll(3, 2, 16)')
t = open(tmp + '/Dripsody_aq_diag.txt').read().strip().split('\n')
print('\n'.join(t))
chk('5 lignes', len(t) == 5)
chk('mise en file nommee', 'MISE EN FILE REVERSE (file : 1)' in t[0] and 'L3' in t[0])
chk('rejeu', 'REJOUE REVERSE' in t[1])
chk('refus qa_ok : etat, act_q, boucle', 'etat 7, act_q 5, boucle oui' in t[2] and 'PITCH pas' in t[2])
chk('refus file pleine', 'REFUSE file pleine' in t[3])
chk('chien de garde', 'CHIEN DE GARDE' in t[4])
lua.execute('VL.aq_poll(3, 2, 16)')
chk('pas de doublon au 2e passage', len(open(tmp + '/Dripsody_aq_diag.txt').read().strip().split('\n')) == 5)
lua.execute('GM[%d] = 0' % eb); lua.execute('VL.aq_poll(3, 2, 0)'); ev(0, 7, 1, 0); lua.execute('VL.aq_poll(3, 2, 0)')
chk('compteur remis a zero (JSFX recharge)', 'ANNULEE par un doublon' in open(tmp + '/Dripsody_aq_diag.txt').read())
print('TOUT OK' if ok[1] == 0 else '%d ECHEC(S)' % ok[1])
