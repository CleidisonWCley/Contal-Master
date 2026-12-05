# V0.16.28 — Zonas de clique realmente invisíveis + bordas azul claro (Rota A) e laranja (Rota B)

Base: 0.16.27. Exporte o build web de novo. Verificado com capturas de tela da cena real (Godot 4.5, renderizador OpenGL por software) e teste de clique.

## Causa de "dois botões visíveis, um azul e um laranja"
Os botões de clique (`LaneClickLayer`, criados por `_make_lane_button()`) **já eram invisíveis**: `StyleBoxEmpty` em todos os estados e fonte transparente (confirmado na cena: `normal=hover=pressed=focus=disabled=StyleBoxEmpty`).
O que aparecia eram duas faixas **desenhadas por `_on_road_layer_draw()`** quando `state == DECISION`: a metade esquerda em ciano (0, 0.95, 1.0, α 0,12) e a direita em laranja (1.0, 0.55, 0.0, α 0,12), da altura 25% até o fim da tela, **exatamente nas áreas dos botões de clique**. Resquício de quando essas zonas eram uma dica visual: parecia "dois botões", um azul e um laranja, e escurecia a pista com um corte seco no meio.

## Mudanças
- `DesvioLogico.gd` → `_on_road_layer_draw()`: removidas as duas faixas. Na escolha nada mais é pintado sobre a pista. Os botões de clique continuam (invisíveis) e funcionando: clique/toque na metade esquerda = Rota A, direita = Rota B (testado).
- `DesvioLogico.gd` → `_make_choice_button()`: só a **borda** do cartão muda por rota; fundo, fonte e tamanho iguais. Hover (borda branca) e pressionado (borda dourada) não mudam.
- `DLConfig.gd`: novas constantes editáveis `ROUTE_A_BORDER_COLOR = Color(0.45, 0.82, 1.0, 0.95)` (azul claro) e `ROUTE_B_BORDER_COLOR = Color(1.0, 0.58, 0.14, 0.95)` (laranja).

## Observação
As setas dos cartões continuam ciano nas duas rotas (só a borda mudou, como pedido). Se quiser a seta de B laranja, é a cor de ícone em `_apply_choice_arrow()` (`DesvioLogico.gd`).
