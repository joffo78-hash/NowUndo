// 9 dec. (soir) : Dashboard, allumage par regle d'un bouton de rush / commande ecrite. Usage : bench tdash_bridge.lua (ecrit /tmp/dbcat.txt) puis node tools/tdash_led.js
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const CAT = fs.readFileSync('/tmp/dbcat.txt', 'utf8').trim();
// L3 joue (etat 2) : t:l3 rec avec regle play = allume ; regle rec = eteint ; rush_7 sans regle = eteint ; bouton rec normal inchange
const LAYOUT = "Page 1~btn,0,0,8,4,t:l3%20rec,3,,A,play;btn,8,0,8,4,t:l3%20rec,3,,B,rec;btn,16,0,8,4,rush_7,s,,C,;btn,0,4,8,4,t:l3%20rec,3,,D,";
let fails = 0, n = 0;
function check(name, ok, info) { n++; if (!ok) fails++; console.log((ok ? 'OK   ' : 'FAIL ') + name + (info !== undefined ? '  ' + info : '')); }
(async () => {
  const b = await chromium.launch();
  const pg = await (await b.newContext({ viewport: { width: 1000, height: 800 } })).newPage();
  const errs = []; pg.on('pageerror', e => errs.push(e.message));
  await pg.route('**/main.js', r => r.fulfill({ contentType: 'text/javascript', body:
    'window.SENT=[];function wwr_req(x){SENT.push(decodeURIComponent(x))};function wwr_start(){};function wwr_req_recur(){};' }));
  await pg.route('http://x/NowUndo.html', r => r.fulfill({ contentType: 'text/html', path: path.join(__dirname, '../NowUndo/Scripts/V3.21/NowUndo.html') }));
  await pg.goto('http://x/NowUndo.html');
  await pg.click('.tab[data-view="dash"]');
  const vals = '3,0;' + [1, 2, 3, 4, 5, 6, 7, 8].map(i => [i, 1, i === 3 ? 2 : 0, 0, 0, 1, 1, 1, 0, 1, 0, 1, 80, 25, 0, 1, 1, 10, 1, 1, 1, 0.5, 80, 50, 0.1, 100, 0.15].join(',')).join(';');
  await pg.evaluate(([c, l, v]) => {
    wwr_onreply('EXTSTATE\tnowundo_tw\tdb_cat\t' + c + '\nEXTSTATE\tnowundo_tw\tdb_layout\t' + l + '\nEXTSTATE\tnowundo_tw\tdb_rev\t1.1\nEXTSTATE\tnowundo_tw\tdb_ver\t2\nEXTSTATE\tnowundo_tw\tdb_vals\t' + v + '\n');
  }, [CAT, LAYOUT, vals]);
  await pg.waitForTimeout(150);
  const lit = async i => (await pg.locator('.db-btn').nth(i).locator('.db-in.on').count()) === 1;
  check('regle play, L3 joue : allume', await lit(0));
  check('regle rec, L3 joue : eteint', !(await lit(1)));
  check('rush sans regle : eteint (comme avant)', !(await lit(2)));
  check('commande ecrite sans regle : eteinte (comme avant)', !(await lit(3)));
  // edition : le champ Allumage apparait pour une commande ecrite, se sauvegarde dans le 10e champ
  await pg.click('#db-mode'); await pg.waitForTimeout(80);
  const ed = async i => { const bb = await pg.locator('.db-btn').nth(i).boundingBox(); await pg.mouse.click(bb.x + 20, bb.y + 20); await pg.waitForTimeout(60); await pg.mouse.click(bb.x + 20, bb.y + 20); await pg.waitForTimeout(120); };
  await ed(3);
  check('proprietes ouvertes', await pg.locator('#db-props.show').count() === 1);
  check('champ Allumage visible (commande ecrite)', await pg.locator('#dbp-ledrow').isVisible());
  check('regle actuelle vide', (await pg.locator('#dbp-led').inputValue()) === '');
  await pg.evaluate(() => { SENT.length = 0; });
  await pg.selectOption('#dbp-led', 'auto'); await pg.click('#dbp-ok'); await pg.waitForTimeout(900);
  const sv = await pg.evaluate((() => { const sv = SENT.filter(x => x.includes('db_save/@')).pop(); if (!sv) return ''; const m = sv.match(/@(\w+):(\d+)$/); let out = ''; for (let k = 1; k <= +m[2]; k++) { const v = SENT.filter(x => x.indexOf('db_sv_' + k + '/' + m[1] + ':' + k + ':') >= 0).pop(); if (!v) return 'INCOMPLET'; out += v.split('/' + m[1] + ':' + k + ':')[1]; } return out; }));
  check('sauvegarde : regle auto dans le 10e champ', sv.includes('t:l3%20rec,3,,D,auto'), sv.slice(-90));
  check('les autres regles gardees', sv.includes(',A,play') && sv.includes(',B,rec'));
  await pg.click('#db-mode'); await pg.waitForTimeout(80); await pg.click('#db-mode'); await pg.waitForTimeout(80);
  check('aucune erreur JS', errs.length === 0, errs.join(' | '));
  await b.close();
  console.log(fails === 0 ? 'TOUT OK (' + n + ')' : fails + ' ECHEC(S) sur ' + n);
})();
