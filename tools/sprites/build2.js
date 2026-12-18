// gen2.js 실행 → godot/assets/chars/*.png (시트) + 미리보기
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
(async () => {
  const out = path.join(__dirname, '../../godot/assets/chars'); fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch(); const p = await b.newPage();
  p.on('pageerror', e => console.log('ERR', e.message));
  await p.setContent('<html><body></body></html>');
  await p.addScriptTag({ path: path.join(__dirname, 'gen2.js') });
  const sheets = await p.evaluate(() => window.SHEETS);
  for (const [k, u] of Object.entries(sheets)) fs.writeFileSync(path.join(out, k + '.png'), Buffer.from(u.split(',')[1], 'base64'));
  const only = (process.argv[3] || '').split(',').filter(Boolean);
  const list = Object.entries(sheets).filter(([k]) => !only.length || only.includes(k));
  // 미리보기: 각 캐릭터 대기0·걷기 4장·공격 4장·피격 1장, 5배
  await p.setContent('<body style="margin:0;background:#2a3a3a">' + list.map(([k, u]) => `<div style="display:flex;gap:4px;margin:4px">${[[0,0],[1,0],[1,3],[1,6],[1,9],[2,2],[2,4],[2,5],[2,8],[3,1]].map(([r,i])=>`<div style="width:240px;height:280px;background:url(${u}) -${i*48*5}px -${r*56*5}px/${1152*5}px ${224*5}px;image-rendering:pixelated"></div>`).join('')}</div>`).join('') + '</body>');
  await p.setViewportSize({ width: 2460, height: 100 });
  await p.screenshot({ path: process.argv[2], fullPage: true });
  await b.close(); console.log('chars:', Object.keys(sheets).join(','));
})();
