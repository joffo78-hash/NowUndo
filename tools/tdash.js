// Banc de l'onglet Dashboard de NowUndo.html (Playwright). Usage : node tools/tdash.js
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const CAT = fs.readFileSync('/tmp/dbcat.txt', 'utf8').trim();
const LAYOUT = "Page 1~knob,0,0,4,5,out_vol,s,,;knob,4,0,4,5,feedback,s,,;knob,8,0,4,5,speed,s,,;knob,12,0,4,5,pitch,s,,;" +
  "hs,0,5,8,2,in,s,,;hs,8,5,8,2,out,s,,;btn,0,7,4,3,rec,s,,;btn,4,7,4,3,stop_play,s,,;btn,8,7,4,3,clear,s,,;btn,12,7,4,3,beat_rep,s,g,";
let fails = 0, n = 0;
function check(name, ok, info) { n++; if (!ok) fails++; console.log((ok ? 'OK   ' : 'FAIL ') + name + (info !== undefined ? '  ' + info : '')); }
(async () => {
  const b = await chromium.launch();
  const ctx = await b.newContext({ viewport: { width: 1000, height: 800 }, hasTouch: true });
  const pg = await ctx.newPage();
  const errs = []; pg.on('pageerror', e => errs.push(e.message));
  pg.on('dialog', d => d.accept(d.type() === 'prompt' ? 'Batterie' : undefined));
  await pg.route('**/main.js', r => r.fulfill({ contentType: 'text/javascript', body:
    'window.SENT=[];function wwr_req(x){SENT.push(decodeURIComponent(x))};function wwr_start(){};function wwr_req_recur(){};' }));
  await pg.route('http://x/NowUndo.html', r => r.fulfill({ contentType: 'text/html', path: path.join(__dirname, '../NowUndo/Scripts/V3.21/NowUndo.html') }));
  await pg.goto('http://x/NowUndo.html');
  await pg.click('.tab[data-view="dash"]');
  const vals = (vol) => '3,0;' + [1, 2, 3, 4, 5, 6, 7, 8].map(i => [i, 1, i === 3 ? 2 : 0, 0, 0, vol, 1, 1, 0, 1, 0, 1, 80, 25, 0, 1, 1, 10, 1, 1, 1, 0.5, 80, 50, 0.1, 100, 0.15].join(',')).join(';');
  await pg.evaluate(([c, l, v]) => {
    wwr_onreply('EXTSTATE\tnowundo_tw\tdb_cat\t' + c + '\nEXTSTATE\tnowundo_tw\tdb_layout\t' + l + '\nEXTSTATE\tnowundo_tw\tdb_rev\t1.1\nEXTSTATE\tnowundo_tw\tdb_ver\t2\nEXTSTATE\tnowundo_tw\tdb_vals\t' + v + '\n');
  }, [CAT, LAYOUT, vals(1.5)]);
  await pg.waitForTimeout(150);
  check('10 objets affiches', await pg.locator('.db-obj').count() === 10, await pg.locator('.db-obj').count());
  check('largeur pleine (pas de max 900)', (await pg.locator('#db-surf').boundingBox()).width > 950);
  const v0 = await pg.locator('.db-knob .db-v').first().textContent();
  check('valeur Volume = 150%', v0 === '150%', v0);
  check('L3 joue -> STOP/PLAY allume', await pg.locator('.db-btn').nth(1).locator('.db-in.on').count() === 1);
  await pg.screenshot({ path: 'tools/dash1.png' });
  const sent = () => pg.evaluate(() => SENT.filter(x => x.includes('db_cmd')).join('\n'));
  // knob : glisser vers le haut
  const k0 = await pg.locator('.db-knob').first().boundingBox();
  const kx = k0.x + k0.width / 2, ky = k0.y + k0.height / 2;
  await pg.mouse.move(kx, ky); await pg.mouse.down(); await pg.mouse.move(kx, ky - 90, { steps: 6 }); await pg.mouse.up();
  await pg.waitForTimeout(120);
  let s = await sent();
  check('knob -> V,s,out_vol', /V,s,out_vol,1\.\d+/.test(s) || /V,s,out_vol,2/.test(s), s.split('\n').pop());
  // la valeur publiee ne remplace pas tout de suite celle du geste
  await pg.evaluate(v => wwr_onreply('EXTSTATE\tnowundo_tw\tdb_vals\t' + v + '\n'), vals(1.5));
  const v1 = await pg.locator('.db-knob .db-v').first().textContent();
  check('valeur du geste gardee (pas de saut)', v1 !== '150%', v1);
  // double appui = valeur d'origine
  await pg.waitForTimeout(500);
  await pg.evaluate(() => { SENT.length = 0; });
  await pg.mouse.click(kx, ky); await pg.waitForTimeout(80); await pg.mouse.click(kx, ky);
  await pg.waitForTimeout(120);
  s = await sent();
  check('double appui -> Volume 100% (V,s,out_vol,1)', /V,s,out_vol,1(;|$|\n)/.test(s) || s.includes('V,s,out_vol,1;') || /out_vol,1$/.test(s.split('\n').pop()), s.split('\n').pop());
  // bouton REC : appui / relachement
  await pg.evaluate(() => { SENT.length = 0; });
  const bb = await pg.locator('.db-btn').first().boundingBox();
  await pg.mouse.move(bb.x + 20, bb.y + 20); await pg.mouse.down(); await pg.waitForTimeout(80); await pg.mouse.up();
  await pg.waitForTimeout(120);
  s = await sent();
  check('REC appui + relachement', s.includes('B,s,rec,1,n') && s.includes('B,s,rec,0,n'));
  // gate BR
  const bg = await pg.locator('.db-btn').nth(3).boundingBox();
  await pg.mouse.move(bg.x + 20, bg.y + 20); await pg.mouse.down(); await pg.waitForTimeout(60); await pg.mouse.up(); await pg.waitForTimeout(120);
  s = await sent();
  check('BR gate', s.includes('B,s,beat_rep,1,g') && s.includes('B,s,beat_rep,0,g'));
  // accuse : la file se vide
  const last = s.split('\n').pop(); const top = Math.max(...[...last.matchAll(/#(\d+):/g)].map(m => +m[1]));
  const sid = last.match(/@(\w+);/)[1];
  await pg.evaluate(a => wwr_onreply('EXTSTATE\tnowundo_tw\tdb_ack\t' + a + '\n'), sid + ':' + top);
  await pg.evaluate(() => { SENT.length = 0; }); await pg.waitForTimeout(400);
  check('accuse -> plus rien a renvoyer', (await sent()) === '');
  // multi-touch : deux knobs en meme temps
  const k1 = await pg.locator('.db-knob').nth(1).boundingBox(), k2 = await pg.locator('.db-knob').nth(2).boundingBox();
  await pg.evaluate(() => { SENT.length = 0; });
  const ev = async (bx, t, id, dy) => pg.locator('.db-knob').nth(bx).dispatchEvent(t, { pointerId: id, clientX: 0, clientY: 300 - dy, isPrimary: id === 11, pointerType: 'touch', bubbles: true });
  await ev(1, 'pointerdown', 11, 0); await ev(2, 'pointerdown', 12, 0);
  await ev(1, 'pointermove', 11, 60); await ev(2, 'pointermove', 12, -60);
  await ev(1, 'pointerup', 11, 60); await ev(2, 'pointerup', 12, -60);
  await pg.waitForTimeout(150);
  s = await sent();
  check('deux doigts : feedback ET speed', s.includes('V,s,feedback,') && s.includes('V,s,speed,'));
  // EDITION : ajouter un knob, choisir Pitch sur L2
  await pg.click('#db-mode');
  check('mode edition', await pg.locator('#view-dash.db-editing').count() === 1);
  await pg.evaluate(() => { SENT.length = 0; });
  await pg.click('[data-add="knob"]');
  check('proprietes ouvertes', await pg.locator('#db-props.show').count() === 1);
  await pg.selectOption('#dbp-f', 'pitch'); await pg.selectOption('#dbp-s', '2');
  await pg.click('#dbp-ok'); await pg.waitForTimeout(900);
  let sv = await pg.evaluate((() => { const sv = SENT.filter(x => x.includes('db_save/@')).pop(); if (!sv) return ''; const m = sv.match(/@(\w+):(\d+)$/); let out = ''; for (let k = 1; k <= +m[2]; k++) { const v = SENT.filter(x => x.indexOf('db_sv_' + k + '/' + m[1] + ':' + k + ':') >= 0).pop(); if (!v) return 'INCOMPLET'; out += v.split('/' + m[1] + ':' + k + ':')[1]; } return 'SET/EXTSTATE/nowundo_tw/db_save/' + out; }));
  check('sauvegarde : knob Pitch L2 en case libre (32,0) grille fine', sv.includes('knob,32,0,6,8,pitch,2,,'), sv.slice(-60));
  check('11 objets', await pg.locator('.db-obj').count() === 11);
  // deplacer un objet de 2 cases vers la droite
  const ob = await pg.locator('.db-obj').nth(10).boundingBox();
  const u = 26;
  await pg.mouse.move(ob.x + 30, ob.y + 30); await pg.mouse.down(); await pg.mouse.move(ob.x + 30 + 2 * u, ob.y + 30 + u, { steps: 5 }); await pg.mouse.up();
  await pg.waitForTimeout(900);
  sv = await pg.evaluate((() => { const sv = SENT.filter(x => x.includes('db_save/@')).pop(); if (!sv) return ''; const m = sv.match(/@(\w+):(\d+)$/); let out = ''; for (let k = 1; k <= +m[2]; k++) { const v = SENT.filter(x => x.indexOf('db_sv_' + k + '/' + m[1] + ':' + k + ':') >= 0).pop(); if (!v) return 'INCOMPLET'; out += v.split('/' + m[1] + ':' + k + ':')[1]; } return 'SET/EXTSTATE/nowundo_tw/db_save/' + out; }));
  check('deplace -> 34,1', sv.includes('knob,34,1,6,8,pitch,2,,'), sv.slice(-60));
  // redimensionner (poignee)
  await pg.locator('.db-obj').nth(10).locator('.db-rs').scrollIntoViewIfNeeded();
  const rs = await pg.locator('.db-obj').nth(10).locator('.db-rs').boundingBox();
  await pg.mouse.move(rs.x + 8, rs.y + 8); await pg.mouse.down(); await pg.mouse.move(rs.x + 8 + 2 * u, rs.y + 8 + 2 * u, { steps: 5 }); await pg.mouse.up();
  await pg.waitForTimeout(900);
  sv = await pg.evaluate((() => { const sv = SENT.filter(x => x.includes('db_save/@')).pop(); if (!sv) return ''; const m = sv.match(/@(\w+):(\d+)$/); let out = ''; for (let k = 1; k <= +m[2]; k++) { const v = SENT.filter(x => x.indexOf('db_sv_' + k + '/' + m[1] + ':' + k + ':') >= 0).pop(); if (!v) return 'INCOMPLET'; out += v.split('/' + m[1] + ':' + k + ':')[1]; } return 'SET/EXTSTATE/nowundo_tw/db_save/' + out; }));
  check('agrandi -> 8x10', sv.includes('knob,34,1,8,10,pitch,2,,'), sv.slice(-60));
  // en edition, un knob ne change pas de valeur (on acquitte d'abord ce qui attend)
  await pg.evaluate(a => wwr_onreply('EXTSTATE\tnowundo_tw\tdb_ack\t' + a + ':9999\n'), sid);
  await pg.evaluate(() => { SENT.length = 0; });
  const kk = await pg.locator('.db-knob').first().boundingBox();
  await pg.mouse.move(kk.x + 40, kk.y + 40); await pg.mouse.down(); await pg.mouse.move(kk.x + 40, kk.y - 20, { steps: 4 }); await pg.mouse.up();
  await pg.waitForTimeout(200);
  check('edition : pas de reglage envoye', !(await sent()).includes('V,'));
  await pg.screenshot({ path: 'tools/dash2.png' });
  // nouvelle page (prompt -> "Batterie") = page de cet appareil
  await pg.click('#db-pnew'); await pg.waitForTimeout(300);
  check('page Batterie choisie', await pg.$eval('#db-page', e => e.options[e.selectedIndex].text) === 'Batterie');
  check('memorisee dans le navigateur', await pg.evaluate(() => localStorage.getItem('dripsody_db_page')) === 'Batterie');
  await pg.click('#db-mode'); await pg.waitForTimeout(900);
  sv = await pg.evaluate((() => { const sv = SENT.filter(x => x.includes('db_save/@')).pop(); if (!sv) return ''; const m = sv.match(/@(\w+):(\d+)$/); let out = ''; for (let k = 1; k <= +m[2]; k++) { const v = SENT.filter(x => x.indexOf('db_sv_' + k + '/' + m[1] + ':' + k + ':') >= 0).pop(); if (!v) return 'INCOMPLET'; out += v.split('/' + m[1] + ':' + k + ':')[1]; } return 'SET/EXTSTATE/nowundo_tw/db_save/' + out; }));
  check('2 pages sauvegardees', sv.includes('|Batterie~'));
  // disposition recue d'un autre appareil : la page de CET appareil reste
  const other = sv.replace(/^.*db_save\//, '') + ';btn,0,0,4,3,undo,s,,';
  await pg.waitForTimeout(1600);
  await pg.evaluate(l => wwr_onreply('EXTSTATE\tnowundo_tw\tdb_layout\t' + l + '\nEXTSTATE\tnowundo_tw\tdb_rev\t2.2\n'), other);
  await pg.waitForTimeout(100);
  check('autre appareil : page Batterie gardee + objet recu', (await pg.$eval('#db-page', e => e.options[e.selectedIndex].text)) === 'Batterie' && await pg.locator('.db-obj').count() === 1);
  await pg.screenshot({ path: 'tools/dash3.png' });
  check('aucune erreur JS', errs.length === 0, errs.join(' | '));
  console.log(fails === 0 ? 'TOUT OK (' + n + ')' : fails + ' ECHEC(S) sur ' + n);
  await b.close();
})();
