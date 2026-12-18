// gen.js를 Chromium에서 실행해 godot/assets/sprites/*.png 로 저장
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
(async () => {
  const out = path.join(__dirname, '../../godot/assets/sprites');
  fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch(); const p = await b.newPage();
  await p.setContent('<html><body></body></html>');
  await p.addScriptTag({ path: path.join(__dirname, 'gen.js') });
  const sheets = await p.evaluate(() => window.SHEETS);
  for (const [k, url] of Object.entries(sheets)) fs.writeFileSync(path.join(out, k + '.png'), Buffer.from(url.split(',')[1], 'base64'));
  // 미리보기(8배 확대)
  await p.setContent('<body style="margin:0;background:#2d5a5c">' + Object.values(sheets).map(u => `<img src="${u}" style="width:1024px;image-rendering:pixelated;display:block;margin:4px">`).join('') + '</body>');
  await p.setViewportSize({ width: 1040, height: 8 * 264 });
  await p.screenshot({ path: process.argv[2] || path.join(out, '../preview_sprites.png'), fullPage: true });
  await b.close(); console.log('sprites:', Object.keys(sheets).join(', '));
})();
