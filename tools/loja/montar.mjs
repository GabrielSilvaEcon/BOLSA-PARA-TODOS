// Monta a página da Google Play nos 4 idiomas: põe a legenda e a moldura do celular nas fotos, faz a imagem de destaque e o textos.md.
//   1. cd app && flutter test --enable-impeller test/capturas_play_test.dart --dart-define=CAPTURAS=/pasta
//   2. node tools/loja/montar.mjs /pasta      → docs/play/<idioma>/1-batalha.jpg … 8-aprender.jpg, destaque.jpg e docs/play/textos.md
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const { chromium } = createRequire(import.meta.url)('playwright');
const raiz = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..'), fotos = process.argv[2];
if (!fotos) throw new Error('Diga a pasta das fotos.');
const textos = JSON.parse(fs.readFileSync(path.join(raiz, 'tools/loja/textos.json'), 'utf8'));
const url = (p) => pathToFileURL(path.resolve(raiz, p)).href;
const LIMITE = { nome: 30, curta: 80, longa: 4000, novidades: 500 };
const NOMES = { 'pt-BR': 'Português (Brasil)', 'pt-PT': 'Português (Portugal)', en: 'Inglês', es: 'Espanhol (América Latina)' };

const estilo = `
@font-face{font-family:Lilita;src:url(${url('app/assets/fonts/LilitaOne-Regular.ttf')})}
@font-face{font-family:Rubik;font-weight:500;src:url(${url('app/assets/fonts/Rubik-Medium.ttf')})}
*{margin:0;box-sizing:border-box}body{overflow:hidden;background:#071224;font-family:Rubik;text-align:center}`;

const foto = (img, [titulo, frase]) => `<style>${estilo}
body{width:1080px;height:1920px;background:radial-gradient(900px 620px at 50% 12%,#1d5a78 0,#123a56 42%,#0a1c33 78%,#071224 100%)}
.t{position:absolute;top:52px;left:40px;right:40px;height:118px;display:flex;align-items:center;justify-content:center}
h1{font:400 104px/1 Lilita;white-space:nowrap;background:linear-gradient(#fff0b8 15%,#f6c14e 55%,#d98f22);-webkit-background-clip:text;color:transparent;filter:drop-shadow(0 5px 0 #06101f)}
p{position:absolute;top:186px;left:70px;right:70px;height:100px;display:flex;align-items:center;justify-content:center;font-size:40px;line-height:1.22;color:#e4eef6;text-wrap:balance}
.c{position:absolute;left:147px;top:316px;width:786px;height:1560px;border-radius:64px;padding:12px;background:linear-gradient(160deg,#f3cf7c,#8c6126 38%,#33475c 62%,#e0b058);box-shadow:0 26px 80px #000a,0 0 90px #3fb6e055}
.c div{width:100%;height:100%;border-radius:54px;overflow:hidden;background:#050a18}
.c img{width:100%;height:100%;object-fit:cover;object-position:top;display:block}
</style><div class=t><h1>${titulo}</h1></div><p>${frase}</p><div class=c><div><img src="${pathToFileURL(img).href}"></div></div>`;

const destaque = (frase) => `<style>${estilo}
body{width:1024px;height:500px;background:radial-gradient(620px 460px at 29% 45%,#1d5a78,#0f3049 55%,#081527)}
.i{position:absolute;right:0;top:0;width:560px;height:500px;background:url(${url('docs/play/icone-512.png')}) center/cover;-webkit-mask:linear-gradient(90deg,transparent,#000 34%)}
.l{position:absolute;left:34px;top:58px;width:470px;filter:drop-shadow(0 10px 24px #000b)}
p{position:absolute;left:34px;width:470px;top:346px;height:96px;display:flex;align-items:center;justify-content:center;font:400 38px/1.15 Lilita;color:#fff;text-shadow:0 3px 0 #06101f;text-wrap:balance}
</style><div class=i></div><img class=l src="${url('app/assets/resultado/logo_ouro.webp')}"><p>${frase}</p>`;

const navegador = await chromium.launch(), tmp = path.join(fotos, '_pagina.html');
const tira = async (pg, html, saida) => {
  fs.writeFileSync(tmp, `<!doctype html><meta charset=utf-8>${html}`); // em arquivo, para a página poder abrir as imagens do disco
  await pg.goto(pathToFileURL(tmp).href);
  await pg.evaluate(async () => {
    await document.fonts.ready;
    await Promise.all([...document.images].map((i) => i.decode()));
    const h = document.querySelector('h1'); // o título encolhe até caber numa linha
    for (let t = 104; h && h.scrollWidth > 1000 && t > 60; t -= 2) h.style.fontSize = `${t}px`;
  });
  await pg.screenshot({ path: saida, type: 'jpeg', quality: 90 });
};

let md = '# Textos da página na Google Play\n\nGerado por `node tools/loja/montar.mjs` a partir de `tools/loja/textos.json`. Para mudar um texto, mude lá.\n';
for (const [id, t] of Object.entries(textos)) {
  const pasta = path.join(raiz, 'docs/play', id), longa = t.longa.join('\n\n');
  for (const [k, v] of Object.entries({ nome: t.nome, curta: t.curta, longa, novidades: t.novidades })) {
    if (v.length > LIMITE[k]) throw new Error(`${id}: ${k} tem ${v.length} letras; o limite é ${LIMITE[k]}.`);
  }
  fs.mkdirSync(pasta, { recursive: true });
  for (const f of fs.readdirSync(pasta)) if (/^\d-.*\.jpg$/.test(f)) fs.rmSync(path.join(pasta, f)); // a ordem pode ter mudado
  const pg = await navegador.newPage({ viewport: { width: 1080, height: 1920 } });
  for (const [i, [nome, legenda]] of Object.entries(t.fotos).entries()) {
    await tira(pg, foto(path.join(fotos, `${id}_${nome}.png`), legenda), path.join(pasta, `${i + 1}-${nome}.jpg`));
  }
  await pg.setViewportSize({ width: 1024, height: 500 });
  await tira(pg, destaque(t.banner), path.join(pasta, 'destaque.jpg'));
  await pg.close();
  md += `\n## ${NOMES[id]}\n\n**Nome (${t.nome.length}/30)**\n\n\`\`\`\n${t.nome}\n\`\`\`\n\n**Descrição curta (${t.curta.length}/80)**\n\n\`\`\`\n${t.curta}\n\`\`\`\n\n**Descrição completa (${longa.length}/4000)**\n\n\`\`\`\n${longa}\n\`\`\`\n\n**Novidades da versão**\n\n\`\`\`\n${t.novidades}\n\`\`\`\n`;
}
fs.writeFileSync(path.join(raiz, 'docs/play/textos.md'), md);
fs.rmSync(tmp);
await navegador.close();
