// 9 dec. : Dashboard, OBJETS GLOBAUX (commandes pretes, rushes, commande libre). Usage : python3 -c ... tools/tdash_bridge.lua (ecrit /tmp/dbcat.txt) puis node tools/tdash_glob.js
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const CAT = fs.readFileSync('/tmp/dbcat.txt', 'utf8').trim();
const LAYOUT = "Page 1~btn,0,0,8,4,g_xtpo,s,,;btn,8,0,8,4,rush_7,s,g,;knob,16,0,6,8,rush_8,s,,;btn,0,4,8,4,g_lp3,s,,;btn,8,4,8,4,t:l2%20rec%2C%20l3%20rev,s,t,;btn,0,8,8,4,rec,2,,";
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
  const nk = (CAT.match(/(^|\|)K,[^|]*/g) || []).filter(x => !/,g$/.test(x)).length;
  const row = i => [i, 1, 0, 0, 0].concat(Array(nk).fill(0.5)).concat([0]).join(',');
  const vals = '1,0;' + [1, 2, 3, 4, 5, 6, 7, 8].map(row).join(';') + ';G,rush_8:0.250,g_lp3:1';
  await pg.evaluate(([c, l, v]) => {
    wwr_onreply('EXTSTATE\tnowundo_tw\tdb_cat\t' + c + '\nEXTSTATE\tnowundo_tw\tdb_layout\t' + l + '\nEXTSTATE\tnowundo_tw\tdb_rev\t1.1\nEXTSTATE\tnowundo_tw\tdb_ver\t3\nEXTSTATE\tnowundo_tw\tdb_vals\t' + v + '\n');
  }, [CAT, LAYOUT, vals]);
  await pg.waitForTimeout(150);
  const labs = await pg.locator('.db-obj .db-l').allTextContents();
  check('libelles (pas de L1 sur les globaux)', labs.join('|') === 'TEMPO x2|Mon  rush|l2 pitch -12..12|LAUNCHPAD : ROUTING LOOPERS|l2 rec, l3 rev|REC / DUB L2', labs.join('|'));
  check('rush continu = 25%', (await pg.locator('.db-knob .db-v').textContent()) === '25%');
  check('page Launchpad affichee = allumee', await pg.locator('.db-btn').nth(2).locator('.db-in.on').count() === 1);
  check('TEMPO x2 eteint', await pg.locator('.db-btn').nth(0).locator('.db-in.on').count() === 0);
  const sent = () => pg.evaluate(() => SENT.filter(x => x.includes('db_cmd')).join('\n'));
  const click = async i => { const bb = await pg.locator('.db-btn').nth(i).boundingBox(); await pg.mouse.move(bb.x + 20, bb.y + 20); await pg.mouse.down(); await pg.waitForTimeout(60); await pg.mouse.up(); await pg.waitForTimeout(150); };
  await click(0); await click(1); await click(3);
  const s = await sent();
  check('TEMPO x2 -> B,s,g_xtpo,1,n', s.includes('B,s,g_xtpo,1,n'));
  check('rush GATE -> B,s,rush_7,1,g + 0,g', s.includes('B,s,rush_7,1,g') && s.includes('B,s,rush_7,0,g'));
  check('commande libre (encodee) en bascule', s.includes('B,s,t:l2%20rec%2C%20l3%20rev,1,t'), s.split('\n').pop());
  // proprietes : rush -> pas de Cible, modes N / Bascule / Gate ; commande libre -> champ texte
  await pg.click('#db-mode'); await pg.waitForTimeout(80);
  const ed = async i => { const bb = await pg.locator('.db-btn').nth(i).boundingBox(); await pg.mouse.click(bb.x + 20, bb.y + 20); await pg.waitForTimeout(60); await pg.mouse.click(bb.x + 20, bb.y + 20); await pg.waitForTimeout(120); };
  await ed(1);
  check('rush : cible cachee', await pg.locator('#dbp-srow').isHidden());
  check('rush : mode visible avec Bascule', await pg.locator('#dbp-mrow').isVisible() && !(await pg.locator('#dbp-m option[value="t"]').evaluate(o => o.hidden)));
  check('familles : Tes rushes / Global / Pages', await pg.locator('#dbp-f optgroup[label="Tes rushes"]').count() === 1 && await pg.locator('#dbp-f optgroup[label="Global (tous les loopers)"]').count() === 1 && await pg.locator('#dbp-f optgroup[label="Pages Launchpad / Twister"]').count() === 1);
  await pg.click('#dbp-ok'); await pg.waitForTimeout(80);
  await ed(0);
  check('TEMPO x2 : pas de mode', await pg.locator('#dbp-mrow').isHidden());
  await pg.selectOption('#dbp-f', '__txt'); await pg.waitForTimeout(60);
  check('commande ecrite : champ visible', await pg.locator('#dbp-trow').isVisible());
  await pg.fill('#dbp-t', 'all rev; drop'); await pg.press('#dbp-t', 'Enter'); await pg.waitForTimeout(150);
  const lab0 = await pg.locator('.db-btn .db-l').first().textContent();
  check('libelle = texte de la commande', lab0 === 'all rev; drop', lab0);
  await pg.waitForTimeout(1500);
  const sv = await pg.evaluate(() => SENT.filter(x => x.includes('db_sv_')).map(x => x.replace(/^.*?db_sv_\d+\/[^:]*:\d+:/, '')).join(''));
  check('sauvegarde : t:all%20rev%3B%20drop', sv.includes('btn,0,0,16,8,t:all%20rev%3B%20drop,s,,'), sv.slice(-160));
  await ed(4);
  check('REC L2 : cible visible, pas de champ texte', await pg.locator('#dbp-srow').isVisible() && await pg.locator('#dbp-trow').isHidden());
  check('aucune erreur JS', errs.length === 0, errs.join(' / '));
  await pg.screenshot({ path: 'tools/dash_glob.png' });
  console.log(fails === 0 ? 'TOUT OK (' + n + ')' : fails + ' ECHEC(S) sur ' + n);
  await b.close();
})();
