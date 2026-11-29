# V0.16.21 (proposta): fades de música e som da roleta sincronizado

Base: 0.16.20. **A versão do jogo não foi alterada** (`project.godot` segue em 0.16.17).
**Não testado dentro do Godot** (sem Godot neste ambiente). A lógica dos fades foi validada por um porte da máquina de estados para Python (10 cenários) e as constantes do GDScript foram conferidas contra as simulações. Teste no Godot conforme o fim deste documento.

## O que mudou

| Arquivo | Mudança |
|---|---|
| `scripts/autoloads/AudioManager.gd` | Fade-in/fade-out de música; `stop_music(fade)` e `fade_out_music()`; som controlado (`start_controlled_sfx` / `set_controlled_sfx` / `stop_controlled_sfx`) |
| `scenes/minigames/roletarisco/RoletaRisco.gd` | Som da roleta acompanha a física do giro; constantes `SPIN_DECELERATION` e `TENSION_START_SPEED` agora são usadas pelo `_process` **e** pelo som (uma fonte só) |
| `scripts/autoloads/GameManager.gd` | A música segue durante a novel pós-minigame e sai em fade-out quando a novel termina (`after_debrief`); a `loop_start` deixa de tocar entre fases |

## Fades de música (`AudioManager.gd`)
- **Entrada:** toda música começa em silêncio e sobe. Menu/lobby: **2,5 s**. Demais: **1,5 s**. O progresso acompanha a **posição real de reprodução**, não o relógio: no navegador o áudio só começa no primeiro toque do jogador, e o fade não pode terminar antes disso. Trava de segurança: se a posição não andar por 8 s, libera o volume (nunca fica mudo).
- **Saída:** trocar de música faz a atual **sair em 0,8 s** e a nova entrar com fade-in (antes: corte seco). Pedir a música que já toca não reinicia nada (navegar entre menus segue sem corte).
- **Fim da novel (não do minigame):** a música do minigame **continua durante a novel** pós-minigame (debrief) e só sai quando ela termina ou é pulada: `after_debrief()` aciona `fade_out_music(1,4 s)`, na campanha e no modo livre. Em seguida a música do próximo passo (transição, menu ou final) entra com fade-in. Se não houver novel, o fade acontece direto ao concluir o minigame. Ao concluir o minigame só o som controlado da roleta é encerrado.
- Curva: volume = progresso², suave ao ouvido. Com o jogo pausado ou a aba suspensa a troca é imediata (os fades não podem travar).
- `stop_music()` sem argumento continua parando **na hora** (o `WebBridge` depende disso ao encerrar).

Constantes (topo do bloco no `AudioManager.gd`): `MUSIC_FADE_IN_SECONDS`, `MUSIC_FADE_IN_MENU_SECONDS`, `MUSIC_FADE_OUT_SECONDS`. No `GameManager.gd`: `NOVEL_END_MUSIC_FADE_SECONDS` (**0 = desliga** esse fade; a música segue até a próxima assumir, já com a troca suave de 0,8 s).

## Som da roleta
O `roleta.ogg` novo (14 s) é uma textura **plana**: volume constante e tiques a cada ~40 ms, com corte seco no fim. Ele não traz início, meio e parada próprios, então o jogo desenha a curva e a sincroniza com a roda. Antes o som era disparado uma vez, nunca era parado e seguia tocando depois da roda parar.

Cronômetro (a velocidade inicial é sorteada em 1.520–1.980 °/s; a roda desacelera 250 °/s² até 160 °/s e depois entra nos 2,85 s de tensão):

| Momento | v0 = 1.520 (mais lento) | v0 = 1.750 (típico) | v0 = 1.980 (mais rápido) | Som |
|---|---|---|---|---|
| **Início** (sobe do silêncio) | 0 a 0,45 s | 0 a 0,45 s | 0 a 0,45 s | volume 0 → 100 %, tom 0,92 → 1,00 |
| **Meio** (volume cheio) | 0,45 a 2,7 s | 0,45 a 3,2 s | 0,45 a 3,6 s | 100 %, tom ~1,00 |
| **Parando** (fase rápida) | 2,7 a 5,4 s | 3,2 a 6,4 s | 3,6 a 7,3 s | 100 % → 45 %, tom → 0,85 |
| **Tensão** (roda quase parando) | 5,4 a 8,3 s | 6,4 a 9,2 s | 7,3 a 10,1 s | 45 % → **0**, tom → 0,62 |
| **Parada / resultado** | **8,3 s** | **9,2 s** | **10,1 s** | silêncio exato; em seguida toca `correto`/`errado` |

O arquivo (14 s) sempre cobre o giro (máximo 10,1 s). Sair da cena, pausar ou concluir o minigame durante o giro encerra/pausa o som junto (se a cena parar de atualizá-lo por ~0,5 s, ele sai sozinho).
Constantes (topo do `RoletaRisco.gd`): `ROULETTE_SFX_FADE_IN_SECONDS`, `ROULETTE_SFX_PLATEAU`, `ROULETTE_SFX_GAIN_TENSION`, `ROULETTE_SFX_GAIN_CURVE`, `ROULETTE_SFX_PITCH_START/SLOW/END`.

## Não alterado (de propósito)
- **Motor do Desvio Lógico** (`DLEngineAudio`): tem crossfade próprio e proteções da V0.14.6 para a web; o ronco de aceleração é feedback de jogo. Mexer ali arriscaria regressão.
- **Efeitos curtos** (clique, certo/errado, explosão, conquista, porta): fade-in os deixaria sem ataque.
- **`roleta.ogg`**: arquivo do criador mantido como veio (48 kHz estéreo, válido). O `verificar_audio.py` mostra só um aviso de taxa.

## Pontos de atenção
- A novel final da campanha (`CutsceneFinal`) mantém a `musica_final` até o jogador voltar ao menu; aí ela sai (0,8 s) e o menu entra com fade-in.
- A `loop_start` não toca mais entre fases (com fades ela apareceria por ~1 s antes da música da fase). A transição já assumia a música da fase.
- Tom da roleta: o pitch cai até 0,62 para os tiques ficarem mais espaçados. **Não foi possível ouvir o resultado**; se soar estranho, aumente `ROULETTE_SFX_PITCH_END` (ex.: 0,8) ou iguale `PITCH_START/SLOW/END` a 1,0 para só ter o volume acompanhando a roda.

## Como testar no Godot
1. **Lobby:** abra o jogo; a música do menu sobe devagar (~2,5 s). Navegue entre menus: sem reinício.
2. **Troca:** menu → minigame: a música do menu sai e a do minigame entra baixa e sobe.
3. **Fim de minigame:** conclua um; a música **continua durante a novel**. Quando a novel termina (ou é pulada com Esc/“Pular”), a música desce em ~1,4 s e a próxima entra com fade-in. Teste na campanha e no modo livre.
4. **Roleta:** gire. Ouça subir, ficar cheia, ir diminuindo e **silenciar no instante em que a roda para**, seguida do som de certo/errado. Repita algumas vezes (a velocidade muda).
5. **Interrupções:** pause durante o giro (o som deve pausar e retomar) e saia pelo menu durante o giro (o som não pode continuar).
6. **Web:** abra em navegador e confirme que a música do menu só sobe depois do primeiro toque, sem começar alta.
