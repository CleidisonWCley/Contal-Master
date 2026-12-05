# V0.16.29 — Seta da Rota B em laranja

Base: 0.16.28. Exporte o build web de novo. Verificado por captura de tela da cena real (Godot 4.5).

- `DesvioLogico.gd` → `_apply_choice_arrow()`: a seta do cartão ROTA B (aponta para a direita) usa `ROUTE_B_ARROW_COLOR` (laranja); a da ROTA A continua ciano (`ROUTE_A_ARROW_COLOR`, mesmo valor de antes). Vale para os 5 estados do ícone (normal, hover, pressionado, foco, hover+pressionado).
- `DLConfig.gd`: novas constantes `ROUTE_A_ARROW_COLOR = Color(0.0, 0.95, 1.0)` e `ROUTE_B_ARROW_COLOR = Color(1.0, 0.58, 0.14)` (mesmo laranja da borda `ROUTE_B_BORDER_COLOR`).
- Se quiser a seta de A também azul claro como a borda, troque `ROUTE_A_ARROW_COLOR` por `Color(0.45, 0.82, 1.0)`.
