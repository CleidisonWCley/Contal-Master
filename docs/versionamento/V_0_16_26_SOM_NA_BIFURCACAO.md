# V0.16.26 — Som de "correto" no feedback de pontos da bifurcação

Base: projeto do usuário (0.16.25 já aplicada). Só `DesvioLogico.gd` muda. Exporte o build web de novo.

## O que acontecia
Ao chegar na bifurcação, `_enter_decision_phase()` chama `_apply_route_reached_bonus_once()`, que soma o bônus de rota (Fácil +5 / Normal +10 / Difícil +15) e mostra o "+N" verde no canto do placar. Esse feedback era só visual.

## Mudança
- `_apply_route_reached_bonus_once()` agora toca `AudioManager.play_sfx("correto")` (o mesmo som das respostas corretas) junto com o "+N".
- O som só toca se o "+N" realmente aparece: bônus maior que zero depois da escala de pontos do modo (`question_score_scale`). Para isso a conta da escala virou `_scaled_score_delta()`, usada também por `_apply_score_delta()` (sem mudança de comportamento).
- O som obedece ao slider de Efeitos e à proteção de rajada do `AudioManager` (`SFX_MIN_GAP_MSEC`). A penalidade de rota não alcançada e as batidas continuam como antes (a batida já toca "errado").

## Verificado (cena real, Godot 4.5 headless)
Aceleração e percurso: nenhum "correto". Ao entrar em decisão: pontos 0 → 10, 1 popup "+N" no HUD, 1 player de "correto" tocando, e ele não é cortado pelo desligamento do motor.
Não testado: escuta em navegador/celular.
