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
| E / Q (segurar) | compactar até 140 kg / aliviar até 25 kg |
| F ou botão do meio | travar alvo metálico |
| R | voltar ao checkpoint |
| T | reiniciar puzzles |
| Esc | pausa |

## Etapas

- **Etapa 1 — Movimento e física alomântica:** corpo de metaballs com orbes em Verlet, tentáculos que escalam, estados condensado/disperso com teto de 6 m, empurrar e puxar com ação e reação reais (ancoragem por atrito de Coulomb), arena de testes.
- **Etapa 2 — Braços de bruma e Torre de Testes:** dois braços como restrições mola-amortecedor, corpos articulados (alavanca e ponte levadiça com torque real), e três desafios: grade + bloco + botão, abismo com vigas suspensas, e a balança de massa da ponte. Rastro de bruma em alta velocidade, névoa exponencial e brilho azul proporcional à força.

Os parâmetros de "game feel" ficam no objeto `CFG`, no topo do script. No console do navegador, `BRUMA.CFG` permite ajustá-los ao vivo.
