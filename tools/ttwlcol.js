// 9 dec. : Twister web : fond + pastille "LOOPER n" a la couleur du looper (pages 4 / 5 / 6 / 9), pastilles de groupe, page 9.
// Usage : node tools/ttwlcol.js [dossier des captures]
const { chromium } = require('playwright');
(async () => {
  const out = process.argv[2] || '.';
  const b = await chromium.launch();
  const pg = await b.newPage({ viewport: { width: 520, height: 760 }, deviceScaleFactor: 1 });
  const errs = []; pg.on('pageerror', e => errs.push(e.message)); pg.on('console', m => { if (m.type() === 'error') errs.push(m.text()); });
  await pg.route('**/main.js', r => r.fulfill({ contentType: 'text/javascript', body:
    'window.SENT=[];function wwr_req(x){SENT.push(decodeURIComponent(x))};function wwr_start(){};function wwr_req_recur(){};' }));
  await pg.route('http://x/NowUndo.html', r => r.fulfill({ contentType: 'text/html', path: require('path').join(__dirname, '../NowUndo/Scripts/V3.21/NowUndo.html') }));
  await pg.goto('http://x/NowUndo.html');
  await pg.click('.tab[data-view="twister"]');
  let fails = 0; const ck = (c, m) => { console.log((c ? 'OK    ' : 'ECHEC ') + m); if (!c) fails++; };
  const send = (k, v) => pg.evaluate(([k, v]) => wwr_onreply('EXTSTATE\tnowundo_tw\t' + k + '\t' + v + '\n'), [k, v]);
  await send('tw_ktick', '3.18-web@1');
  await send('tw_knobs', '4,L3,D9C72E|0:0.500:Slices:8:F2D933:pg2|1:0.200:Rate:1/8:F2D933:g2|5:0.700:Mix:70%:F2D933:');
  await pg.waitForTimeout(80);
  ck(await pg.isVisible('#tw-lsel') && (await pg.textContent('#tw-lsel')) === 'LOOPER 3', 'page 4 : pastille LOOPER 3');
  const bg = await pg.evaluate(() => getComputedStyle(document.getElementById('tw-page')).backgroundColor);
  ck(bg.indexOf('217, 199, 46') >= 0, 'fond teinte a la couleur du looper (' + bg + ')');
  const dots = await pg.evaluate(() => [...document.querySelectorAll('.tw-knob .gdot')].map(d => d.style.display === 'block' ? getComputedStyle(d).backgroundColor : ''));
  ck(dots[0] === 'rgb(160, 0, 42)' && dots[1] === 'rgb(160, 0, 42)' && dots[5] === '', 'pastilles du groupe 2 en bordeaux, pas sur un knob non paire ' + JSON.stringify(dots.slice(0, 6)));
  await pg.screenshot({ path: out + '/tw_web_p4.png' });
  await send('tw_knobs', '2|0:0.5:L1 Pitch:+0:E07AB8:pg1|1:0.5:L2 Pitch:+0:E07AB8:p');
  await pg.waitForTimeout(80);
  ck(!(await pg.isVisible('#tw-lsel')), 'page 2 : pas de pastille looper');
  ck((await pg.evaluate(() => document.getElementById('tw-page').style.backgroundColor)) === '', 'page 2 : fond normal');
  const d2 = await pg.evaluate(() => getComputedStyle(document.querySelectorAll('.tw-knob .gdot')[0]).backgroundColor);
  ck(d2 === 'rgb(255, 122, 0)', 'page 2 : pastille du groupe 1 en orange (' + d2 + ')');
  await send('tw_knobs', '9,L6,3866EB|0:0.4:In:40%:FF6060:|1:0.9:Out:90%:FF6060:g4');
  await pg.waitForTimeout(80);
  ck((await pg.textContent('#nav-tw button.sel')) === '9 Loop', 'page 9 Looper affichee (barre de navigation)');
  ck((await pg.textContent('#tw-lsel')) === 'LOOPER 6', 'page 9 : LOOPER 6');
  await pg.screenshot({ path: out + '/tw_web_p9.png' });
  await pg.click('#nav-tw button >> nth=8');
  ck((await pg.evaluate(() => SENT)).some(x => x.indexOf('PAGE,9') >= 0), 'clic page 9 -> commande PAGE,9');
  ck(errs.length === 0, 'aucune erreur JS ' + JSON.stringify(errs));
  console.log(fails === 0 ? 'TOUT OK' : fails + ' echec(s)');
  await b.close();
})();
