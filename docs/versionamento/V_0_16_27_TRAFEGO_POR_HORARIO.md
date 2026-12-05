# V0.16.27 — Tráfego realmente progressivo por horário (azul → amarelo → vermelho)

Base: 0.16.26. Vale para as 3 dificuldades. Exporte o build web de novo. Testado no Godot 4.5 (headless, cena real). Não testado com jogadores humanos.

## Diagnóstico (medido, sem jogador reagindo; 4–8 percursos por horário)
O tráfego estava **praticamente plano**: Normal 10,5 carros por percurso no Amanhecer × 11,2 na Noite (+7%); Fácil 8,3 → 9,0; Difícil 13,7 → 14,3. Causas (somadas):
1. O intervalo entre ondas do Amanhecer (Normal 1,26 s) já nascia colado no **espaçamento seguro** (~1,4 s por carro): só havia ~7% de margem para subir.
2. `DIRECTOR_MAX_LANE_GAP` (cada faixa recebe um carro a cada 5,4 / 4,2 / 3,6 s) era **igual o dia todo**, impondo uma densidade mínima mesmo de manhã.
3. A chance de dupla (18% → 55%) quase não adicionava densidade, porque o espaçamento já era o teto.
4. `TRAFFIC_SPAWN_MULT` só mexe no atraso do primeiro carro.

## Fórmula nova: curva do dia (`DLConfig.gd`, seção "TRAFEGO POR HORARIO")
Uma única curva `TRAFFIC_DAY_LEVEL = [0, 0.19, 0.39, 0.59, 0.79, 1]` (0 = Amanhecer vazio, 1 = pico da Noite) alimenta três coisas ao mesmo tempo:
| O quê | Amanhecer (nível 0) → Noite (nível 1) |
|---|---|
| Intervalo entre ondas (`TRAFFIC_INTERVAL_MULT_*`; interpola a **densidade**, 1/intervalo) | ×3,1 → ×1,08 (o intervalo base de cada dificuldade continua em `DIRECTOR_INTERVAL`) |
| Tempo máximo de uma faixa sem carro (`TRAFFIC_LANE_GAP_MULT_*`) | ×2,4 → ×1,0 |
| Chance de dupla (`TRAFFIC_PAIR_CHANCE_*`, × `DIRECTOR_PAIR_DIFFICULTY_MULT`) | 4% → 55% |
Saíram `DIRECTOR_INTERVAL_ROUND_MULT` e `DIRECTOR_PAIR_CHANCE_BY_ROUND` (substituídos por `traffic_interval_mult()` e `traffic_pair_chance()`; `DLTraffic.gd` usa as funções). O **espaçamento seguro entre carros não mudou**.
Estética: a bolinha atual do painel pulsa mais rápido conforme o nível do horário (azul calmo → vermelho agitado), em `DesvioLogico.gd`.

## Resultado: carros por percurso (Amanhecer → Noite)
| Dif. | Antes | Agora |
|---|---|---|
| Fácil | 8,3 · 8,8 · 9,0 · 9,0 · 9,0 · 9,0 | **4,8 · 5,1 · 6,6 · 7,1 · 8,2 · 8,8** |
| Normal | 10,5 · 10,8 · 11,0 · 11,0 · 11,0 · 11,2 | **5,2 · 6,5 · 7,9 · 9,4 · 10,4 · 11,0** |
| Difícil | 13,7 · 13,8 · 14,0 · 14,0 · 14,3 · 14,3 | **7,0 · 9,0 · 10,6 · 12,2 · 13,2 · 14,2** |
O pico da Noite ficou igual ao que cada dificuldade já tinha; a manhã ficou ~45–50% do pico. Intervalo médio do Normal: 3,0 s (azul) → 1,5 s (vermelho).

## Impacto no equilíbrio (robô, 36 percursos; chance de chegar ao final nas 6 perguntas)
Fácil (reação 0,50 s) 97% → 99% · Normal (0,40 s) 89% → 94% · Difícil (0,40 s) 51% → 41% (dentro da variação do teste). A dificuldade agora **sobe por horário** (Difícil, batidas/percurso: 0,17 · 0,17 · 0,67 · 0,83 · 0,83 · 1,17; antes 0,17 · 0,17 · 0,17 · 0,67 · 1,17 · 1,17).

## Botões de ajuste
`TRAFFIC_DAY_LEVEL` (formato da curva: valores mais baixos nos primeiros = manhã mais vazia) · `TRAFFIC_INTERVAL_MULT_MORNING` (3,1; maior = Amanhecer mais vazio) · `TRAFFIC_INTERVAL_MULT_NIGHT` (1,08; abaixo de ~1,0 o espaçamento seguro vira o teto e os últimos horários ficam iguais) · `TRAFFIC_LANE_GAP_MULT_MORNING` (2,4) · `TRAFFIC_PAIR_CHANCE_*`.
