# Bruma

Protótipo jogável em 3D (Three.js, um único arquivo HTML) de uma entidade feita de bruma: física amorfa inspirada em Carrion, fluidez aérea e a mecânica alomântica de empurrar e puxar metais de Mistborn.

## Como rodar

Abra `index.html` em um navegador moderno. O Three.js 0.160 é carregado do CDN jsdelivr, então é preciso estar online. Se o navegador bloquear módulos em `file://`, sirva a pasta localmente:

```bash
python3 -m http.server 8000
```

e acesse http://localhost:8000.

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
| F ou botão do meio | travar alvo metálico |
| R | reiniciar fase no último checkpoint (mantém o nível de evolução) |
| T | reiniciar puzzles |
| G (segurar) | chicote de bruma: lança um braço extra na mira (dois no nível 3) |
| X | Estilhaço de Aço: empurrão de 360° em todos os metais próximos (nível 2+) |
| M | som ligado / mudo |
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

Os parâmetros de "game feel" ficam no objeto `CFG`, no topo do script. No console do navegador, `BRUMA.CFG` permite ajustá-los ao vivo.
