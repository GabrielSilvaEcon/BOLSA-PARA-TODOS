// Mede o contorno de cada peça do avatar e grava em adventurer.json ("so_peca": "campo/id" -> "x y lado"),
// para o app mostrar a peça sozinha, sem o rosto (editor, Loja, Coleção, prêmios). Rode depois de incluir uma peça nova:
//   NODE_PATH=$(npm root -g) node tools/medir_pecas.mjs
import { createRequire } from 'module';
import { readFileSync, writeFileSync } from 'fs';
const { chromium } = createRequire(import.meta.url)('playwright');
const arq = new URL('../app/assets/personagem/adventurer.json', import.meta.url);
const p = JSON.parse(readFileSync(arq, 'utf8'));
// campo do avatar -> grupo do pacote e começo do nome das peças desenhadas para o jogo (grupo "loja"); os chapéus são as que sobram
const campos = { cabelo: ['hair'], olhos: ['eyes'], sobrancelhas: ['eyebrows'], boca: ['mouth'], detalhe: ['features', 'det_'], oculos: ['glasses', 'oc_'], brinco: ['earrings', 'br_'], barba: [null, 'barba_'], piercing: [null, 'pi'] };
const minimo = { detalhe: 110, piercing: 90, brinco: 80 }; // uma pinta não pode virar uma bola do tamanho do cartão
const pecas = {}, usadas = new Set();
for (const [campo, [grupo, pre]] of Object.entries(campos)) {
  for (const [id, s] of Object.entries(p[grupo] ?? {})) pecas[`${campo}/${id}`] = `<g transform="translate(-161 -83)">${s}</g>`;
  for (const [id, s] of Object.entries(p.loja)) if (pre && id.startsWith(pre)) (pecas[`${campo}/${id}`] = s), usadas.add(id);
}
for (const [id, s] of Object.entries(p.loja)) if (!usadas.has(id)) pecas[`chapeu/${id}`] = s;
const nav = await chromium.launch(), pg = await nav.newPage();
p.so_peca = await pg.evaluate(([pecas, minimo]) => {
  const r = {};
  for (const [id, s] of Object.entries(pecas)) {
    document.body.innerHTML = `<svg xmlns="http://www.w3.org/2000/svg" width="762" height="762" viewBox="0 0 762 762" fill="none"><g id="g">${s}</g></svg>`;
    const b = document.getElementById('g').getBBox({ stroke: true }), lado = Math.max(b.width, b.height, minimo[id.split('/')[0]] ?? 0) + 24;
    r[id] = [b.x + b.width / 2 - lado / 2, b.y + b.height / 2 - lado / 2, lado].map((v) => Math.round(v)).join(' ');
  }
  return r;
}, [pecas, minimo]);
await nav.close();
writeFileSync(arq, JSON.stringify(p));
console.log(Object.keys(p.so_peca).length, 'peças medidas');
