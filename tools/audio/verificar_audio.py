#!/usr/bin/env python3
"""
ContalMaster - confere TODOS os audios (musicas e efeitos) contra o que o Godot 4.5 realmente importa.

Por que existe: na troca de trilhas as 12 musicas chegaram em Ogg *Opus* com extensao .ogg. O Godot so importa
Ogg *Vorbis*; o import falhou em silencio (.import com valid=false) e as trilhas ficaram mudas. Efeitos em WAV IMA-ADPCM
(22 kHz mono) tambem nao sao aceitos pelo importador de WAV (so PCM/float) e chegaram ~10 dB mais baixos que o restante.

O que confere (nada e alterado):
  1. .ogg  -> precisa ser Vorbis dentro de Ogg (nao Opus/MP3/WAV disfarcado).
  2. .wav  -> precisa ser PCM (16/24/32 bits ou float); ADPCM e rejeitado. Em assets/sounds/efeitos o padrao e .ogg:
              .wav ali gera AVISO (rode tools/audio/preparar_efeitos.py).
  3. taxa 44,1 kHz (aviso se outra); trilhas de musica em estereo.
  4. musicas: volume integrado perto de -14 LUFS (padrao do preparar_musicas.py); aviso se fugir mais de 1 LU.
  5. cada .import: sem 'valid=false' e com 'path=' (sinal de import que falhou).
  6. toda constante res://assets/sounds/... de scripts/core/Paths.gd aponta para um arquivo que existe.

Uso (na raiz do projeto, onde esta o project.godot):
    python tools/audio/verificar_audio.py            # confere tudo
    python tools/audio/verificar_audio.py --no-loudness   # sem medir LUFS (mais rapido)
Codigo de saida 1 se houver FALHA (ERRO); avisos nao reprovam.
Requisitos: Python 3 e ffprobe/ffmpeg no PATH.
Para CORRIGIR trilhas: python tools/audio/preparar_musicas.py   (converte para Vorbis 44,1 kHz e nivela em -14 LUFS).
Para CORRIGIR efeitos: python tools/audio/preparar_efeitos.py   (converte para Ogg Vorbis 44,1 kHz e nivela).
Efeitos novos: exporte em Ogg Vorbis 44,1 kHz (Audacity: Exportar > Ogg Vorbis, qualidade 5).
"""
import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

PCM_CODECS = {"pcm_s16le", "pcm_s24le", "pcm_s32le", "pcm_f32le", "pcm_u8"}
TARGET_LUFS = -14.0


def run(cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    except OSError as e:
        return subprocess.CompletedProcess(cmd, 127, "", str(e))


def probe(path):
    r = run(["ffprobe", "-v", "error", "-show_entries", "stream=codec_name,sample_rate,channels:format=format_name,duration",
             "-of", "json", str(path)])
    if r.returncode != 0:
        return None
    try:
        d = json.loads(r.stdout)
        s = (d.get("streams") or [{}])[0]
        return {"codec": s.get("codec_name", "?"), "rate": int(s.get("sample_rate", 0) or 0),
                "channels": int(s.get("channels", 0) or 0), "container": d.get("format", {}).get("format_name", "?")}
    except (ValueError, json.JSONDecodeError):
        return None


def lufs(path):
    r = run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128=peak=true", "-f", "null", "-"])
    m = re.search(r"I:\s+(-?[\d.]+)\s+LUFS", r.stderr.split("Summary:")[-1])
    return float(m.group(1)) if m else None


def main():
    ap = argparse.ArgumentParser(description="Confere os audios do ContalMaster contra o que o Godot importa.")
    ap.add_argument("--no-loudness", action="store_true", help="nao mede LUFS das musicas")
    args = ap.parse_args()
    root = Path(".")
    sounds = root / "assets" / "sounds"
    if not sounds.is_dir():
        sys.exit("ERRO: rode na raiz do projeto (onde esta o project.godot).")
    for tool in ("ffprobe", "ffmpeg"):
        if shutil.which(tool) is None:
            sys.exit(f"ERRO: '{tool}' nao encontrado no PATH (Windows: winget install Gyan.FFmpeg).")

    errors, warns = [], []
    files = sorted(p for p in sounds.rglob("*") if p.suffix.lower() in (".ogg", ".wav", ".mp3"))
    print(f"{'arquivo':46} {'formato real':22} LUFS")
    for p in files:
        rel = p.relative_to(root).as_posix()
        info = probe(p)
        if info is None:
            errors.append(f"{rel}: ffprobe nao consegue ler (arquivo corrompido?)")
            continue
        fmt = f"{info['codec']}/{info['rate'] // 1000 if info['rate'] % 1000 == 0 else info['rate'] / 1000:g}k/{info['channels']}ch"
        ext = p.suffix.lower()
        if ext == ".ogg" and not (info["codec"] == "vorbis" and "ogg" in info["container"]):
            errors.append(f"{rel}: e {info['codec'].upper()} com extensao .ogg. O Godot so importa Ogg VORBIS "
                          f"(rode tools/audio/preparar_musicas.py ou reexporte em Vorbis).")
        elif ext == ".wav" and info["codec"] not in PCM_CODECS:
            errors.append(f"{rel}: WAV {info['codec']} nao e aceito pelo Godot. Exporte WAV PCM 16 bits.")
        elif ext == ".wav" and "/efeitos/" in rel:
            warns.append(f"{rel}: efeito em WAV; o padrao dos efeitos e Ogg Vorbis (rode tools/audio/preparar_efeitos.py).")
        elif ext == ".mp3":
            warns.append(f"{rel}: MP3 funciona, mas o projeto padroniza em Ogg Vorbis/WAV PCM.")
        if info["rate"] != 44100:
            warns.append(f"{rel}: taxa {info['rate']} Hz (padrao do projeto: 44100 Hz).")
        loud = ""
        if "/musica/" in rel:
            if info["channels"] != 2:
                warns.append(f"{rel}: musica deveria ser estereo ({info['channels']} canal).")
            if not args.no_loudness and ext in (".ogg", ".wav"):
                v = lufs(p)
                loud = f"{v:.1f}" if v is not None else "?"
                if v is not None and abs(v - TARGET_LUFS) > 1.0:
                    warns.append(f"{rel}: volume {v:.1f} LUFS (alvo {TARGET_LUFS:g}); trilhas desniveladas soam 'divergentes'.")
        print(f"{rel:46} {fmt:22} {loud}")

    for imp in sorted(sounds.rglob("*.import")):
        rel = imp.relative_to(root).as_posix()
        txt = imp.read_text(encoding="utf-8", errors="replace")
        if re.search(r"^valid=false", txt, re.M) or not re.search(r"^path=", txt, re.M):
            errors.append(f"{rel}: import FALHOU (valid=false / sem path=). O Godot nao carrega este audio.")
        if not imp.with_suffix("").exists():
            warns.append(f"{rel}: .import sem o arquivo de audio correspondente.")

    paths_gd = root / "scripts" / "core" / "Paths.gd"
    if paths_gd.is_file():
        for m in re.finditer(r'const\s+(\w+)[^=\n]*=\s*"res://(assets/sounds/[^"]+)"', paths_gd.read_text(encoding="utf-8")):
            if not (root / m.group(2)).is_file():
                errors.append(f"Paths.gd {m.group(1)}: arquivo inexistente ({m.group(2)})")

    for w in warns:
        print("AVISO:", w)
    for e in errors:
        print("ERRO :", e)
    print(f"\n{len(files)} audio(s) | {len(errors)} erro(s) | {len(warns)} aviso(s)")
    print("RESULTADO:", "REPROVADO" if errors else "OK - todos os audios estao no formato que o Godot importa.")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
