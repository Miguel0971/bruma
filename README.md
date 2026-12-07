# Bruma

Protótipo jogável em 3D (Three.js, um único arquivo HTML) de uma entidade feita de bruma: física amorfa inspirada em Carrion, fluidez aérea e a mecânica alomântica de empurrar e puxar metais de Mistborn.

## Como rodar

Abra `index.html` em um navegador moderno. O Three.js 0.160 é carregado do CDN jsdelivr, então é preciso estar online. Se o navegador bloquear módulos em `file://`, sirva a pasta localmente:

```bash
python3 -m http.server 8000
```

e acesse http://localhost:8000.

O mundo é gerado a partir de uma semente: `index.html?seed=1234` cria outro mapa, sempre igual para a mesma semente (padrão 20261204).

Outros parâmetros de URL:
- `?hora=22` fixa a hora do dia (0–24);
- `?gfx=alta` ou `?gfx=leve` trava a qualidade gráfica e desliga o ajuste automático.

## Controles

| Tecla | Ação |
|---|---|
| WASD | mover |
| Mouse | girar a câmera (clique para capturar o ponteiro) |
| Botão esquerdo | empurrar aço (retícula azul) · braço esquerdo (retícula laranja) |
| Botão direito | puxar aço (retícula azul) · braço direito (retícula laranja) |
| C | modo braços: os cliques sempre agarram |
| Roda do mouse | encurta / alonga os braços |
| Shift (segurar) | dispersar em bruma (10 kg) |
| Espaço | salto / impulso de bruma |
| E / Q (segurar) | compactar (140 kg; 300 kg no nível 3) / aliviar até 25 kg |
| Q (no ar) | Mergulho de Impacto: queda de meteoro + onda de choque |
| Espaço (puxando âncora, perto dela) | Estilingue: impulso extra (perfeito a < 2,6 m) |
| F ou botão do meio | travar alvo metálico |
| R | reiniciar fase no último checkpoint (mantém o nível de evolução) |
| T | reiniciar puzzles |
| G (segurar) | chicote de bruma: lança um braço extra na mira (dois no nível 3) |
| X | Estilhaço de Aço: empurrão de 360° em todos os metais próximos (nível 2+) |
| 1 · 2 · 3 · 4 ou roda | alternar Bruma · Territa · Água Marinha · Volcanita (a roda muda o braço quando um braço está agarrado ou no modo C) |
| Espaço (Água Marinha submersa) | jato de pressão na direção da câmera · segurar sobe, Q desce |
| Espaço (Volcanita dispersa) | segurar para planar |
| J | painel de missões (abrir / fechar) |
| Tab | guia de campo: controles, brumas, alomancia, inimigos e evolução (← → troca a aba) |
| N | ciclo dia/noite acelerado · dia fixo · noite fixa |
| B | qualidade gráfica: Alta (bloom, resolução total) / Leve |
| M | som ligado / mudo |
| Z | Tempestade de Dissipação: liga / desliga (também no menu) |
| V ou clique no minimapa | zoom do minimapa (70 · 140 · 280 m) |
| Esc | pausa (volume, tremor de tela, controles) |

## Etapas

- **Etapa 1 — Movimento e física alomântica:** corpo de metaballs com orbes em Verlet, tentáculos que escalam, estados condensado/disperso com teto de 6 m, empurrar e puxar com ação e reação reais (ancoragem por atrito de Coulomb), arena de testes.
- **Etapa 2 — Braços de bruma e Torre de Testes:** dois braços como restrições mola-amortecedor, corpos articulados (alavanca e ponte levadiça com torque real), e três desafios: grade + bloco + botão, abismo com vigas suspensas, e a balança de massa da ponte. Rastro de bruma em alta velocidade, névoa exponencial e brilho azul proporcional à força.
- **Etapa 3 — Combate, inimigos e evolução:**
  - **Inimigos:** Guardas Inquisidores (lança de aço) e Brutos Blindados (escudo) patrulham a arena e a torre.
    - Os inimigos são corpos no mesmo solver de física. Têm cone de visão com linha de visada, estados de patrulha, busca, alerta e ataque, e sensores de parede e de borda, então não caem sozinhos em abismos.
    - **Guarda:** puxe a lança da mão dele para desarmá-lo, ou empurre-o pela armadura contra paredes e abismos.
    - **Bruto:** planta o escudo contra empurrões frontais. Ataque pelas costas ou arremesse metal pesado nele (dano por p = m·v).
  - **Combate:** o chicote de bruma (braço) causa dano em inimigos expostos ou atordoados. Ao ser atingido, você perde coesão e derrama bruma no chão.
  - **Evolução:** a essência dos derrotados restaura coesão e faz a criatura evoluir.
    - Espectro Denso (2 abates): corpo 30% maior, 3 braços, teto de 10 m e Estilhaço de Aço.
    - Soberano das Brumas (5 abates): 4 braços, linhas de aço de 48 m, 300 kg para esmagar ao cair e aura orbital.
- **Etapa 4 — Áudio procedural e polimento:**
  - **Áudio:** `SoundEngine` em Web Audio API, 100% sintetizado (sem nenhum arquivo de áudio).
    - Vento de bruma: ruído rosa/marrom filtrado, agudo e etéreo quando disperso, grave com sub-grave quando condensado.
    - Ressonância alomântica: osciladores com FM cujo pitch segue a distância e a força.
    - Impactos: ruído branco com ressonadores inarmônicos, que escalam com a velocidade e a massa.
    - Eventos: estalos dos braços e tentáculos, acordes graves de absorção e de evolução, drone de caverna com reverberação e gotas distantes.
  - **Polimento:**
    - dicas contextuais na primeira vez que algo aparece;
    - tremor de tela em grandes impactos e no Estilhaço;
    - tela de queda com R para reiniciar a fase sem perder a evolução;
    - tela inicial sobre uma câmera orbitando a arena e resumo final ao limpar a torre.
  - **Performance:** vetores e opções de raycast pré-alocados, um pool fixo de luzes (evita recompilar shaders) e o HUD atualizado a 30 Hz.

- **Etapa 5 — Mundo aberto procedural:**
  - **Arquitetura** (pensada para portar a ModuleScripts do Roblox / Luau):
    - `GAME_CONFIG`: dados puros. Física (`CFG`), câmera, mundo, água, atributos elementais, status dos inimigos e níveis de evolução.
    - `GameState`: jogador, inventário de essências, missões, bruma equipada e biomas visitados. `serialize()` gera JSON simples.
    - `WorldGenerator`: Simplex 2D com semente (`mulberry32`), gera o heightfield, os biomas e os objetos de forma determinística.
    - Renderização (malhas instanciadas, shaders) e `SoundEngine` ficam separados dos dados.
  - **Mundo de 640 × 640 m** em volta da arena e da Torre de Testes, com 4 biomas que se misturam suavemente:
    - **Planície das Brumas** (centro): colinas suaves, ruínas e vigas de aço expostas.
    - **Desfiladeiros de Pedra** (norte): rochas densas, passagens estreitas e veios de minério.
    - **Costa e Oceano Profundo** (sul/leste): lagoas, recifes submersos e plataformas de aço flutuantes. A água tem empuxo e arrasto, e inimigos de armadura se afogam.
    - **Caldeira Vulcânica** (oeste): chão escuro rachado e brilhante, forjas antigas e gêiseres cíclicos que lançam corpos para o alto.
  - **Colisão:** altura bilinear h(x,z) para o terreno, caixas para rochas, ruínas e pontes, e uma grade espacial de 8 m para consultas rápidas.
  - **Movimento:**
    - coyote time de 0,15 s;
    - câmera em mola crítica;
    - transição sólido ↔ bruma interpolada;
    - o corpo condensado desliza em encostas acima de ~37°.
  - **Elementos:** cada essência vem do bioma do inimigo e libera uma bruma.
    - Ferrosa: +25% de força alomântica.
    - Salina: nada com facilidade.
    - Ígnea: gêiseres lançam mais alto.
  - **HUD:** bússola com bioma e direção da torre.
  - **Performance:**
    - todas as partículas num único `InstancedMesh` (uma draw call);
    - corpos a mais de 140 m "dormem".

- **Etapa 6 — Brumas elementais e santuários:**
  - **As 4 brumas:** cada uma muda cor, partículas, a camada de som contínua e a física. A Bruma é a inicial; as outras se desbloqueiam no cristal de ressonância de cada bioma ou com a essência de um inimigo de lá.
    - **Bruma (1):** alcance alomântico +25% (a curva de força continua a do nível), controle aéreo 30% maior. É a única fina o bastante para atravessar grades.
    - **Territa (2):** tração absoluta em rocha: escala paredes e tetos de pedra e não desliza em encostas. Massa máxima ×3 com E (420 kg no nível 1), funde-se à rocha porosa e quebra placas rachadas pelo impacto (p = m·v).
    - **Água Marinha (3):** flutuação neutra e nado 3D seguindo a câmera, jatos de pressão (Espaço) e não perde coesão na água. As outras brumas perdem.
    - **Volcanita (4):** imune ao calor da Caldeira (as outras perdem coesão lá dentro). Ignora o teto da bruma em gêiseres e correntes ascendentes e plana segurando Espaço. Superaquece os metais que puxa, empurra ou agarra; armaduras incandescentes ferem inimigos.
  - **7 enigmas em 5 santuários** (posições geradas pela semente, marcados na bússola com ✧). Cada santuário salva um ponto de retorno e guarda um baú metálico selado com uma relíquia:
    1. **Ruínas do Pêndulo** (Planície): uma alavanca antiga desperta uma argola de aço a mais de 32 m (só o alcance da Bruma chega). O baú está numa jaula de grade.
    2. **Santuário Oculto** (Desfiladeiros): atravessar a parede porosa como Territa e quebrar o piso rachado caindo com massa extrema.
    3. **Câmara da Tonelagem** (Desfiladeiros): placa de pressão que exige 380 kg (Territa + E) para erguer o portão de aço.
    4. **Ruínas Submersas** (Costa): girar uma turbina antiga com jatos de Água Marinha ou com os braços para abrir a câmara.
    5. **Soquete da Maré** (Costa): levar a esfera de aço do fundo até o soquete na superfície, puxando ou empurrando.
    6. **Altar da Resina** (Caldeira): subir pela corrente ascendente como Volcanita e derreter a resina que lacra o baú.
    7. **Forja Térmica** (Caldeira): aquecer o lingote de aço até brilhar e levá-lo ao sensor térmico.
  - **Física nova:** colunas térmicas, placas quebráveis por impulso, rocha porosa, placas de tonelagem, turbinas como dobradiças de rotação livre (com limite de rotação), calor por metal e sensores térmicos.

- **Etapa 7 — Inimigos por bioma, missões e HUD modular:**
  - **Inimigos novos:** cada um usa a física de um jeito diferente e deixa essências do seu bioma.
    - **Colosso de Obsidiana** (Desfiladeiros): placas de pedra seguram qualquer empurrão. Para quebrar a postura, caia sobre ele como Territa segurando E ou arremesse as vigas soltas da área. Com a postura quebrada, fica 4 s exposto.
    - **Arpoeiro Anfíbio** (Costa): dispara um arpão de aço preso a um cabo de 28 m. Puxar o arpão com força derruba o arpoeiro. Disperso, o arpão escorrega; submerso como Água Marinha, ele não te vê.
    - **Piromante Forjador** (Caldeira): ondas de calor desfazem as brumas comuns e impedem condensar por alguns segundos; a Volcanita resiste. Os martelos de aço que ele arremessa podem ser empurrados de volta (p = m·v).
    - **Caçador de Brumas** (elite nômade): voa por propulsão de aço como o jogador, contra-empurra quando é mirado e investe. A IA é o protótipo do oponente para um futuro Battle Royale.
    - O código de cada um fica em `BRAINS[tipo]`, com ganchos `build`, `think`, `step`, `attack`, `impact`, `whip` e `render` sobre a máquina de estados comum (patrulha → busca → alerta → ataque).
  - **Missões (`QuestManager`):** missões descobertas ao explorar ou ao ler os **Monólitos Antigos** (5 no mapa). `QM.serialize()` devolve o progresso em JSON simples.
    - **Principal, "O Despertar dos Quatro Núcleos":** dominar as 4 brumas e ativar os 4 **Obeliscos Regionais**. Para ativar um obelisco, empurre a coroa de aço com a bruma do bioma por 1,6 s.
    - **Secundárias:** caçadas de elite (Colosso, Arpoeiros, Piromante, Caçador), desafios de tempo no ar (6 s e 12 s sem tocar o chão), santuários ocultos, a Torre, a exploração e a evolução.
  - **Energia elemental:** recurso de 100 pontos que regenera 80% mais rápido no bioma afim. É gasta por jatos da Água Marinha, escalada da Territa, aquecimento de metal pela Volcanita e absorção de ondas de calor (a Volcanita gasta 25 para anular o golpe).
  - **HUD modular** (pensada como ScreenGuis do Roblox): cada módulo tem `update()` e só escreve no DOM quando o valor muda.
    - **Status:** coesão, energia, massa, estado, velocidade, altura, nível de evolução e braços.
    - **Hotbar 1–4:** clicável, com brilho verde na bruma afim ao bioma atual.
    - **Missões (J):** painel lateral com objetivos e progresso.
    - **Radar / bússola:** obeliscos, santuários, metais próximos e hostis.
    - **Guia de campo (Tab):** controles, sinergias das brumas, alomancia, fraquezas dos inimigos e evolução. Pausa a simulação enquanto está aberto.
  - **Performance:**
    - o DOM do HUD é escrito só quando um valor muda;
    - as missões são avaliadas a 4 Hz e o radar a 10 Hz;
    - o painel de missões é reconstruído só quando o conteúdo muda;
    - a IA e os corpos dormem a mais de 140 m;
    - todas as partículas continuam numa única draw call.

- **Etapa 8 — Shaders GLSL, pós-processamento e atmosfera viva:**
  - **Corpo de bruma em `ShaderMaterial`** (núcleo, tentáculos e braços, com instancing):
    - **Vértices:** duas oitavas de ruído Simplex 3D deslocam a superfície ao longo da normal, como fumaça densa e viva. A turbulência cresce com a velocidade e dá um pico ao trocar de estado ou de bruma.
    - **Fragmento:** borda Fresnel translúcida e luminosa cuja cor muda suavemente com a bruma equipada.
      - Bruma: prata etérea com faixas que tremeluzem.
      - Territa: âmbar cristalino com facetas que faíscam ao sol.
      - Água Marinha: ciano bioluminescente com pulsos que percorrem o corpo.
      - Volcanita: crosta escura com rachaduras de magma pulsantes.
    - Mantém a API `.color`, `.emissive`, `.emissiveIntensity` e `.opacity`, então a simulação não mudou.
  - **Terreno com splatting procedural** no shader (`onBeforeCompile` do material PBR). Os pesos de bioma de cada vértice misturam padrão, rugosidade, metalicidade e relevo (bump por derivadas de tela):
    - Planície: grama com lâminas, manchas de musgo e flores.
    - Desfiladeiros: estratos de rocha e veios minerais metálicos que cintilam à noite.
    - Costa: areia úmida escura na linha d'água e ondulações acima.
    - Caldeira: basalto em placas (Voronoi) com juntas em brasa.
    - Os detalhes somem com a distância para evitar serrilhado.
  - **Água em `ShaderMaterial`:**
    - 4 ondas senoidais com normais analíticas e micro-ondulações de ruído;
    - reflexo Fresnel do céu e brilho especular do sol ou da lua;
    - espuma procedural na borda (a profundidade vem de uma textura half-float do heightfield) e nas cristas;
    - fica límpida quando você mergulha como Água Marinha. Com a câmera submersa, entram névoa azul-esverdeada e ondulação de tela.
  - **Pós-processamento com `EffectComposer`:**
    - cena em HDR half-float com MSAA 4×;
    - `UnrealBloomPass` com limiar alto, então só o que é HDR brilha: linhas de aço, núcleos, magma, cristais, brasas, sol e lua;
    - passe de grade: vinheta, tons frios à noite, efeito subaquático;
    - `OutputPass` aplica tone mapping ACES e sRGB.
  - **Ciclo dia/noite** acelerado (6 min por dia; `GAME_CONFIG.sky`). N alterna entre ciclo, dia fixo e noite fixa.
    - O sol e a lua movem a luz e as sombras; o céu tem disco solar, pôr do sol, lua e estrelas cintilantes.
    - À noite a névoa escurece e adensa, as linhas de aço ficam muito mais intensas no bloom e as bordas da bruma ganham destaque. O relógio aparece no topo da tela.
  - **Partículas ambientais por bioma**, na mesma draw call:
    - esporos que brilham à noite na Planície;
    - poeira mineral com faíscas metálicas nos Desfiladeiros;
    - bolhas sob a água e maresia na Costa;
    - brasas HDR subindo em espiral e cinzas caindo na Caldeira.
  - **Performance:**
    - todos os ruídos são procedurais na GPU (sem texturas para baixar);
    - o Voronoi só roda onde há peso de Caldeira ou calor;
    - o bloom trabalha a partir de meia resolução;
    - os uniforms são compartilhados entre os materiais de bruma;
    - **qualidade adaptativa:** abaixo de ~42 FPS por 5 s, o jogo reduz a resolução interna e depois desliga o bloom. B alterna manualmente.

- **Etapa 9 — Física avançada (cinemática inversa, destruição e ragdoll):**
  - **Tentáculos com IK:** cada tentáculo é uma cadeia de 12 nós (os braços, de 10).
    - Os nós internos têm inércia e gravidade (Verlet), então balançam e fazem barriga quando frouxos.
    - O FABRIK prende a raiz no corpo e a ponta no apoio; uma suavização limita a curvatura, e os nós não atravessam o terreno.
    - **Posicionamento procedural:** um leque de raios à frente do movimento procura chão, parede e laterais. Os apoios que ficam para trás se soltam, como os passos de uma criatura.
    - **Força real:** os tentáculos presos puxam o corpo para o apoio na direção do movimento e o pressionam contra a parede ao escalar. O objeto agarrado sofre a reação.
  - **Chicote com momento angular:** ao soltar um objeto preso por um braço, ω = r × v / |r|². A ponta transfere a velocidade tangencial ω × r ao objeto, que sai girando, e o corpo sente o coice.
  - **Estruturas destrutíveis** espalhadas pelo mundo:
    - torres de madeira podre (Planície, Costa e Desfiladeiros);
    - pilares de rocha fraturada (Desfiladeiros e Caldeira);
    - uma ponte suspensa por cabos de aço sobre um desfiladeiro;
    - lustres de ferro pendurados em arcos de pedra (arena e acampamento).
    - Cada estrutura tem uma "Viga de Aço Solta" de 90 kg por perto.
  - **Como quebrar:**
    - Arremessar metal rápido (p = m·v acima do limiar da madeira, da pedra ou da ponte) ou cair sobre a estrutura como Territa pesada (onda de choque proporcional ao impulso).
    - A estrutura se parte em fragmentos físicos com colisão e som de estilhaço. A pedra só quebra do ponto de impacto para cima. Os fragmentos somem depois de 12 s (máximo de 90).
  - **Cabos de aço:** um golpe concentrado parte o cabo; também partem uma viga arremessada contra ele, o chicote ou puxar o cabo com força por alguns segundos (ele range e solta faíscas antes de romper). Sem os cabos, a ponte desaba e o lustre cai como corpo metálico de 380 kg.
  - **Ragdoll:** inimigos derrotados viram um esqueleto Verlet de 5 pontos (quadril, pescoço, cabeça e pés), lançado na proporção do último impulso recebido. Ele colide com o terreno e as caixas, com atrito, e se dissolve depois. A armadura continua sendo alvo de aço.
  - **Golpes críticos:** golpes de alta energia cinética causam hitstop de 40 ms e uma onda de choque na tela, com aberração cromática, no passe de grade.
  - **Estabilidade numérica** (`GAME_CONFIG.phys`):
    - força máxima por corpo de `massa × 900 m/s²` e correção posicional de no máximo 0,6 m por contato;
    - os tentáculos puxam no máximo 6× o peso;
    - lançamento do ragdoll limitado a 22 m/s, fragmentos a 18 m/s e giro a 25 rad/s;
    - corpos com NaN voltam à origem, e nada sai dos limites (±330 m) nem passa do teto de 400 m.
  - **Limitação:** as caixas de colisão continuam alinhadas aos eixos (AABB). O giro de fragmentos e vigas é só visual.

- **Etapa 10 — Áudio 3D, Tempestade de Dissipação e preparação para o Battle Royale:**
  - **Áudio espacial:** toda voz com posição passa por um `PannerNode` com HRTF, e o ouvinte segue a câmera (posição, frente e cima) a cada quadro.
    - Emissores contínuos 3D, reatribuídos 4 vezes por segundo aos pontos mais próximos:
      - ondas nos 2 pontos mais próximos da linha da costa, com o volume "respirando" no ritmo da ondulação;
      - gêiseres, que borbulham em repouso e chiam forte na erupção;
      - zumbido dos 3 metais mais próximos, com tom pela massa e mais alto no alvo travado;
      - rugido da parede da tempestade, vindo do ponto da parede mais próximo.
    - Passos dos inimigos com baque pela massa, textura do chão pelo bioma (grama, cascalho, areia, basalto) e tilintar da armadura. Gotas e trovões também são posicionais.
  - **Trilha adaptativa procedural**, em Ré dórico, sincronizada num relógio de 16 avos com antecipação:
    - **Exploração:** pad de serras desafinadas num filtro que respira.
    - **Voo alomântico:** arpejos etéreos com eco.
    - **Combate / perigo:** baixo pulsante, batida cardíaca e um trítono grave, numa progressão mais sombria.
    - O estado vem do jogo: inimigos em alerta por perto, dano recente ou estar perto ou fora da zona viram combate; velocidade alta no ar vira voo. As camadas fazem crossfade, e a Música tem volume próprio no menu.
  - **Tempestade de Dissipação** (botão no menu ou Z):
    - Uma parede cilíndrica de energia (shader com ruído 3D, correntes e raios) fecha em 5 fases até um ponto seguro aleatório em terra. Os círculos são encaixados, então cada zona contém a próxima.
    - Fora da zona, a coesão drena (1,5 → 12 por segundo, anulando a regeneração); a tela fica violeta, com granulação e vinheta pulsante, e aparecem detritos.
    - Inimigos acordados fora da zona perdem vida, correm para dentro e, se morrem, são erguidos pela tempestade (ragdoll). O Caçador de Brumas usa os saltos de aço para voltar e, a cada fase, converge para perto de você.
    - Se a coesão zera, o evento termina e você volta ao checkpoint. Quem resiste à zona final vence.
    - Parâmetros em `GAME_CONFIG.storm`.
  - **Minimapa circular** (canto superior direito, 15 Hz), girando com a câmera, com:
    - terreno pré-renderizado (bioma, relevo sombreado, profundidade da água, caldeira);
    - âncoras de aço;
    - inimigos (em alerta, ou o Caçador, destacados);
    - obeliscos e santuários;
    - a área da tempestade, o próximo anel tracejado e uma seta para a zona segura;
    - a legenda mostra o raio e o estado da música.
  - **Gráficos no menu de pausa:** sombras (desligadas, baixas 1024 ou altas 2048), bloom e densidade de partículas (25, 50 ou 100%). As escolhas ficam salvas no navegador.
  - **Guia de migração para o Roblox:** um bloco de comentário no fim do `index.html` mapeia cada módulo para os serviços do Roblox Studio:
    - `ReplicatedStorage`, `ServerScriptService` e `StarterPlayerScripts`;
    - `LinearVelocity`/`VectorForce` para a alomancia e `Beam` para as linhas de aço;
    - `EditableMesh` e `ParticleEmitter` para o corpo e os efeitos;
    - `SoundService` para o áudio 3D e a trilha;
    - o fluxo de uma partida de Battle Royale com o servidor como autoridade.

- **Etapa 11 — Forma & Luz:** modelos procedurais, vegetação viva, anatomia da bruma e iluminação cinematográfica. Tudo é gerado em código, sem arquivos de modelo, e quase tudo é desenhado com `InstancedMesh` (uma draw call por tipo).
  - **AssetFactory:** fábrica de geometrias compostas, com cor por vértice e desgaste por ruído. As caixas de colisão do gerador não mudaram: só a aparência foi trocada.
    - **Planície:** pilares góticos canelados (inteiros ou partidos) com anel de ferro no topo (âncora clara para puxar), arcos de pedra, estátuas antigas corroídas com musgo e arbustos que balançam ao vento.
    - **Desfiladeiros:** estalactites sob os arcos de rocha, campos de estalagmites, aglomerados de cristais âmbar translúcidos (as 2 luzes pontuais seguem os cristais mais próximos) e vigas de mineração com travessa de aço (âncora).
    - **Costa:** corais ramificados bioluminescentes (brilham mais à noite), algas que ondulam e naufrágios com casco, costelas, mastro, vela rasgada e âncoras de ferro reais no fundo do mar (ótimas para impulsos subaquáticos).
    - **Caldeira:** colunas de basalto hexagonais e rochas com fissuras incandescentes (shader), bigornas de aço gigantes junto às forjas, chaminés, 4 rios de lava animados descendo a encosta e correntes suspensas sobre a lava (alvo de aço).
    - Rochas, vigas em I, veios de ferro cristalinos, deques de tábuas, a bigorna, os destroços e as plataformas flutuantes ganharam modelos próprios.
  - **Grama na GPU:** 14 000 tufos que acompanham a câmera. A altura e a máscara do bioma vêm de uma textura, o vento sopra em rajadas e a bruma afasta a grama ao passar.
  - **Anatomia da bruma:**
    - dois anéis orbitais de fumaça densa;
    - cinco filamentos com física Verlet que flutuam atrás do movimento, como capa ou cauda;
    - olhos/núcleos de energia que piscam e mudam de forma com a bruma: redondos (Bruma), losangos afiados (Territa), fluidos com halo (Água Marinha) e crepitantes (Volcanita).
  - **Inimigos articulados:**
    - couraça torneada, ombreiras em domo, elmo com visor em fenda que brilha (HDR, alimenta o bloom), tabardo e cinto;
    - pernas com grevas de aço e botas;
    - escudo-torre com bossa e reforços no bruto;
    - lança com lâmina em folha.
    - Todo o aço do jogo ganhou uma borda azul (Fresnel), então o que pode ser puxado se lê de longe.
  - **Iluminação:**
    - tons do céu, do chão e do sol por bioma, com transição suave ao cruzar fronteiras;
    - raios de sol e de luar em pós-processamento (opção "Raios de luz" no menu, só na qualidade alta);
    - poeira que cintila contra a luz;
    - sombras suaves (PCFSoftShadowMap).

- **Etapa 12 — Fluidez:** game feel, parkour alomântico e brinquedos físicos pelo mapa. Os parâmetros ficam em `JUICE`.
  - **Parkour alomântico:**
    - **Estilingue:** puxando uma âncora fixa no ar, aperte Espaço ao passar a menos de 5,5 m dela. Você ganha +11 m/s, ou +16 m/s no "perfeito" (a menos de 2,6 m), com anel sônico, FOV que abre e um tremor leve. Uma dica azul pulsa abaixo da retícula na janela certa.
    - **Corrida na parede:** batendo numa parede ou rocha a mais de 7 m/s, o impacto frontal vira impulso para cima e para o lado, sem perder a velocidade tangencial. A gravidade cai por cerca de 1 s e Espaço salta da parede mantendo o embalo.
    - **Mergulho de Impacto:** Q no ar (acima de 2 m) faz a bruma cair como um meteoro. No chão, uma onda de choque arremessa objetos leves e atordoa e fere inimigos. Com Territa ou Volcanita, o raio e o dano aumentam, e a Territa ainda racha estruturas.
  - **Brinquedos físicos:**
    - **Anéis de Aceleração:** 4 rotas aéreas de 6 anéis, uma por bioma. Atravessar um anel empurrando ou puxando aço recarrega energia e coesão e lança você, em voo guiado, até o próximo anel. Cada rota tem cronômetro e recorde. Os anéis também são âncoras de aço.
    - **Pêndulos gigantes:** bola de aço de 240 kg numa corrente de 11 m (restrição de distância na física), mantida em movimento por um mecanismo antigo. Empurre ou puxe a bola, pendure-se com braços ou tentáculos e solte-se no alto para alcançar a ilha flutuante.
    - **Catapultas:** suba na caçamba e empurre ou puxe o contrapeso de aço. O braço articulado dispara e lança você (e objetos na caçamba) até uma ilha flutuante.
    - **Cristais de Ressonância:** ficam nas ilhas e nos picos de cada bioma. Bater neles com o corpo, um tentáculo, um braço ou um metal em movimento toca um acorde maior espacial (HRTF) e revela, de vez, um caminho de plataformas de luz até um Orbe de Ressonância, que enche coesão e energia.
  - **Feedback sensorial:**
    - setas de energia correm pela linha do alvo: do jogador ao metal ao empurrar, do metal ao jogador ao puxar;
    - os metais no alcance ideal (12–55% do alcance) ganham linhas que vibram como cordas, e a retícula pulsa quando o alvo está nessa faixa;
    - câmera sem trancos: a distância se ajusta suavemente ao atravessar grades e ao trocar de bruma, e a transição ao entrar na água ficou mais lenta;
    - partículas de pouso (poeira na cor do bioma, proporcional à queda), deslize, rastro de meteoro e de estilingue, e espiral com anel na cor do elemento ao trocar de bruma.
  - **Memória:** efeitos em pools fixos, sem alocação por quadro. Inimigos removidos liberam as geometrias e os materiais próprios na GPU.

Os parâmetros de "game feel" ficam em `GAME_CONFIG` (física em `CFG`). No console do navegador, `BRUMA.CFG` e `BRUMA.GAME_CONFIG` permitem ajustá-los ao vivo.
