# Bruma — Roblox (Etapa R1)

Porte para o Roblox Studio do protótipo web **Bruma**. Esta pasta contém o código Luau da Etapa R1: configuração, remotes, corpo de bruma do jogador e controle do cliente.

- `PROJETO.md`: tudo o que foi feito, do protótipo web (Etapas 1–12) até a R1.
- `ESCOPO.md`: o que vem depois, as convenções e um prompt pronto para continuar em outro chat.

## Estrutura

```
roblox/
├── default.project.json            ← projeto Rojo
└── src/
    ├── ReplicatedStorage/
    │   └── Modules/
    │       ├── GameConfig.luau      ← ModuleScript: todas as constantes
    │       └── MistVisuals.luau     ← ModuleScript: aplica bruma + estado ao corpo
    ├── ServerScriptService/
    │   └── CharacterManager.server.luau   ← Script (servidor)
    └── StarterPlayer/
        └── StarterPlayerScripts/
            └── MistController.client.luau ← LocalScript (cliente)
```

A pasta `ReplicatedStorage/Remotes` tem 4 RemoteEvents: `SwitchMistType`, `AlomancyImpulse`, `TendrilAction` e `MistStateChanged`. O Rojo cria a pasta a partir do `default.project.json`; o `CharacterManager` também a cria se ela não existir.

## Opção A — com Rojo (recomendado)

1. Instale o [Rojo](https://rojo.space) (pelo Aftman/Rokit, ou baixe o binário) e o plugin do Rojo no Roblox Studio.
2. Inicie o servidor dentro desta pasta:

```bash
rojo serve
```

3. No Studio, abra um place vazio (Baseplate), clique em **Rojo → Connect** e depois em **Play**.

Para gerar um arquivo `.rbxl` sem o Studio aberto:

```bash
rojo build -o Bruma.rbxl
```

## Opção B — manual, pelo Explorer do Studio

| Arquivo | Criar no Explorer | Tipo |
|---|---|---|
| `GameConfig.luau` | ReplicatedStorage › Folder `Modules` › `GameConfig` | ModuleScript |
| `MistVisuals.luau` | ReplicatedStorage › `Modules` › `MistVisuals` | ModuleScript |
| `CharacterManager.server.luau` | ServerScriptService › `CharacterManager` | Script |
| `MistController.client.luau` | StarterPlayer › StarterPlayerScripts › `MistController` | LocalScript |

Os nomes no Explorer não levam a extensão. Os remotes podem ser criados à mão (Folder `Remotes` com 4 RemoteEvents) ou deixados para o `CharacterManager`.

## Controles (R1)

| Entrada | Ação |
|---|---|
| WASD / analógico esquerdo | mover (relativo à câmera) |
| Mouse / analógico direito | girar a câmera |
| Espaço / A | salto (coyote + buffer) · impulso de bruma no Disperso · subir nadando (Água Marinha) |
| LeftShift (segurar) / L2 | **Disperso**: leve, gravidade reduzida, teto de 20 studs acima do chão |
| Q (segurar) / B | **Condensado**: denso e menor |
| 1 · 2 · 3 · 4 / D-pad | Bruma · Territa · Água Marinha · Volcanita |
| Roda do mouse / L1 · R1 | ciclo de brumas |
| LeftControl | libera ou prende o cursor |

## Como testar

- **Teto do Disperso:** no Baseplate, segure Shift e dê impulsos com Espaço. O corpo não passa de ~20 studs do chão (~27 com a Volcanita).
- **Massa:** o HUD inferior mostra a massa. Com Territa + Q, ela é a maior do jogo.
- **Natação da Água Marinha:** crie água com **Terrain Editor → Generate/Fill → Water**, entre nela como Água Marinha e nade olhando para cima ou para baixo.
- **Multiplayer:** **Test → Clients and Servers** com 2 jogadores mostra o estado e a cor da bruma replicados.

> **Aviso:** o código foi escrito com `--!strict`, mas **não foi executado no Studio nem verificado por um analisador Luau** (luau-lsp / Selene). Rode-o primeiro em Play Solo e confira a Output.
