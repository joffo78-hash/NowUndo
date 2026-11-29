// Banc de l'onglet Slicer de NowUndo.html (Playwright). Usage : node tools/tslicer_web.js
const { chromium } = require('playwright');
const path = require('path');
let fails = 0, n = 0;
function check(name, ok, info) { n++; if (!ok) fails++; console.log((ok ? 'OK   ' : 'FAIL ') + name + (info !== undefined ? '  ' + info : '')); }
(async () => {
  const b = await chromium.launch();
  const pg = await (await b.newContext({ viewport: { width: 900, height: 800 }, hasTouch: true })).newPage();
  const errs = []; pg.on('pageerror', e => errs.push(e.message));
  await pg.route('**/main.js', r => r.fulfill({ contentType: 'text/javascript', body:
    'window.SENT=[];function wwr_req(x){SENT.push(decodeURIComponent(x))};function wwr_start(){};function wwr_req_recur(){};' }));
  await pg.route('http://x/NowUndo.html', r => r.fulfill({ contentType: 'text/html', path: path.join(__dirname, '../NowUndo/Scripts/V3.21/NowUndo.html') }));
  await pg.goto('http://x/NowUndo.html');
  await pg.click('.tab[data-view="slicer"]');
  const dv = '2,0;' + [1, 2, 3, 4, 5, 6, 7, 8].map(i => [i, i <= 4 ? 1 : 0, 2, i === 1 ? 4 : 0, 0].join(',')).join(';');
  const sv = (src, pre, tok) => src + ',' + pre + ',' + tok + ';' + [1, 2, 3, 4, 5, 6, 7, 8].map(i => [i, i === 2 ? 3 : 1, 8].join(',')).join(';');
  await pg.evaluate(([d, s]) => wwr_onreply('EXTSTATE\tnowundo_tw\tdb_vals\t' + d + '\nEXTSTATE\tnowundo_tw\tsl_vals\t' + s + '\n'), [dv, sv(0, 0, 0)]);
  await pg.waitForTimeout(100);
  check('8 lignes', await pg.locator('.sl-row').count() === 8);
  check('L5-L8 grises', await pg.locator('.sl-row.dead').count() === 4);
  check('L2 selectionne', await pg.locator('.sl-row.sel').getAttribute('data-i') === '2');
  check('L1 SLICER allume', await pg.locator('.sl-row[data-i="1"] [data-a="O"].on').count() === 1);
  check('L2 preset 3 allume', await pg.locator('.sl-row[data-i="2"] .sl-p.on').textContent() === '3');
  check('presse-papiers vide, COLLER grise', (await pg.textContent('#sl-clip')).includes('vide') && await pg.locator('#sl-paste').isDisabled());
  const sent = () => pg.evaluate(() => SENT.filter(x => x.includes('db_cmd')).join('\n'));
  check('bouton COPIER L2', (await pg.textContent('#sl-copy')) === 'COPIER L2');
  await pg.click('#sl-copy'); await pg.waitForTimeout(250);
  check('COPIER L2 -> C,2', (await sent()).includes('C,2'));
  check('presse-papiers L2 preset 3 (tout de suite)', (await pg.textContent('#sl-clip')).includes('L2 · preset 3'));
  await pg.evaluate(s => wwr_onreply('EXTSTATE\tnowundo_tw\tsl_vals\t' + s + '\n'), sv(2, 3, 1));
  await pg.click('.sl-row[data-i="4"] .sl-st'); await pg.waitForTimeout(250);
  check('toucher la ligne 4 -> SEL,4', (await pg.evaluate(() => SENT.join('\n'))).includes('SEL,4') && (await pg.textContent('#sl-paste')) === 'COLLER SUR L4');
  await pg.click('#sl-paste'); await pg.waitForTimeout(250);
  check('COLLER L4 -> P,4', (await sent()).includes('P,4'));
  await pg.click('#sl-pall'); await pg.waitForTimeout(250);
  check('COLLER SUR TOUS -> P,a', (await sent()).includes('P,a'));
  await pg.click('.sl-row[data-i="3"] .sl-p[data-k="4"]'); await pg.waitForTimeout(250);
  check('preset 4 de L3 -> R,3,4', (await sent()).includes('R,3,4'));
  await pg.click('.sl-row[data-i="1"] [data-a="O"]'); await pg.waitForTimeout(250);
  check('SLICER L1 -> O,1', (await sent()).includes('O,1'));
  await pg.screenshot({ path: 'tools/slicer_web.png' });
  check('pas d\'erreur JS', errs.length === 0, errs.join(' | '));
  console.log(fails ? fails + ' ECHEC(S) sur ' + n : 'TOUT OK (' + n + ')');
  await b.close();
})();
