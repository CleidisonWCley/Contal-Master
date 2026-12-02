# V0.16.24 — Motor mudo ao mexer nas configurações + Difícil justo (espaçamento, velocidade, altura)

Base: 0.16.23. Copie os arquivos por cima do projeto mantendo as pastas e **exporte o build web de novo**.
Testado no Godot 4.5-stable (headless, cena real). **Não testado:** escuta em navegador/celular e jogadores humanos (a calibração do Difícil usa um robô com reação humana, ver seção 2).

## 1) Bug: som do carro fica mudo depois de mexer em Música/Efeitos
**Causa (reproduzida na cena):** os sliders ficam dentro do menu de pausa. Ao abrir a pausa, o jogo faz `stream_paused = true` nas 3 camadas do motor. No Godot 4.5 um player pausado passa a reportar `playing = false`. Na hora de retomar, `DLEngineAudio._set_engine_audio_paused(false)` só despausava os players com `playing == true`, ou seja, **nenhum**: as camadas ficavam pausadas para sempre (e a "rede de segurança" também as ignorava). Não era o slider: qualquer pausa → retomar deixava o motor mudo; os sliders só coincidem porque estão no menu de pausa.
**Correção (`DLEngineAudio.gd`):**
- Pausar/retomar passa a usar o estado do próprio módulo (`_playing`), não `player.playing`.
- Rede de segurança (4x/s): com o jogo rodando, nenhuma camada pode ficar pausada ou parada; se ficar (aba do navegador, outro código), religa sozinha.
**Verificado:** abrir pausa → efeitos 1.0→0.4 → música 0.5→0.2 → retomar: as 3 camadas voltam a tocar e o volume segue o slider de efeitos (-12,4 → -17,4 dB). Mudar música/efeitos com o jogo rodando também funciona.
**Regra de volume (mantida):** o motor obedece ao slider de **Efeitos** (e a 0 fica mudo de propósito); o slider de **Música** não o afeta.

## 2) Difícil "quase impossível": diagnóstico medido
Tempo (s) entre um carro e o seguinte na faixa oposta, no Difícil antigo: **0,82–0,88 s**. A troca de faixa leva **0,46 s** (tween fixo) e a reação humana é ~0,25–0,30 s: sobravam ~0,1 s. No Normal esse intervalo é 1,30–1,38 s, no Fácil ~1,5 s.
Janela entre o carro nascer e atingir o Bionix parado na altura de retenção (0,52 da tela): **Difícil 0,84 s** · Normal 1,16 s.
Ainda: a integridade **não reseta entre as 6 perguntas** (limite de 4 batidas na partida toda).
**Teste:** um robô joga a cena real (reação humana, olha os dois lados, troca de faixa de verdade, 6–8 percursos por horário 1/3/6). Antes: com reação **0,30 s** o Difícil antigo dava **4,5 batidas/percurso e derrubava 14 de 18** percursos (o Normal: 0,06); com 0,40 s: 5,5 batidas e 23 de 24 quedas. As batidas se concentravam de 12 a 17 s, com o Bionix colado no horizonte.

## 3) Mudanças (somente Difícil; Fácil e Normal não mudam)
| O quê | Antes → Agora |
|---|---|
| Velocidade do cenário (`world_speed`) | 890 → **770** (Normal 620) |
| Velocidade dos carros (`npc_speed`) | 405 → **345** (Normal 292) |
| Velocímetro máximo (`BIONIX_MAX_SPEED_KMH`) e som do motor | 240 → **225** km/h (Normal 200) |
| Movimento das props laterais (`_difficulty_motion_factor`) | 2,35 → **2,05** (Normal 1,72) |
| Espaçamento mesma faixa (`_same_lane_spacing_ratio`) | 0,150 → **0,175** (≈0,86 s → ≈1,1 s) |
| Espaçamento faixas opostas (`_cross_lane_spacing_ratio`) | 0,155 → **0,200** (≈0,88 s → ≈1,2 s) |
| Atraso entre carros da dupla (`_traffic_wave_combo_delay_base`) | 1,04 / 0,96 → **1,15 / 1,05** |
| Folga mínima de reação no nascimento (`SPAWN_MIN_REACTION_SECONDS`) | 0,66 → **0,80** s |
| **Altura de retenção do Bionix** (nova `CAR_ROUTE_SAFE_HOLD_Y_RATIO_BY_DIFFICULTY`) | 0,52 → **0,55** (Fácil/Normal seguem 0,52) |
Não mudei: integridade (25% por batida), densidade de ondas, pontuação.

## 4) Resultado (robô, batidas por percurso; 8 percursos por horário)
| Reação do robô | Normal | Difícil antigo | Difícil novo |
|---|---|---|---|
| 0,30 s | 0,06 | 4,5 (14/18 quedas) | **0,00** |
| 0,40 s | 0,46–0,79 | 5,5 (23/24 quedas) | **0,17** |
| 0,50 s | 2,39 | 6,6 (18/18 quedas) | **2,04** |
Leitura: o Difícil antigo exigia reação melhor que a humana; o novo exige cerca de 0,1 s a mais de atenção que o Normal, com limite de 4 batidas (Normal 6), cenário mais rápido e carros mais frequentes. Um robô erra menos que gente: se ficar fácil ou difícil demais, ajuste só estes botões:
- **Mais fácil:** `CAR_ROUTE_SAFE_HOLD_Y_RATIO_BY_DIFFICULTY["dificil"]` (0,55 → 0,57; com 0,57 o robô quase não bate) ou `npc_speed` menor.
- **Mais difícil:** 0,55 → 0,54 (com 0,54 o robô faz 0,83 batidas/percurso com reação 0,40 s) ou espaçamentos menores.

## 5) Arquivos
`scenes/minigames/desviologico/modules/DLEngineAudio.gd` (correção do mudo) · `scenes/minigames/desviologico/DLConfig.gd` · `scenes/minigames/desviologico/DesvioLogico.gd` · `scenes/minigames/desviologico/modules/DLTraffic.gd` · `project.godot` (0.16.24) · este documento.
