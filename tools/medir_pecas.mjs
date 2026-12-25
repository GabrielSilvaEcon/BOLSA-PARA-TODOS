// Mede o contorno de cada chapéu e óculos do avatar e grava em adventurer.json ("so_peca": id -> "x y lado"),
// para o app mostrar a peça sozinha, sem o rosto (Extrato da Loja). Rode depois de incluir uma peça nova:
//   NODE_PATH=$(npm root -g) node tools/medir_pecas.mjs
import { createRequire } from 'module';
import { readFileSync, writeFileSync } from 'fs';
const { chromium } = createRequire(import.meta.url)('playwright');
const arq = new URL('../app/assets/personagem/adventurer.json', import.meta.url);
const p = JSON.parse(readFileSync(arq, 'utf8'));
const pecas = { ...Object.fromEntries(Object.entries(p.glasses).map(([k, s]) => [k, `<g transform="translate(-161 -83)">${s}</g>`])), ...p.loja };
const nav = await chromium.launch(), pg = await nav.newPage();
const so = await pg.evaluate((pecas) => {
  const r = {};
  for (const [id, s] of Object.entries(pecas)) {
    document.body.innerHTML = `<svg xmlns="http://www.w3.org/2000/svg" width="762" height="762" viewBox="0 0 762 762" fill="none"><g id="g">${s}</g></svg>`;
    const b = document.getElementById('g').getBBox({ stroke: true }), lado = Math.max(b.width, b.height) + 24;
    r[id] = [b.x + b.width / 2 - lado / 2, b.y + b.height / 2 - lado / 2, lado].map((v) => Math.round(v)).join(' ');
  }
  return r;
}, pecas);
await nav.close();
p.so_peca = so;
writeFileSync(arq, JSON.stringify(p));
console.log(so);
