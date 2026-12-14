// Gera app/assets/personagem/adventurer.json com as peças SVG do estilo "Adventurer" (Lisa Wischofsky, CC BY 4.0).
// Uso: npm i @dicebear/adventurer@9.2.2 && node tools/exportar_adventurer.mjs
// Cores viram marcadores {{pele}} e {{cabelo}}; o app troca pela cor escolhida.
import * as C from '@dicebear/adventurer/lib/components/index.js';
import fs from 'fs';
const colors = {skin: '{{pele}}', hair: '{{cabelo}}'};
const out = {};
for (const [g, obj] of Object.entries(C)) {
  out[g] = {};
  for (const [k, f] of Object.entries(obj)) out[g][k] = f({}, colors).replace(/\s+/g, ' ');
}
fs.writeFileSync('app/assets/personagem/adventurer.json', JSON.stringify(out));
