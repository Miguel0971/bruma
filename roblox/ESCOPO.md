# Escopo — Bruma no Roblox

## Onde estamos
- **Protótipo web** (Etapas 1–12): concluído. É a referência de mecânicas e de "game feel".
- **R1** (estrutura, configuração e personagem de bruma): código entregue e **ainda não testado no Studio**.

## Convenções do projeto (manter em todas as etapas)
1. **Luau `--!strict`**, `task.wait`/`task.spawn`/`task.delay` (nunca `wait`/`spawn`) e tipos exportados nos módulos.
2. **`GameConfig` é a fonte única de verdade.** Nenhum número mágico fora dele; as tabelas são congeladas.
3. **Servidor como autoridade.**
   - O cliente é dono da física do próprio corpo (`SetNetworkOwner`) e só ajusta os alvos das constraints.
   - Tudo que afeta outros jogadores ou objetos do mundo passa por RemoteEvent, com validação de tipo, cooldown, taxa e distância.
   - O cliente prevê o resultado; o servidor confirma ou reverte.
4. **Física só por constraints modernas:** `LinearVelocity`, `VectorForce`, `AlignPosition`, `AlignOrientation`, `RopeConstraint`, `SpringConstraint`. Nada de BodyMovers legados.
5. **Estrutura Rojo:**
   - `.server.luau` = Script, `.client.luau` = LocalScript, `.luau` = ModuleScript;
   - remotes declarados no `default.project.json`.
6. **Nomes das peças** sempre via `MistVisuals.Names`.
7. **Desempenho:**
   - nada de `Instance.new` por quadro;
   - pools para efeitos;
   - raycasts com `RaycastParams` reutilizados;
   - `Debris`/`task.delay` para limpeza;
   - toda conexão é desconectada no respawn.
8. **Idioma:** comentários e UI em português.

## Roteiro proposto

### R2 — Alomancia (empurrar e puxar aço)
- Tag `CollectionService` "Steel" nos metais; o atributo `Anchored` ou a massa define quem se move.
- Cliente:
  - mira por raycast, ou cone com assistência, até `Alomancy.Range`;
  - botão esquerdo empurra, direito puxa;
  - **ação e reação**: metal ancorado move o jogador; metal solto se move;
  - força com queda pela distância (`MinFalloff`) e rampa (`RampTime`).
- Servidor (`AlomancyImpulse`):
  - valida alcance, linha de visada e cooldown;
  - aplica o impulso no metal solto (`ApplyImpulse`, limitado por `MaxImpulse`), ou dá posse temporária do metal ao jogador.
- Visual: `Beam` azul do núcleo ao metal, com setas e vibração no alcance ideal (como na Etapa 12).
- Extras: travar alvo com F, **Estilingue** e Mergulho de Impacto.

### R3 — Tentáculos e braços (`TendrilAction`)
- Tentáculos procedurais com IK (FABRIK) para escalar paredes.
- Braços que agarram objetos com `AlignPosition`/`RopeConstraint`.
- Chicote com transferência de momento angular.
- Habilidade da Territa: escalar rocha.

### R4 — Mundo e biomas
- Terrain procedural com semente: Planície, Desfiladeiros, Costa/Oceano e Caldeira.
- Âncoras de aço, gêiseres, correntes térmicas, rocha porosa e grades.
- Iluminação e atmosfera por bioma (`Atmosphere`, `Lighting`, ciclo dia/noite).

### R5 — Inimigos
- Guarda, Bruto, Colosso, Arpoeiro, Piromante e Caçador de Brumas.
- IA no servidor: máquina de estados patrulha → busca → alerta → ataque, com `PathfindingService` e sensores.
- Coesão (vida), dano por p = m·v e ragdoll.

### R6 — Brumas avançadas, energia e evolução
- Energia elemental e desbloqueio das brumas por essências e cristais.
- Habilidades de cada bruma:
  - Água Marinha: jatos;
  - Volcanita: planar e superaquecer metais;
  - Territa: placas de tonelagem e quebra.
- Níveis de evolução: braços extras, Estilhaço de Aço e teto maior.

### R7 — Partida Battle Royale
- Lobby → pouso → **Tempestade de Dissipação** (zona em fases), eliminação e vencedor.
- Estado da partida no servidor e HUD de zona.

### R8 — Polimento
- Áudio (`SoundService`, sons 3D), trilha adaptativa e partículas de juice.
- Anéis de aceleração, pêndulos, catapultas e cristais de ressonância.
- Persistência com `DataStoreService` (desbloqueios e recordes).
- Mobile (botões de toque) e console.

## Pendências imediatas da R1 (fazer primeiro no próximo chat)
1. Rodar no Studio (Play Solo e 2 clientes) e corrigir erros da Output e do analisador `--!strict`.
2. Calibrar `GameConfig.Movement`, `Height` e `States`, jogando.
3. Confirmar que o teto de 20 studs funciona sobre água e sobre peças.
4. Confirmar a replicação de cor e estado para outros clientes e a reversão quando o servidor recusa uma troca.

---

## Prompt pronto para o novo chat

> Copie o texto abaixo e anexe os arquivos desta pasta (`PROJETO.md`, `ESCOPO.md` e a pasta `src/` com `default.project.json`).

```
Atue como um Engenheiro Sênior de Jogos no Roblox Studio, especialista em Luau,
física de constraints e arquitetura Cliente-Servidor.

Estou portando meu jogo "Bruma" (protótipo web em Three.js) para o Roblox.
Anexei:
- PROJETO.md: descrição completa do protótipo (Etapas 1–12) e do que já foi
  feito no Roblox (Etapa R1);
- ESCOPO.md: convenções obrigatórias e roteiro das próximas etapas;
- o código da R1 (estrutura Rojo): GameConfig, MistVisuals, CharacterManager,
  MistController e default.project.json.

Leia tudo antes de responder. Siga as convenções do ESCOPO.md: Luau --!strict,
task.*, GameConfig como fonte única de verdade, servidor como autoridade,
constraints modernas e estrutura Rojo.

Primeiro: revise o código da R1 procurando erros de tipo do --!strict e bugs
de lógica (ele ainda não foi rodado no Studio) e me entregue as correções.
Depois, vamos para a ETAPA R2 — Alomancia (empurrar/puxar aço), conforme o
ESCOPO.md. Entregue o código completo de cada script novo ou alterado,
indicando onde ele fica no Explorer.
```
