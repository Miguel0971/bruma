# Projeto Bruma — documento completo

## 1. Visão geral

**Bruma** é um jogo de ação e exploração em 3D em que o jogador é uma **entidade feita de bruma**:
- o corpo é amorfo e se espalha, se condensa ou escala com tentáculos (inspirado em *Carrion*);
- a alomancia vem de *Mistborn*: empurrar e puxar metais, com ação e reação reais.

O jogo tem 4 "brumas" elementais que mudam a física do corpo:

| Bruma | Tecla | Papel |
|---|---|---|
| **Bruma** | 1 | equilibrada; alcance alomântico maior; atravessa grades no estado Disperso |
| **Territa** | 2 | terrosa e pesada; escala rocha; massa máxima maior ao condensar |
| **Água Marinha** | 3 | fluida; nada em 3D com propulsão |
| **Volcanita** | 4 | ígnea; imune ao calor; sobe mais alto e plana |

A meta de longo prazo é um **Battle Royale** no Roblox, com o servidor como autoridade.

O projeto tem duas fases:
1. **Protótipo web** (Etapas 1–12): Three.js num único `index.html` (~9 000 linhas). Repositório `github.com/Miguel0971/bruma`, branch `main`. É a referência de design e de "game feel".
2. **Porte para o Roblox** (Etapas R1+): Luau com `--!strict`, estrutura Rojo. **Esta pasta.**

---

## 2. Protótipo web — Etapas 1 a 12

Tudo roda no navegador, sem arquivos externos além do Three.js 0.160 (CDN):
- a física é um solver próprio (Verlet + impulsos, colisão AABB e heightfield);
- o áudio é 100% sintetizado em Web Audio;
- o mundo é procedural a partir de uma semente (`?seed=`).

O objeto global `BRUMA` expõe o estado no console. É usado pelos testes headless (Playwright) feitos a cada etapa.

### Etapa 1 — Movimento e física alomântica
- Corpo de metaballs com orbes em Verlet e tentáculos que escalam.
- Estados Sólido, **Condensado** (pesado) e **Disperso** (leve), este com teto de 6 m acima do chão.
- Empurrar e puxar aço com **ação e reação reais**: um metal ancorado (atrito de Coulomb) move o jogador; um metal solto se move.
- Arena de testes.

### Etapa 2 — Braços de bruma e Torre de Testes
- Dois braços como restrições mola-amortecedor.
- Corpos articulados (alavanca e ponte levadiça com torque).
- Três desafios:
  - grade + bloco + botão;
  - abismo com vigas suspensas;
  - balança de massa da ponte.
- Visual: rastro em alta velocidade, névoa e brilho azul proporcional à força.

### Etapa 3 — Combate, inimigos e evolução
- **Guarda Inquisidor** (lança de aço: puxe para desarmar) e **Bruto Blindado** (escudo frontal; o dano vem de p = m·v).
- IA: cone de visão e estados patrulha → busca → alerta → ataque, com sensores de parede e de borda.
- O chicote de bruma fere inimigos expostos. Ao ser atingido, o jogador perde **coesão**.
- **Evolução** por abates:
  - Espectro Denso: 3 braços, teto de 10 m e Estilhaço de Aço (empurrão 360°);
  - Soberano: 4 braços, linhas de 48 m e 300 kg.

### Etapa 4 — Áudio procedural e polimento
- `SoundEngine` sintetizado, sem arquivos:
  - vento de bruma;
  - ressonância alomântica com FM;
  - impactos que escalam com massa × velocidade;
  - drone e reverberação.
- Polimento: dicas contextuais, tremor de tela, tela de queda com R e tela inicial.
- Performance: vetores pré-alocados, pool de luzes e HUD a 30 Hz.

### Etapa 5 — Mundo aberto procedural
- Arquitetura pensada para o Roblox:
  - `GAME_CONFIG`: dados puros;
  - `GameState`: estado serializável;
  - `WorldGenerator`: Simplex com semente e `mulberry32`.
- Mundo de 640 × 640 m com 4 biomas misturados: **Planície das Brumas**, **Desfiladeiros de Pedra**, **Costa/Oceano** (água com empuxo e arrasto) e **Caldeira Vulcânica** (gêiseres).
- Colisão: heightfield bilinear, caixas e uma grade espacial de 8 m.
- Movimento: coyote time de 0,15 s e câmera com mola crítica; o corpo condensado desliza em encostas.
- Essências elementais por bioma.

### Etapa 6 — Brumas elementais e santuários
As 4 brumas passam a ter física própria:

| Bruma | Física própria |
|---|---|
| Bruma | +25% de alcance e +30% de controle aéreo |
| Territa | escala rocha; massa ×3 ao condensar; quebra placas |
| Água Marinha | flutuação neutra, nado 3D e jatos |
| Volcanita | imune ao calor; ignora o teto em correntes térmicas; plana; superaquece metais |

- **7 enigmas em 5 santuários.** Exemplos: alavanca + argola distante, parede porosa, placa de 380 kg, turbina submersa, esfera no soquete, resina derretida e forja térmica.

### Etapa 7 — Inimigos por bioma, missões e HUD modular
- **Inimigos por bioma** (código em `BRAINS[tipo]`):

  | Inimigo | Bioma | Como se vence |
  |---|---|---|
  | Colosso de Obsidiana | Desfiladeiros | quebrar a postura com impacto pesado |
  | Arpoeiro Anfíbio | Costa | puxar o arpão no cabo |
  | Piromante Forjador | Caldeira | resistir às ondas de calor e devolver os martelos |
  | **Caçador de Brumas** | nômade (elite) | voa por aço como o jogador; é o protótipo de oponente para o BR |

- **QuestManager:** missão principal dos 4 Obeliscos e missões secundárias; o progresso é serializável.
- **Energia elemental** de 100 pontos.
- **HUD modular** (equivale a ScreenGuis): status, hotbar 1–4, missões (J), radar e guia de campo (Tab).

### Etapa 8 — Shaders e atmosfera
- Corpo de bruma em `ShaderMaterial`: ruído 3D na superfície, Fresnel e um visual por bruma.
- Terreno com splatting procedural por bioma e água com ondas, Fresnel e espuma.
- Pós-processamento: HDR, bloom, grade de cor e ACES.
- Ciclo dia/noite de 6 min e partículas ambientais por bioma.
- Qualidade adaptativa.

### Etapa 9 — IK, destruição e ragdoll
- Tentáculos com **FABRIK** (12 nós) e apoios procurados por raios; puxam o corpo com força real.
- Chicote com momento angular (ω = r × v / |r|²).
- **Estruturas destrutíveis:** torres, pilares, ponte de cabos e lustres. Quebram por impulso (p = m·v); cabos de aço partem.
- Ragdoll Verlet de 5 pontos nos inimigos derrotados.
- Hitstop e aberração cromática em golpes críticos.
- Limites de estabilidade numérica (`GAME_CONFIG.phys`).

### Etapa 10 — Áudio 3D, Tempestade e minimapa
- Áudio HRTF posicional: ondas, gêiseres, metais próximos e a parede da tempestade.
- Trilha adaptativa em Ré dórico com 3 camadas: exploração, voo e combate.
- **Tempestade de Dissipação:** zona circular que fecha em 5 fases até um ponto seguro; fora dela, a coesão drena. É o protótipo do círculo do BR.
- Minimapa circular e opções gráficas no menu.
- Guia de migração para o Roblox, num comentário no fim do `index.html`.

### Etapa 11 — Forma & Luz
- **AssetFactory:** modelos procedurais por bioma (pilares, arcos, cristais, corais, naufrágios, basalto, bigornas, rios de lava).
- Grama na GPU: 14 000 tufos.
- Anatomia da bruma: anéis orbitais, filamentos Verlet e olhos que mudam de forma por bruma.
- Inimigos articulados (couraça, elmo com visor HDR); borda Fresnel azul em todo o aço.
- Iluminação por bioma, raios de luz e sombras suaves.

### Etapa 12 — Fluidez (game feel)
- **Parkour alomântico:**
  - **Estilingue:** Espaço perto da âncora dá +11 ou +16 m/s;
  - **corrida na parede**;
  - **Mergulho de Impacto:** Q no ar → onda de choque.
- **Brinquedos físicos:**
  - 4 rotas de **Anéis de Aceleração**, com voo guiado e recorde;
  - **pêndulos** de 240 kg;
  - **catapultas** até ilhas flutuantes;
  - **Cristais de Ressonância**, que revelam caminhos de luz até um orbe.
- **Feedback:**
  - setas de energia nas linhas de aço;
  - linhas que vibram no alcance ideal;
  - câmera suave com FOV dinâmico;
  - partículas de pouso, de troca de bruma e outras.
- **Memória:** efeitos em pools fixos e liberação das geometrias dos inimigos removidos.

### Números de referência do protótipo (para o porte)

| Grandeza | Web | Roblox |
|---|---|---|
| Gravidade | 22 m/s² | 78,5 studs/s² |
| Teto do Disperso | 6 m | 20 studs (pedido da R1) |
| Alcance alomântico | ~32 m | 115 studs |
| Massa Sólido / Disperso / Condensado | ~60 / 10 / 140 kg (300 no nível 3) | Densidade 0,7 / 0,05 / 20 |

Conversão: 1 stud ≈ 0,28 m.

---

## 3. Porte para o Roblox — Etapa R1 (concluída)

**Objetivo:** estrutura de pastas, configuração e o personagem de bruma jogável, com física por constraints e arquitetura cliente-servidor. Ainda **sem mapa e sem inimigos**.

### 3.1 Arquitetura

```
ReplicatedStorage
├── Modules
│   ├── GameConfig      (ModuleScript)  fonte única de verdade, tabelas congeladas
│   └── MistVisuals     (ModuleScript)  nomes das peças + aplicar bruma/estado
└── Remotes             (Folder)
    ├── SwitchMistType    cliente → servidor: trocar bruma (1–4)
    ├── MistStateChanged  cliente → servidor: Sólido/Disperso/Condensado  ← EXTRA
    ├── AlomancyImpulse   reservado (R2)
    └── TendrilAction     reservado (R3)
ServerScriptService
└── CharacterManager    (Script)        cria o corpo, valida remotes, respawn
StarterPlayer/StarterPlayerScripts
└── MistController      (LocalScript)   física, entrada, câmera, órbitas, HUD
```

**Modelo de autoridade:**
- O servidor cria o corpo e dá a **posse de rede** ao jogador (`SetNetworkOwner`). O cliente então simula a física com latência zero, ajustando os alvos das constraints.
- Toda mudança de bruma ou de estado vai por RemoteEvent. O servidor **valida** (tipo, desbloqueio, cooldown e taxa) e aplica com `MistVisuals.apply`, o que replica para todos os outros clientes.
- O cliente dono aplica a mesma função antes (**previsão**). Se o servidor recusar, ele restaura o atributo `MistType` e o cliente reverte.

`MistStateChanged` foi acrescentado aos 3 remotes pedidos. Sem ele, os outros jogadores não veriam o estado (tamanho, partículas, densidade) de quem dispersa ou condensa.

### 3.2 `GameConfig` (ModuleScript)

**Tipos exportados:** `MistTypeId`, `MistState`, `MistTypeDef`, `MistStateDef`.

**Brumas**

| Bruma | Velocidade | Salto | Densidade | Densidade Condensado | Gravidade | Teto | Água |
|---|---|---|---|---|---|---|---|
| Bruma | 1 | 1 | ×1 | ×1 | ×1 | ×1 | sem propulsão |
| Territa | 0,92 | 0,95 | ×1,25 | **×1,6** | ×1,1 | ×0,8 | sem propulsão |
| Água Marinha | 1,05 | 1 | ×0,9 | ×1 | ×1 | ×1 | **propulsão 1**, arrasto 0,15 |
| Volcanita | 1,08 | 1,1 | ×0,85 | ×1 | ×0,95 | **×1,35** | sem propulsão; brasas |

**Estados**

| Estado | Diâmetro | Densidade | Gravidade sentida | Velocidade | Controle aéreo |
|---|---|---|---|---|---|
| Sólido | 4 | 0,7 | 1 | 1 | 1 |
| Disperso | 6,5 | 0,05 | 0,25 | 0,85 | 1,6 |
| Condensado | 3 | 20 | 1,15 | 0,7 | 0,5 |

Cada estado também define partículas (taxa, tamanho e espalhamento), raio e velocidade das órbitas, alcance da luz e transparência do núcleo.

**Demais grupos:**
- **Movement:** WalkSpeed 28, GroundAccel 220, AirAccel 70, JumpVelocity 34, coyote e buffer de 0,12 s, impulso do Disperso de 20.
- **Height:** teto de 20 studs, mola de 0,35·g por stud e amortecimento 3.
- **Water:** amostra a cada 0,1 s, SwimAccel 140, velocidade máxima 40.
- **Camera:** distâncias 14/19/12, mola de 9 rad/s e FOV de 70 a +20 com a velocidade.
- **Orbitals:** 6 esferas, AlignPosition com responsividade 16.
- **Network:** cooldowns e limite de 20 eventos de estado por segundo.
- **Respawn:** 1,5 s.
- **Reservados para R2/R3:** `Alomancy` (alcance 115, força 26 000) e `Tendrils`.

### 3.3 `MistVisuals` (ModuleScript)
- `Names`: nome de cada peça do corpo. O núcleo se chama `HumanoidRootPart`, para câmera e ferramentas reconhecerem.
- `getParts(model)`: busca tipada de todas as peças; devolve `nil` se o corpo estiver incompleto.
- `densityFor(tipo, estado)`: densidade final, limitada a 0,01–100.
- `apply(model, tipo, estado, adjustPosition)` aplica, conforme bruma e estado:
  - tamanho do núcleo (sobe o núcleo ao crescer, só no cliente dono);
  - `CustomPhysicalProperties`, com FrictionWeight 100;
  - cor e transparência do núcleo;
  - partículas, brasas, luz e rastro (desligado no Condensado);
  - cor das esferas orbitais.

### 3.4 `CharacterManager` (Script, servidor)
- `Players.CharacterAutoLoads = false` e `Workspace.Gravity = 78.5`.
- Cria os remotes que estiverem faltando.

**Corpo do jogador** (Model):
- **Núcleo** `HumanoidRootPart`: esfera de Glass com `CustomPhysicalProperties` dinâmicas.
- Attachments: `CoreAttachment`, `TrailTop`/`TrailBottom` e `Orbit1..6`.
- Efeitos: `ParticleEmitter` de fumaça densa, `ParticleEmitter` de brasas, `PointLight` e `Trail`.
- **`LinearVelocity`** (modo Plane, eixos X/Z, Mundo): o movimento horizontal; o MaxForce é definido pelo cliente.
- **`VectorForce`** (Mundo, no centro de massa): antigravidade, teto e natação.
- **`AlignOrientation`** (OneAttachment): impede o rolamento e vira o corpo para a direção do movimento.
- Pasta **`Orbitals`** com 6 esferas leves, sem colisão. Cada uma tem um `AlignPosition` (TwoAttachment) até um attachment `OrbitN` do núcleo, e o cliente anima esses alvos.

**Ciclo de vida:**
- O `SetNetworkOwner(player)` é aplicado a todas as peças.
- O corpo vira `player.Character`.
- Respawn em 1,5 s quando o corpo é destruído ou cai abaixo de Y = −150 (checado a 4 Hz).

**Validação dos remotes:**
- `SwitchMistType`: tipo válido, desbloqueado e cooldown de 0,25 s.
- `MistStateChanged`: estado válido, cooldown e janela de 1 s.
- `AlomancyImpulse` e `TendrilAction`: só a validação básica, com stub para R2/R3.

Limpeza completa em `PlayerRemoving`.

### 3.5 `MistController` (LocalScript, cliente)
- Desliga os controles padrão (`PlayerModule:GetControls():Disable()`), porque não há Humanoid.

**Física em `RunService.PreSimulation`:**
- **Chão:** Raycast curto para baixo. **Altitude:** Raycast de 400 studs, que conta a água.
- **Plano:** `LinearVelocity.PlaneVelocity` relativo à câmera, com `MaxForce = massa × aceleração`. Assim o corpo pesado acelera com o mesmo tempo de resposta, e a diferença aparece nas colisões e na inércia.
  - No ar, o controle é reduzido e o **embalo é preservado**: o corpo não freia quem já vai mais rápido.
- **Salto:** coyote e buffer. No Disperso, Espaço dá um impulso de bruma com cooldown.
- **`VectorForce`:**
  - antigravidade `m·g·(1 − GravityScale × GravityMul)`;
  - no Disperso, acima do teto (20 studs × MaxHeightMul), uma mola para baixo `m·g·0,35·excesso` e amortecimento da subida.
- **Água Marinha:** `Terrain:ReadVoxels` a cada 0,1 s detecta água. Dentro dela:
  - propulsão 3D na direção da câmera, com Espaço para subir;
  - flutuação quase neutra e arrasto.
  - As outras brumas só sofrem arrasto.

**Estados:**
- Shift → Disperso; Q → Condensado; nada → Sólido.
- Ao crescer, `GetPartBoundsInRadius` verifica se há espaço; sem espaço, o estado não muda.
- Aplica localmente e envia `MistStateChanged`.

**Troca de bruma:** teclas 1–4, D-pad, roda do mouse e L1/R1. Previsão local + `SwitchMistType`; reconcilia pelo atributo `MistType`.

**Câmera Scriptable:**
- mola criticamente amortecida;
- yaw e pitch pelo mouse (LockCenter; LeftControl libera o cursor) e pelo analógico;
- Raycast de colisão: aproxima rápido e afasta devagar;
- distância por estado e FOV que abre com a velocidade no ar.

**Outros:**
- **Órbitas:** os alvos `OrbitN` são animados a cada quadro (fase, inclinação e respiração), e os AlignPosition dão o atraso orgânico.
- **HUD de teste:** bruma · estado · massa.
- Conexões limpas em CharacterAdded/Removing.

### 3.6 Estado de verificação
- **Não executado no Studio** e **não verificado por analisador Luau** (luau-lsp/Selene não puderam rodar no ambiente onde o código foi escrito).
- Pontos a observar no primeiro teste:
  1. Tipos que o `--!strict` pode reclamar: `ReadVoxels` devolve tabelas sem tipo; `require` de `PlayerModule` é feito com cast para `any`.
  2. Valores de ajuste fino (acelerações, mola do teto, densidades) devem ser calibrados jogando.
  3. Se o núcleo rolar, aumente `MaxTorque`/`Responsiveness` do `AlignOrientation`.
