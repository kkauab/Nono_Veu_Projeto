"""Ensaios do instalador e do ZIP, em pastas novas dentro de build/qa/."""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import re
import shutil
import sys
import zipfile

sys.dont_write_bytecode = True
from build_windows import ROOT, TOOLS, digest, json_file, run


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("release", type=Path)
    parser.add_argument("work", type=Path)
    parser.add_argument("--resume-trial", type=Path)
    args = parser.parse_args()
    release = args.release.resolve(strict=True)
    work = args.work.resolve(strict=True)
    expected = {}
    for line in (release / "SHA256SUMS.txt").read_text(encoding="ascii").splitlines():
        value, name = line.split("  ", 1)
        if Path(name).name != name or digest(release / name) != value:
            raise RuntimeError("Checksum da entrega nao confere: " + name)
        expected[name] = value
    if set(expected) != {"O_Nono_Veu_Setup.exe", "O_Nono_Veu_Windows_Portatil.zip"}:
        raise RuntimeError("Lista de arquivos da entrega incompleta")
    qa_root = (ROOT / "build/qa").resolve()
    if args.resume_trial:
        trial = args.resume_trial.resolve(strict=True)
        if not trial.is_relative_to(qa_root) or not trial.name.startswith("distribution_"):
            raise RuntimeError("A retomada exige a pasta exclusiva deste ensaio em build/qa/.")
    else:
        trial = qa_root / datetime.now(timezone.utc).strftime("distribution_%Y%m%dT%H%M%S%fZ")
        trial.mkdir(parents=True, exist_ok=False)
    installed = trial / "Instalação de teste"
    extracted = trial / "ZIP extraído"
    captures = trial / "capturas"
    captures.mkdir(exist_ok=True)
    installer = release / "O_Nono_Veu_Setup.exe"
    if not args.resume_trial:
        run([installer, "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/NOICONS",
             "/TASKS=", "/QA=1", "/DIR=" + str(installed),
             "/LOG=" + str(trial / "installation.log")], trial / "setup_stdout.log", timeout=180)
    baseline = release / "O_Nono_Veu"
    file_count = 0
    for original in baseline.rglob("*"):
        if original.is_file():
            target = installed / original.relative_to(baseline)
            if not target.is_file() or digest(target) != digest(original):
                raise RuntimeError("Instalador alterou/omitiu: " + str(original.relative_to(baseline)))
            file_count += 1
    for label in ("menu", "cais"):
        capture_log = trial / ("installed_" + label + ".log")
        if not args.resume_trial:
            run([installed / "O_Nono_Veu.exe", "--", "--qa", "--capture-" + label],
                capture_log, timeout=300, cwd=installed, allow_retained_resources=True)
        if "CAPTURE_SAVED" not in capture_log.read_text(encoding="utf-8", errors="replace"):
            raise RuntimeError("Execucao grafica sem confirmacao: " + label)
        rendered = installed / "qa" / ("porto_demo-" + label + ".png")
        if not rendered.is_file():
            raise RuntimeError("Captura nao produzida: " + label)
        shutil.copy2(rendered, captures / (label + ".png"))
    extracted.mkdir(exist_ok=True)
    with zipfile.ZipFile(release / "O_Nono_Veu_Windows_Portatil.zip") as package:
        bad = package.testzip()
        if bad:
            raise RuntimeError("ZIP corrompido: " + bad)
        for item in package.infolist():
            if not (extracted / item.filename).resolve().is_relative_to(extracted.resolve()):
                raise RuntimeError("Caminho externo no ZIP")
        if not args.resume_trial:
            package.extractall(extracted)
    for original in baseline.rglob("*"):
        if original.is_file() and digest(extracted / "O_Nono_Veu" / original.relative_to(baseline)) != digest(original):
            raise RuntimeError("Arquivo divergente no ZIP: " + str(original))
    portable = extracted / "O_Nono_Veu"
    run([portable / "O_Nono_Veu.exe", "--headless", "--quit-after", "20", "--", "--qa"],
        trial / "portable.log", timeout=300, cwd=portable, allow_retained_resources=True)
    # Desinstalar somente a pasta criada neste ensaio, nunca uma instalacao real.
    resolved_install = installed.resolve(strict=True)
    if not resolved_install.is_relative_to(qa_root) or resolved_install == qa_root:
        raise RuntimeError("Pasta de desinstalacao fora do destino de QA")
    unrelated = installed / "arquivo_do_jogador.txt"
    unrelated.write_text("Preservar arquivo alheio ao instalador.\n", encoding="utf-8")
    run([installed / "unins000.exe", "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART",
         "/LOG=" + str(trial / "uninstallation.log")], trial / "uninstall_stdout.log", timeout=180)
    if (installed / "O_Nono_Veu.exe").exists() or not unrelated.is_file():
        raise RuntimeError("A desinstalacao nao removeu o jogo ou apagou arquivo alheio")
    warnings = sorted({line for log in trial.glob("*.log")
                       for line in log.read_text(encoding="utf-8", errors="replace").splitlines()
                       if "resources still in use at exit" in line or "ObjectDB instances were leaked" in line
                       or "leaked at exit" in line or re.search(r"GL ID of \d+: leaked", line)
                       or "RenderingServer::get_singleton()" in line})
    report = {"result": "OK", "warnings": warnings, "installer_files_verified": file_count,
              "zip_crc_and_hashes": "OK", "installed_runtime": "OK", "portable_runtime": "OK",
              "uninstall_preserves_unrelated_file": True, "real_progress_used": False,
              "captures": str(captures), "logs": str(trial),
              "limitations": ["Nao testado em outro computador", "Avaliacao humana de audio/partida pendente"]}
    json_file(trial / "verification.json", report)
    shutil.copy2(trial / "verification.json", release / "VERIFICACAO.json")
    print(json.dumps(report, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(f"ERRO: {error}", file=sys.stderr)
        sys.exit(1)
