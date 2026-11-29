# V0.16.20 (proposta) — Correção do áudio das trilhas novas

Base: 0.16.17 + limpeza de TI (0.16.19). **A versão do jogo não foi alterada** (`project.godot` segue em 0.16.17).
**Não testado dentro do Godot** (sem Godot neste ambiente). Foi validado com ffprobe/ffmpeg e com o `verificar_audio.py`; confirme abrindo o projeto (ver "Como confirmar").

## Sintoma
Após a troca de trilhas: importação com erro, músicas mudas e volumes divergentes entre os sons.

## Causa
| # | Achado | Efeito |
|---|---|---|
| 1 | As **12 músicas** novas são Ogg **Opus** a 48 kHz com extensão `.ogg`. O Godot 4.5 só importa Ogg **Vorbis**. | Import falhou: todos os `.ogg.import` ficaram com `valid=false`, sem `path=` e sem `loop=true`. `load()` devolve nulo e o `AudioManager` avisa "Arquivo de música inválido": **trilha muda**. É o mesmo tipo de falha da V0.13.1 (MP3 com extensão `.ogg`). |
| 2 | Volume das músicas **não** é uniforme: de −9,8 a −16,3 LUFS (6,5 LU de diferença); 7 das 12 com pico real acima de 0 dBFS (intro +2,4). | "Divergência" entre trilhas. O padrão do jogo é −14 LUFS (as antigas mediam −14,0 a −14,4). |
| 3 | 4 efeitos (`correto`, `errado`, `explosion`, `roleta`) vieram em **WAV IMA-ADPCM** 4 bits, mono, 22 kHz. O importador de WAV do Godot lê PCM/float, não ADPCM. | Efeito pode não importar. Além disso estavam em ≈ −24,5 LUFS, uns 8 a 10 dB abaixo do restante (o `errado` com pico em −20 dBFS fica quase inaudível sobre a música). |
| 4 | `car_engine_loop.ogg` termina com ~25 ms de silêncio digital e corte seco. | Com o loop do Desvio Lógico (`loop_offset` 0,12 s) gera um "tique" a cada volta (~3,9 s). |
| 5 | `clique.ogg`: 0,84 s, dos quais 0,22 s de som e 0,6 s de silêncio; 48 kHz. | Funciona, mas ocupa um player do pool sem necessidade. |

Sobre a "sonoridade padronizada" informada pelo criador: é verdade para o **codec** (as 12 trilhas são todas Opus/48 kHz/estéreo) e para o **nível dos 4 efeitos** (todos ≈ −24,5 LUFS). Não é verdade para o **volume das trilhas** (item 2). Nenhum desses dois padrões é compatível com o que o jogo carrega, por isso foi adotado o padrão do projeto.

## O que foi feito
- **12 trilhas** → Ogg Vorbis 44,1 kHz estéreo, ~75–83 kbps, nivelado em −14 LUFS (todas entre −14,0 e −14,2), nenhum pico acima de 0 dBFS, duração idêntica à original (±10 ms), marca `contalmaster-audio-v1`. Feito com o próprio `tools/audio/preparar_musicas.py` (sem alterar o script).
- **12 `.ogg.import`** restaurados ao padrão do projeto (sem `valid=false`, com `loop=true`, mesmos UIDs). O Godot recria os arquivos importados ao abrir.
- **Padrão único dos efeitos: Ogg Vorbis (`.ogg`)**. Os 4 efeitos em WAV ADPCM (`correto`, `errado`, `explosion`, `roleta`) foram convertidos para `.ogg` Vorbis 44,1 kHz mono (q5). Nível: alvo −16 LUFS (média dos efeitos antigos) limitado a pico −1,5 dBFS: `correto` −16,1 (pico −5,1), `errado` −16,0 (−12,2), `explosion` −16,1 (−2,9); `roleta` ficou em −25,5 (pico −1,8) porque já estava no teto de pico.
- **`scripts/core/Paths.gd`**: `SFX_CORRECT`, `SFX_WRONG`, `SFX_EXPLOSION` e `SFX_ROULETTE` apontam para os `.ogg`. Esta era a única referência aos `.wav` no projeto.
- **Remover** (ver `REMOVER.txt`): os 4 `.wav` e os 4 `.wav.import`. Os `.import` dos 4 `.ogg` novos o Godot cria sozinho ao abrir o projeto (normal para arquivo novo).
- **`clique.ogg`**: aparado em 0,30 s (fade de 50 ms), 44,1 kHz.
- **`car_engine_loop.ogg`**: removido o silêncio final e feito crossfade de 60 ms (potência igual) com o ponto de reentrada 0,12 s. Antes: queda a −88 dB e salto de amostra de 0,106; depois: sem queda e salto de 0,002.
- **Não alterados** (já no padrão): `car_acceleration`, `conquista`, `porta_abrindo`.
- Novos: `tools/audio/verificar_audio.py` (confere todos os áudios, os `.import` e as constantes de `Paths.gd`) e `tools/audio/preparar_efeitos.py` (par do `preparar_musicas.py`: converte qualquer `.wav` ou `.ogg` inválido para Ogg Vorbis, nivela e remove o `.wav`; idempotente). O verificador avisa se aparecer `.wav` em `efeitos/`.

## Para o criador das trilhas (próximas entregas)
Exportar **tudo em Ogg Vorbis, 44,1 kHz**: música em estéreo e efeitos em mono ou estéreo (Audacity: Exportar > Ogg Vorbis, qualidade 4–5). Não usar Opus, MP3 nem WAV/ADPCM. Se houver os **masters originais** (WAV/FLAC), prefira converter a partir deles: as trilhas atuais passaram por Opus → Vorbis, que acumula uma perda pequena.
Depois de colocar os arquivos: `python tools/audio/preparar_musicas.py` e `python tools/audio/preparar_efeitos.py`, e conferir com `python tools/audio/verificar_audio.py`.

## Como confirmar (no Godot)
1. Feche o Godot, aplique o ZIP, **apague os arquivos do `REMOVER.txt`** e abra o projeto. Aguarde a reimportação (aparecem 4 `.ogg.import` novos); o painel **Saída** não deve mostrar erro de áudio.
2. Rode `python tools/audio/verificar_audio.py`: deve terminar com "OK".
3. Ouça: menu, intro, cada minigame, final, e os efeitos (clique, certo, errado, explosão no Stop/Naval, roleta, conquista, porta). No Desvio Lógico, escute o motor em loop.
4. Web: teste uma vez no navegador (a música usa o modo Stream).

## Pontos de atenção
- A `roleta.ogg` nova dura 3,1 s; o giro da roleta dura vários segundos (desaceleração de 250°/s² a partir de ~1.500–2.000°/s), então o som acaba antes da roda parar. É conteúdo do criador; não foi alterado.
- O `errado.ogg` tem pouca diferença entre o pico e o volume médio (som sustentado, sem transiente forte): em −16 LUFS o pico fica em −12,2 dBFS, mais baixo que `correto`/`explosion`, embora com volume percebido equivalente. Se quiser mais presença, rode `preparar_efeitos.py --target-lufs -14` num arquivo original.
- Se o criador tiver outro alvo de volume para as trilhas, use `preparar_musicas.py --force --target-lufs X` nos originais.
