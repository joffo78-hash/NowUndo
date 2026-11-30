// Banc : selection multiple / copier / coller / supprimer du Dashboard (Playwright). Usage : node tools/tdash_multi.js
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const CAT = fs.readFileSync('/tmp/dbcat.txt', 'utf8').trim();
const LAYOUT = "Page 1~knob,0,0,4,5,out_vol,s,,;knob,4,0,4,5,feedback,s,,;btn,0,5,4,3,rec,s,,|Page 2~";
let fails = 0, n = 0;
function check(name, ok, info) { n++; if (!ok) fails++; console.log((ok ? 'OK   ' : 'FAIL ') + name + (info !== undefined ? '  ' + info : '')); }
(async () => {
  const b = await chromium.launch();
  const pg = await (await b.newContext({ viewport: { width: 1000, height: 800 }, hasTouch: true })).newPage();
  const errs = []; pg.on('pageerror', e => errs.push(e.message));
  await pg.route('**/main.js', r => r.fulfill({ contentType: 'text/javascript', body:
    'window.SENT=[];function wwr_req(x){SENT.push(decodeURIComponent(x))};function wwr_start(){};function wwr_req_recur(){};' }));
  await pg.route('http://x/NowUndo.html', r => r.fulfill({ contentType: 'text/html', path: path.join(__dirname, '../NowUndo/Scripts/V3.21/NowUndo.html') }));
  await pg.goto('http://x/NowUndo.html');
  await pg.click('.tab[data-view="dash"]');
  await pg.evaluate(([c, l]) => wwr_onreply('EXTSTATE\tnowundo_tw\tdb_cat\t' + c + '\nEXTSTATE\tnowundo_tw\tdb_layout\t' + l + '\nEXTSTATE\tnowundo_tw\tdb_rev\t1.1\nEXTSTATE\tnowundo_tw\tdb_ver\t2\n'), [CAT, LAYOUT]);
  await pg.waitForTimeout(100);
  await pg.click('#db-mode');
  check('Copier grise sans selection', await pg.locator('#db-copy').isDisabled());
  await pg.click('#db-multi');
  const objs = pg.locator('.db-obj');
  await objs.nth(0).locator('.db-in').click(); await objs.nth(1).locator('.db-in').click();
  check('2 objets selectionnes', await pg.locator('.db-obj.msel').count() === 2 && (await pg.textContent('#db-multi')).includes('(2)'));
  check('pas de fenetre de proprietes', !(await pg.locator('#db-props.show').count()));
  // deplacer le groupe
  const u = await pg.evaluate(() => document.getElementById('db-surf').clientWidth / 24);
  const bb = await objs.nth(1).locator('.db-in').boundingBox();
  await pg.mouse.move(bb.x + 10, bb.y + 10); await pg.mouse.down(); await pg.mouse.move(bb.x + 10 + 8 * u, bb.y + 10 + 3 * u, { steps: 8 }); await pg.mouse.up();
  await pg.waitForTimeout(900);
  // la disposition part en morceaux (db_sv_k) : on la recolle comme le pont
  const lay = () => pg.evaluate(() => {
    const sv = SENT.filter(x => x.includes('db_save/@')).pop(); if (!sv) return '';
    const m = sv.match(/@(\w+):(\d+)$/); let out = '';
    for (let k = 1; k <= +m[2]; k++) { const v = SENT.filter(x => x.indexOf('db_sv_' + k + '/' + m[1] + ':' + k + ':') >= 0).pop(); out += v.split('/' + m[1] + ':' + k + ':')[1]; }
    return 'db_save/' + out;
  });
  let L = await lay();
  check('groupe deplace (+8,+3) ensemble', L.includes('knob,8,3,4,5,out_vol') && L.includes('knob,12,3,4,5,feedback') && L.includes('btn,0,5,4,3,rec'), L.split('db_save/').pop());
  await pg.click('#db-copy');
  await pg.click('#db-paste'); await pg.waitForTimeout(900);
  L = await lay();
  check('coller = 2 objets de plus', (L.match(/knob,/g) || []).length === 4, L.split('db_save/').pop());
  check('copies selectionnees', await pg.locator('.db-obj.msel').count() === 2);
  // coller sur une autre page
  await pg.selectOption('#db-page', '1'); await pg.waitForTimeout(100);
  await pg.click('#db-paste'); await pg.waitForTimeout(900);
  L = await lay();
  check('coller sur la page 2', /Page 2~knob,0,0,4,5,out_vol,s,,;knob,4,0,4,5,feedback/.test(L), L.split('db_save/').pop());
  await pg.click('#db-mdel'); await pg.waitForTimeout(900);
  L = await lay();
  check('supprimer la selection', /Page 2~$/.test(L), L.split('|').pop());
  // PC : Ctrl+clic sans le mode, Ctrl+A, Suppr
  await pg.selectOption('#db-page', '0'); await pg.waitForTimeout(100);
  await pg.click('#db-multi');                                     // mode off
  await pg.keyboard.down('Control'); await objs.nth(2).locator('.db-in').click(); await pg.keyboard.up('Control');
  check('Ctrl+clic ajoute a la selection', await pg.locator('.db-obj.msel').count() === 1);
  await pg.keyboard.press('Control+a');
  check('Ctrl+A = tout', await pg.locator('.db-obj.msel').count() === 5);
  await pg.keyboard.press('Escape');
  await objs.nth(0).locator('.db-in').click(); await pg.waitForTimeout(500);
  check('clic simple = selectionne seulement', await pg.locator('#db-props.show').count() === 0 && await pg.locator('.db-obj.msel').count() === 1);
  await objs.nth(1).locator('.db-in').click(); await pg.waitForTimeout(500);
  check('autre clic = remplace la selection', await pg.locator('.db-obj.msel').count() === 1 && await objs.nth(1).evaluate(e => e.classList.contains('msel')));
  await pg.click('#db-props-b');
  check('bouton Reglages = proprietes', await pg.locator('#db-props.show').count() === 1);
  await pg.click('#dbp-ok');
  await objs.nth(2).locator('.db-in').dblclick();
  check('double clic = proprietes', await pg.locator('#db-props.show').count() === 1);
  // 40 objets : rien ne disparait, chaque requete reste courte
  await pg.keyboard.press('Escape'); await pg.click('#dbp-ok');
  for (let r = 0; r < 4; r++) { await pg.keyboard.press('Control+a'); await pg.keyboard.press('Control+c'); await pg.keyboard.press('Control+v'); await pg.waitForTimeout(80); }
  await pg.waitForTimeout(3500);
  L = await lay();
  const nobj = (L.split('|')[0].match(/;/g) || []).length + 1;
  check('80 objets envoyes en entier', nobj === 80, nobj);
  const maxlen = await pg.evaluate(() => Math.max.apply(null, SENT.map(x => encodeURIComponent(x).length)));
  check('requete la plus longue < 700 caracteres', maxlen < 700, maxlen);
  // Annuler : revient a la disposition d'avant le dernier coller
  const before = (await lay()).split('|')[0];
  await pg.click('#db-undo'); await pg.waitForTimeout(1200);
  const after = (await lay()).split('|')[0];
  check('Annuler = 40 objets (avant le dernier coller)', (after.match(/;/g) || []).length + 1 === 40, (after.match(/;/g) || []).length + 1);
  // disposition « @id:n » renvoyee par un ancien pont : ignoree, rien ne disparait
  await pg.click('#db-mode'); await pg.waitForTimeout(3500);
  const n0 = await pg.locator('.db-obj').count();
  await pg.evaluate(() => wwr_onreply('EXTSTATE\tnowundo_tw\tdb_layout\t@abc:7\nEXTSTATE\tnowundo_tw\tdb_rev\t9.9\n'));
  await pg.waitForTimeout(100);
  check('disposition invalide ignoree', await pg.locator('.db-obj').count() === n0 && n0 === 40, n0);
  // une disposition vide venue de REAPER peut etre annulee
  await pg.evaluate(() => wwr_onreply('EXTSTATE\tnowundo_tw\tdb_layout\tPage 1~\nEXTSTATE\tnowundo_tw\tdb_rev\t10.1\n'));
  await pg.waitForTimeout(100);
  check('disposition vide recue', await pg.locator('.db-obj').count() === 0);
  await pg.click('#db-mode'); await pg.click('#db-undo'); await pg.waitForTimeout(200);
  check('Annuler la recoit = 40 objets', await pg.locator('.db-obj').count() === 40, await pg.locator('.db-obj').count());
  // ancien pont (pas de db_ver) : envoi en un seul morceau, jamais « @id:n »
  await pg.evaluate(() => { SENT.length = 0; wwr_onreply('EXTSTATE\tnowundo_tw\tdb_ver\t\n'); });
  await pg.click('#db-undo'); await pg.waitForTimeout(400);
  const old = await pg.evaluate(() => SENT.filter(x => x.includes('db_save/')).pop() || '');
  check('ancien pont : disposition entiere, pas de morceaux', old.includes('db_save/Page') && !old.includes('db_save/@'), old.slice(0, 60));
  await pg.screenshot({ path: 'tools/dash_multi.png' });
  check('pas d\'erreur JS', errs.length === 0, errs.join(' | '));
  console.log(fails ? fails + ' ECHEC(S) sur ' + n : 'TOUT OK (' + n + ')');
  await b.close();
})();
