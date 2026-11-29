#!/usr/bin/env python3
"""
ContalMaster - prepara os EFEITOS (assets/sounds/efeitos) para o Godot. Par do preparar_musicas.py (que cuida das trilhas).
PADRAO DO PROJETO: todo efeito e Ogg Vorbis 44,1 kHz (.ogg), igual as trilhas.

O que faz, para cada arquivo da pasta:
  1. .wav (qualquer codec: PCM, IMA-ADPCM...) -> converte para .ogg Vorbis 44,1 kHz e NIVELA o volume: ganho que leva o efeito
     a --target-lufs, mas NUNCA acima do teto de pico (--ceiling-db) para nao estourar. Depois APAGA o .wav e o .wav.import.
  2. .ogg que nao e Vorbis (Opus/MP3 disfarcado) -> converte para Ogg Vorbis 44,1 kHz (mesmo nivelamento).
  3. .ogg que ja e Vorbis -> nao mexe (clique, conquista, porta, loops do motor ja estao no padrao).
LEMBRETE: ao trocar .wav por .ogg, atualize a constante correspondente em scripts/core/Paths.gd (o script avisa quais).

Uso (na raiz do projeto, onde esta o project.godot):
    python tools/audio/preparar_efeitos.py --check     # so confere
    python tools/audio/preparar_efeitos.py             # converte o que precisar
    python tools/audio/preparar_efeitos.py --target-lufs -18 --ceiling-db -2
Padrao: alvo -16 LUFS (media dos efeitos da V0.16.17: -13 a -18) e teto de pico -1,5 dBFS. Vorbis q5 (~160 kbps mono/estereo curto).
Requisitos: Python 3 e ffmpeg/ffprobe no PATH. Feche o Godot antes (Windows trava o arquivo aberto).
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path


def run(cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    except OSError as e:
        return subprocess.CompletedProcess(cmd, 127, "", f"nao foi possivel executar '{cmd[0]}': {e}")


def probe(path):
    r = run(["ffprobe", "-v", "error", "-show_entries", "stream=codec_name,sample_rate,channels:format=format_name",
             "-of", "json", str(path)])
    if r.returncode != 0:
        return None
    try:
        d = json.loads(r.stdout)
        s = (d.get("streams") or [{}])[0]
        return {"codec": s.get("codec_name", "?"), "rate": int(s.get("sample_rate", 0) or 0),
                "container": d.get("format", {}).get("format_name", "?")}
    except (ValueError, json.JSONDecodeError):
        return None


def measure(path):
    """(LUFS integrado, pico real em dBFS) ou (None, None)."""
    r = run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128=peak=true", "-f", "null", "-"])
    t = r.stderr.split("Summary:")[-1]
    i, p = re.search(r"I:\s+(-?[\d.]+)\s+LUFS", t), re.search(r"Peak:\s+(-?[\d.]+)\s+dBFS", t)
    return (float(i.group(1)), float(p.group(1))) if i and p else (None, None)


def to_vorbis(src, dst, gain_db):
    """Codifica src em dst (.ogg Vorbis 44,1 kHz) com o ganho dado; so grava o destino se deu certo."""
    tmp = dst.with_name(dst.stem + ".tmp.ogg")
    cmd = ["ffmpeg", "-v", "error", "-y", "-i", str(src), "-map", "0:a:0", "-map_metadata", "-1",
           "-af", f"aresample=44100,volume={gain_db:.2f}dB", "-c:a", "libvorbis", "-q:a", "5", "-ar", "44100",
           "-f", "ogg", str(tmp)]
    r = run(cmd)
    if r.returncode != 0 or not tmp.exists():
        tmp.unlink(missing_ok=True)
        raise RuntimeError(r.stderr.strip() or "falha no ffmpeg")
    os.replace(tmp, dst)


def main():
    ap = argparse.ArgumentParser(description="Valida e padroniza (Ogg Vorbis) os efeitos sonoros do ContalMaster.")
    ap.add_argument("folder", nargs="?", default="assets/sounds/efeitos")
    ap.add_argument("--check", action="store_true", help="apenas confere; nao altera arquivos")
    ap.add_argument("--target-lufs", type=float, default=-16.0)
    ap.add_argument("--ceiling-db", type=float, default=-1.5, help="teto de pico real apos o ganho (dBFS)")
    args = ap.parse_args()
    for tool in ("ffmpeg", "ffprobe"):
        if shutil.which(tool) is None:
            sys.exit(f"ERRO: '{tool}' nao encontrado no PATH (Windows: winget install Gyan.FFmpeg; feche e reabra o terminal).")
    folder = Path(args.folder)
    if not folder.is_dir():
        sys.exit(f"ERRO: pasta '{folder}' nao existe. Rode na raiz do projeto.")

    failed, pending, changed = 0, 0, []
    for stale in folder.glob("*.tmp.ogg"):
        if not args.check:
            stale.unlink(missing_ok=True)
    print(f"{'arquivo':22} {'formato real':22} {'LUFS':>6} {'pico':>6}  acao")
    for p in sorted(x for x in folder.iterdir() if x.suffix.lower() in (".wav", ".ogg") and ".tmp." not in x.name):
        info = probe(p)
        if info is None:
            print(f"{p.name:22} {'ILEGIVEL':22}  ERRO: ffprobe nao le o arquivo"); failed += 1; continue
        fmt = f"{info['codec']}/{info['rate']}"
        is_wav = p.suffix.lower() == ".wav"
        if not is_wav and info["codec"] == "vorbis" and "ogg" in info["container"]:
            print(f"{p.name:22} {fmt:22} {'':>6} {'':>6}  ok (Ogg Vorbis, nao mexo)")
            continue
        lufs, peak = measure(p)
        if lufs is None:
            print(f"{p.name:22} {fmt:22}  ERRO: nao consegui medir o volume"); failed += 1; continue
        gain = min(args.target_lufs - lufs, args.ceiling_db - peak)
        dst = p.with_suffix(".ogg")
        if is_wav and dst.exists():
            print(f"{p.name:22} {fmt:22} {lufs:6.1f} {peak:6.1f}  ERRO: {dst.name} ja existe (apague um dos dois)"); failed += 1; continue
        action = f"{'WAV' if is_wav else info['codec'].upper()} -> {dst.name} ({gain:+.1f} dB)"
        print(f"{p.name:22} {fmt:22} {lufs:6.1f} {peak:6.1f}  {action}", end="")
        if args.check:
            print("  [PRECISA]"); pending += 1; continue
        try:
            to_vorbis(p, dst, gain)
            l2, p2 = measure(dst)
            print(f"  -> {l2:.1f} LUFS, pico {p2:.1f}")
            if is_wav:
                p.unlink()
                Path(str(p) + ".import").unlink(missing_ok=True)
                changed.append(p.name)
        except RuntimeError as e:
            print(f"\n  ERRO em {p.name}: {e}"); failed += 1
    if changed:
        print("\nATUALIZE scripts/core/Paths.gd: troque a extensao .wav por .ogg para: " + ", ".join(changed))
    if args.check and pending:
        print(f"\n{pending} arquivo(s) precisam de conversao (rode sem --check).")
    sys.exit(1 if failed or pending else 0)


if __name__ == "__main__":
    main()
