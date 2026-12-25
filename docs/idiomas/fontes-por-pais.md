# Fontes das lições por país

As lições do Aprender em inglês, espanhol e português de Portugal não são só tradução: os exemplos, impostos, garantias, órgãos e exames são os de um país-base.

| Idioma do app | País-base |
|---|---|
| Inglês | Estados Unidos |
| Espanhol | México |
| Português (Portugal) | Portugal |

- **Consulta das fontes:** 25/12/2026 (Trading, Criptomoedas e Educação financeira: dezembro de 2026).
- **Próxima revisão:** dezembro de 2027, ou antes se mudar uma lei citada aqui. Impostos, limites de garantia e exames mudam quase todo ano.
- **Certificações:** um profissional certificado de cada país deve conferir antes de o jogo ser divulgado lá. O jogo não tem vínculo com FINRA, NASAA, AMIB, CMVM ou ANBIMA, e a nota de 70% do simulado é só uma referência.
- **Como mudar um texto:** `app/assets/idiomas/licoes/{en,es,pt-PT}.json` (a chave é o texto em português do Brasil). A resposta certa fica sempre na mesma posição da lista em todos os idiomas. Depois, rode `python3 -m pytest test_licoes_idiomas.py`.

"A conferir" marca o que não foi lido numa fonte oficial nesta consulta e deve ser o primeiro ponto da próxima revisão.

## Estados Unidos

**Investimentos**
- Títulos do Tesouro e I bonds: treasurydirect.gov/marketable-securities/treasury-bonds, treasurydirect.gov/savings-bonds/i-bonds
- Ganhos de capital, limite de US$ 3.000 por ano de prejuízo: irs.gov/taxtopics/tc409, irs.gov/publications/p550
- Wash sale (30 dias antes ou depois): investor.gov/introduction-investing/investing-basics/glossary/wash-sales
- REITs: sec.gov/files/reits.pdf. FDIC, US$ 250.000: fdic.gov
- A conferir: isenção federal dos juros de títulos municipais.

**Certificações**
- SIE (75 perguntas, 1h45, nota 70, sem empresa patrocinadora, vale 4 anos; regra de repetição muda em 19/01/2027): finra.org, página do SIE
- Series 65 (130 perguntas, 92 para passar): finra.org e nasaa.org
- Investidor credenciado (US$ 1 milhão sem a casa, ou Series 7, 65 ou 82): sec.gov, investor.gov
- Retenção de 24% (backup withholding): irs.gov/taxtopics/tc307
- Saque obrigatório não feito, 25%: irs.gov/retirement-plans/retirement-plan-and-ira-required-minimum-distributions-faqs
- Mudança de política fundamental de um fundo exige voto dos acionistas: sec.gov/divisions/investment/guidance/rule35d-1faq.htm
- A conferir: qualified purchaser (US$ 5 milhões), Regulation Best Interest, 10% de imposto extra antes de 59 anos e meio.

**Cartões e Economizar**
- Multas de cartão, Regulation Z: consumerfinance.gov/rules-policy/regulations/1026/55 e a regra de multas anulada em 2025
- Relatórios de crédito grátis: consumer.ftc.gov/articles/free-credit-reports
- Programas de pontos: relatório do CFPB de maio de 2024; delta.com; aa.com/aadvantageterms; taxas de segurança: tsa.gov

**Especializações**
- Golpes: consumer.ftc.gov/articles/what-do-if-you-were-scammed, reportfraud.ftc.gov, perguntas do CFPB sobre transferências (Regulation E)
- Autônomos (15,3%, a partir de US$ 400): irs.gov, página de self-employment tax; publicações 334 e 583; EIN grátis: consumer.ftc.gov
- Aposentadoria: ssa.gov/pubs/EN-05-10035.pdf e EN-05-10072.pdf; limites do IRA em 2026 (US$ 7.500 e US$ 8.600): irs.gov
- Leasing: consumerfinance.gov (pergunta 815), federalreserve.gov/pubs/leasing
- A conferir: aconselhamento de crédito, FDCPA, plano 529.

**Trading, Criptomoedas e Educação financeira:** SEC, investor.gov, FinCEN, FDIC, CFPB (Regulation Z §1026.7), BLS (CPI).

## México

**Investimentos**
- Cetes, Bonos M e Udibonos: guia "Aprende a invertir" do cetesdirecto (gob.mx), banxico.org.mx/elib/mercado-valores-gub
- Retenção de 0,90% em 2026: cefp.gob.mx/publicaciones/nota/2025/notacefp1472025.pdf
- Ações em bolsa, 10% (art. 129 da LISR; prejuízos por 10 anos): wwwmat.sat.gob.mx/articulo/59621/articulo-129, sdv.com.mx/compendio/ley-isr/articulo-129
- SOFIPO, isenção até 5 UMA: idconline.mx (22/12/2026), expansion.mx (25/03/2026). IPAB, 400 mil UDIs, e Prosofipo, 25 mil: cnbv.gob.mx
- FIBRAs, 95%: vlex, EY/El Financiero, rankia.mx (fontes secundárias)

**Certificações**
- Figuras 1, 2 e 3 da AMIB: credly.com (Series 100 e 200), guia da Series 210 em efpa.es, rankia.mx; Guía de certificación 2022 da BMV
- Prospecto, DICI, operadora e valuadora: gob.mx (Ruta_Critica.pdf), prospectos da GBM, Banorte e Compass; aprovação do prospecto pelo conselho da operadora e pela CNBV: White & Case (09/2022) e prospecto da Compass
- Aportes dedutíveis para a aposentadoria (10% da renda, até 5 UMA): sat.gob.mx/minisitio/DeduccionesPersonales/aportaciones_complementarias.html
- A conferir: o valor em UDIs do "inversionista calificado". O texto não cita número.

**Cartões e Economizar**
- condusef.gob.mx (comparador de comissões, acordo do extrato de conta), burodecredito.com.mx
- Cartão sem anuidade: expansion.mx (15/08/2023). Taxa de aeroporto (TUA): expansion.mx (23/11/2026)

**Especializações**
- Golpes por SPEI e entidades falsas: condusef.gob.mx (Comunicado 90, alertas e SIPRES)
- RESICO: idconline.mx (14/01/2026). A mudança de limite para 2027 não foi confirmada: conferir.
- IMSS, trabalhadores independentes e Modalidad 10: imss.gob.mx
- Autofinanciamento: gob.mx/PROFECO (Sistemas_de_autofinanciamiento.pdf)
- A conferir: CEP do Banxico, REDECO, Modalidad 40, Infonavit, ISAI.

**Trading, Criptomoedas e Educação financeira:** Banxico, SHCP, CNBV, IPAB, CONDUSEF, INEGI (INPC).

## Portugal

**Investimentos**
- Certificados de Aforro, Série F: gov.pt, ctt.pt, IGCP
- Mais-valias (28%; exclusões de 10%, 20% e 30%, Lei 31/2024) e cripto (365 dias, DL 97/2026): info.portaldasfinancas.gov.pt, eco.sapo.pt, deco.proteste.pt
- Prejuízos por cinco anos com englobamento; Anexos G e J: cgd.pt (Saldo Positivo), deco.proteste.pt (03/2026), PIV 13400 da Autoridade Tributária
- Garantia de 100.000 €: fgd.pt. Indemnização de 25.000 €: brochura do SII (CMVM, todoscontam.pt)
- SIGI: DL 19/2019 e Lei 97/2019. Imposto do selo, 4% nas comissões financeiras: verba 17.3.4 da Tabela Geral (info.portaldasfinancas.gov.pt)
- PPR (400, 350 e 300 €) e devolução do benefício com mais 10% por ano: art. 21.º do EBF, PIV 25012, cgd.pt

**Certificações**
- Formação de 80 e 130 horas: Regulamento da CMVM n.º 3/2018 (conferir a versão consolidada)
- Investidor profissional a pedido (dois de três critérios; 500.000 €): art. 317.º-B do Código dos Valores Mobiliários
- Branqueamento: Lei n.º 83/2017 (dever de não divulgação no art. 54.º), Portaria 310/2018 (comunicação ao DCIAP e à UIF), art. 368.º-A do Código Penal
- Código de Governo das Sociedades do IPCG, "cumprir ou explicar": cms.law, ecgi.global
- Fundos fechados e assembleia de participantes: Regime da Gestão de Ativos (DL 27/2023), guia da PLMJ, ecija.com
- A conferir: as três fases do branqueamento e o papel do depositário vieram de conhecimento geral.

**Cartões e Economizar**
- clientebancario.bportugal.pt (incumprimento, perguntas frequentes), bportugal.pt (mapa de responsabilidades de crédito), DL 133/2009, flytap.com
- A conferir: a Diretiva (UE) 2023/2225 vale desde 20/11/2026 e a lei portuguesa que a aplica não foi encontrada.

**Especializações**
- Trabalho independente e isenção: gov.pt, seg-social.pt
- Pensão de velhice (66 anos e 9 meses; 15 anos): Portaria 358/2024/1, gov.pt
- Reembolso antecipado: clientebancario.bportugal.pt. Burlas MB WAY: deco.proteste.pt, postal.pt. Leasing: DL 149/95, cgd.pt
- A conferir: PARI, PERSI, confirmação do beneficiário, bolsas de estudo.

**Trading, Criptomoedas e Educação financeira:** Banco de Portugal, CMVM, Lei n.º 69/2025, INE (IPC).
