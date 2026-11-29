# V0.16.22 (proposta): `loop_start` no Arquivo da Equipe e no modo livre

Base: 0.16.21. **A versão do jogo não foi alterada** (`project.godot` segue em 0.16.17).
**Não testado dentro do Godot** (sem Godot neste ambiente). A lógica foi validada por um porte da máquina de estados para Python (8 cenários); a análise da faixa foi feita por medição, **sem audição**.

## Onde a `loop_start` toca
| Tela | Arquivo |
|---|---|
| Arquivo da Equipe (hub) | `TeamArchive.gd` |
| Arquivo da Firma | `FirmaArchive.gd` |
| Perfis da equipe | `TeamProfiles.gd` |
| Detalhe de entrada do arquivo | `ArchiveEntry.gd` |
| Modo livre (lista de minigames) | `MenuMinigames.gd` e `GameManager.open_free_menu()` |

Todas as telas do Arquivo da Equipe usam a mesma faixa para não haver troca de música dentro do mesmo fluxo. `ModeSelect`, menu principal, Configurações, Pontuação e Conquistas seguem com a `music_menu`.
O `GameManager.open_free_menu()` também pede a `loop_start`: sem isso, voltar de um minigame ao modo livre tocaria o menu e trocaria logo em seguida.

## O que a medição mostrou
- A faixa tem **introdução suave de 20,0 s** (energia ≈ −20 dBFS, som escuro de ~500 Hz). A música "entra" de verdade **aos 20,00 s** (energia ≈ −12,8 dBFS, brilho ~1.900 Hz), no primeiro tempo de um compasso (96,07 BPM; 8 compassos = 19,99 s).
- Em telas de passagem rápida o jogador ouviria só a introdução. Acelerar a faixa sozinho não resolve: ×1,12 encurtaria a introdução só para ~17,9 s.

## O que foi feito (`AudioManager.gd`)
Tabelas por faixa, no topo do arquivo. Faixa que não está nelas toca exatamente como sempre:

| Constante | Valor para `loop_start` | Efeito |
|---|---|---|
| `MUSIC_TEMPO` | **1,12** | andamento ×1,12 ≈ 107,6 BPM (o menu tem ~108). `pitch_scale`: o tom sobe junto (~+2 semitons) |
| `MUSIC_START_OFFSET` | **20,0 s** | a faixa começa na entrada da música e o **loop volta a esse ponto** (não à introdução) |
| `MUSIC_FADE_IN_BY_KEY` | **1,0 s** (menu segue 2,5 s) | fade-in mais curto porque a visita é rápida |

- O fade-in passou a medir a posição **relativa ao ponto de partida** (com a faixa começando aos 20 s, a posição absoluta faria o fade terminar na hora).
- O andamento é aplicado na hora da troca de faixa (a faixa que sai mantém o seu durante o fade-out) e volta a 1,0 ao trocar para outra faixa ou parar.
- O fallback de `music_key_for_phase` agora é `"menu"` (antes `"loop_start"`), para a faixa acelerada nunca cair num minigame.

## Para ajustar o gosto
- Andamento: `MUSIC_TEMPO` (1,08 a 1,12 soa natural; 1,0 desliga). Ponto de início: `MUSIC_START_OFFSET` (0 = começa pela introdução).
- Se o tom mais agudo incomodar: reduzir o andamento, ou gerar uma versão com **time-stretch que preserva o tom** (ex.: `ffmpeg -i loop_start.ogg -af atempo=1.12 ...`) e voltar `MUSIC_TEMPO` a 1,0. Custa uma reencodagem Vorbis a mais.

## Pontos de atenção
- Trocar entre o menu e o Arquivo/modo livre custa ~1,8 s de transição (0,8 s de saída + 1,0 s de entrada). Em toques muito rápidos a troca pode ser cancelada antes de a nova faixa soar (testado no modelo: sem silêncio).
- Cada entrada na tela **recomeça aos 20 s** (não lembra onde parou).
- Pela medição (estimativa), o fim da faixa (262,8 s) não cai exatamente em compasso; o loop volta a 20 s com o mesmo pequeno desencontro que o arquivo já tinha ao voltar a 0 s. Só aparece em visitas de mais de 4 min.

## Como testar no Godot
1. Menu principal → modo de jogo → **Arquivo da Equipe**: o menu sai e a `loop_start` entra em ~1 s, **já no groove** (sem a introdução calma), mais animada que o original.
2. Navegue Arquivo → Perfis → Detalhe → Firma → volta: a música **não troca nem reinicia** dentro do Arquivo.
3. Modo de jogo → **Modo livre**: mesma música. Entre em um minigame e conclua: após a novel, ao voltar ao modo livre ela deve entrar de novo no ponto certo.
4. Confirme que Configurações, Pontuação, Conquistas e Seleção de modo seguem com a música do menu.
5. Deixe a tela parada por mais de 4 minutos e confira que o loop volta ao groove (sem a introdução).
