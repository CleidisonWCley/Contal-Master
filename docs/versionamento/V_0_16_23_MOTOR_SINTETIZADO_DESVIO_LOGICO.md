# V0.16.23 — Desvio Lógico: motor do Bionix sintetizado por script (3 sons)

Base: `contalmaster.zip` (0.16.22). Copie os arquivos por cima do projeto mantendo as pastas e reabra o Godot (ele registra o `.uid` do script novo). **Exporte o build web de novo.**
Testado no Godot 4.5-stable (headless): cena carrega sem erros, rodada completa (aceleração → cruzeiro → freada → decisão) com os valores abaixo medidos. **Não testado:** escuta em navegador real e celular (o teste usa driver de áudio "Dummy"); ajuste fino de timbre/volume é por constantes (seção 5).

## 1) Diagnóstico (por que os dois sons não casavam)
| Item | Valor medido |
|---|---|
| `car_acceleration.ogg` | **2,30 s** |
| Aceleração do jogo (`ENGINE_ACCELERATION_DURATION_BY_DIFFICULTY`) | **3,2 / 3,8 / 4,4 s** (fácil / normal / difícil) |
| `car_engine_loop.ogg` | 3,93 s (loop com volta em 0,12 s) |
| Percurso em cruzeiro (`DRIVE_DURATION_SECONDS`) | 22 s, com freada final até o velocímetro zerar |

- O som de aceleração **acabava 0,9 a 2,1 s antes** do carro terminar de acelerar; a troca para o loop (crossfade de 0,18 s) só vinha no fim, deixando um trecho sem motor.
- Os dois arquivos têm tom e timbre independentes (nada garantia que o fim de um combinasse com o início do outro) e **nenhum acompanhava a freada final**: o motor era cortado seco ao parar.

## 2) Como ficou: 3 camadas, 1 motor
`modules/DLEngineSynth.gd` (novo) gera as camadas; `modules/DLEngineAudio.gd` as conduz.

| # | Camada | Quando domina |
|---|---|---|
| 1 | **Aceleração** (rugido, mais harmônicos e sopro de admissão) | pé fundo, do arranque até ~50% do tempo de aceleração |
| 2 | **Equilíbrio** (o rugido se acalma, som mais redondo) | de ~50% a ~94% do tempo: o pé alivia |
| 3 | **Cruzeiro** (grave estável, pouco ruído) | velocidade máxima da dificuldade e freada final |

**Por que não há emenda entre os sons**
- As 3 camadas tocam **juntas, o tempo todo, no mesmo tom** (mesmo período de ignição: 276 amostras, 79,9 Hz em pitch 1.0) e partem no mesmo quadro. Só mudam de **volume**, por curvas contínuas (`smoothstep`) do acelerador. Nunca há stop/play, troca de arquivo ou recomeço.
- O **tom** é um só para as três e vem da rotação, calculada da velocidade do velocímetro (sobe rápido e vai "achatando": é o equilíbrio).
- Na passagem aceleração → cruzeiro **nada é trocado**: o acelerador já chegou ao valor de cruzeiro (0,25) no fim da aceleração, então o som do último quadro de aceleração é igual ao do primeiro de cruzeiro.
- Na **freada final** o pé sai do acelerador, o tom cai junto com o velocímetro e o volume some abaixo de 10% da velocidade: quando o jogo chama `_stop_engine_audio()` o som já está em silêncio (antes era corte seco).
- Orgânico: 2 formas de onda por camada (pulso "A/B", como cilindros diferentes) misturadas de forma suave, variação de ganho a cada 4 ignições, rajada de ruído sincronizada a cada ignição e leve oscilação lenta de tom/volume em tempo real.
- Emenda do loop contínua: cada loop tem exatamente 128 ciclos de ignição (1,6 s) e o ruído é filtrado de forma circular.

## 3) Cronologia medida (normal: 3,8 s de aceleração, 200 km/h)
| Tempo | Velocidade | Tom (pitch) | Camadas (volume) |
|---|---|---|---|
| 0,5 s | 6 km/h | 0,62 | só aceleração |
| 2,0 s | 65 km/h | 1,19 | só aceleração |
| 2,5 s | 96 km/h | 1,37 | aceleração → equilíbrio (cruzamento) |
| 3,0 s | 132 km/h | 1,51 | equilíbrio domina, cruzeiro entrando |
| 3,5 s | 174 km/h | 1,56 | cruzeiro domina |
| 3,8 s → | 193–198 km/h | ≈1,57 | cruzeiro estável |
| 22,5 → 26 s (freada) | 169 → 0 km/h | 1,57 → 0,55 | cruzeiro, volume cai até silêncio |

Nível: o motor novo tem a mesma média dos `.ogg` antigos (≈ -22 dBFS), sem clique de entrada (rampa de 90 ms).

## 4) Escala e web
- **Escala sozinho:** a mistura é guiada por `acceleration_elapsed / acceleration_duration` e pelo velocímetro (`_bionix_current_speed_kmh / _bionix_max_speed_kmh`). Trocar `ENGINE_ACCELERATION_DURATION_BY_DIFFICULTY`, `BIONIX_MAX_SPEED_KMH` ou criar outra dificuldade **não exige regerar nem editar áudio**. Cada dificuldade tem seu perfil de tom em `ENGINE_SOUND_PROFILE_BY_DIFFICULTY` (rotação de cruzeiro 0,80 / 0,85 / 0,90).
- **Web:** `AudioStreamWAV` mono 22,05 kHz com loop nativo (3 × 69 KB na memória), tocado em modo Stream (mantém a correção da V0.14.6). Sem `AudioStreamGenerator`, sem thread, sem JavaScript, sem bus novo. Geração de ~13 ms por camada (medida no desktop), feita **uma camada por quadro** na construção da cena e guardada em cache da sessão (próximas rodadas e entradas no minigame: imediato). O jogo é pausável: pausa/retoma preservados (`stream_paused` só é escrito quando muda).
- **Menos peso no export:** os dois `.ogg` e seus `.import` deixam de ser usados (seção 6).

## 5) Constantes para ajustar (`DLConfig.gd`)
`ENGINE_SOUND_VOLUME_DB` (-6,5: nível geral) · `ENGINE_LAYER_TRIM_DB` ([acel, equil, cruz]) · `ENGINE_RPM_CURVE` (2,6: maior = sobe mais rápido e acalma antes) · `ENGINE_BALANCE_START_RATIO` (0,50) / `ENGINE_BALANCE_END_RATIO` (0,94) · `ENGINE_THROTTLE_CRUISE` (0,25) · `ENGINE_LOAD_VOLUME_MIN` · `ENGINE_STOP_FADE_SPEED_RATIO` · `ENGINE_WOBBLE_PITCH` / `ENGINE_WOBBLE_VOLUME` (0 desliga) · `ENGINE_SMOOTH_*` · perfil por dificuldade (`cruise_rpm`, `pitch_idle`, `pitch_top`).
Timbre de cada camada: tabela `_profile()` em `DLEngineSynth.gd` (harmônicos, brilho, ruído).

## 6) Arquivos
| Arquivo | Mudança |
|---|---|
| `scenes/minigames/desviologico/modules/DLEngineSynth.gd` (+ `.uid`) | **Novo**: sintetizador e funções de mixagem |
| `scenes/minigames/desviologico/modules/DLEngineAudio.gd` | Reescrito (mesmos nomes de função: `DesvioLogico.gd` não mudou) |
| `scenes/minigames/desviologico/DLConfig.gd` | Constantes novas; saíram `ENGINE_ACCELERATION_SOUND`, `ENGINE_LOOP_SOUND`, `*_LOOP_ID`, `ENGINE_*_VOLUME_DB` antigos |
| `scripts/core/Paths.gd` | Saíram `SFX_CAR_ACCELERATION` e `SFX_CAR_ENGINE_LOOP` |
| `project.godot` | `config/version` 0.16.22 → 0.16.23 |

**Apague manualmente (não são mais referenciados por nenhum script/cena):**
`assets/sounds/efeitos/car_acceleration.ogg`, `car_acceleration.ogg.import`, `car_engine_loop.ogg`, `car_engine_loop.ogg.import`.
