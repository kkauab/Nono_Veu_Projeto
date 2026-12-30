"""Exporta uma copia isolada e monta instalador + ZIP; nunca altera o jogo fonte."""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
TOOLS = Path(__file__).resolve().parent


def digest(path: Path) -> str:
    result = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(block)
    return result.hexdigest()


def run(command: list[str | Path], log: Path, *, timeout: int = 600, cwd: Path = ROOT,
        allow_retained_resources: bool = False) -> None:
    command = [str(value) for value in command]
    print(f"Executando: {Path(command[0]).name}; log: {log}", flush=True)
    with log.open("w", encoding="utf-8") as stream:
        process = subprocess.run(command, cwd=cwd, stdout=stream,
                                 stderr=subprocess.STDOUT, timeout=timeout)
    content = log.read_text(encoding="utf-8", errors="replace")
    plain = re.sub(r"\x1b\[[0-?]*[ -/]*[@-~]", "", content)
    if allow_retained_resources:
        # Diagnostico conhecido ao encerrar o mundo com --quit-after. O log
        # integral e mantido; erros de carregamento/script continuam fatais.
        plain = re.sub(r"^ERROR: \d+ resources still in use at exit \(run with --verbose for details\)\.$",
                       "", plain, flags=re.M)
        # Texturas em variaveis estaticas liberadas depois do motor grafico, ja
        # na saida. So estas mensagens exatas; qualquer outro ERROR reprova.
        plain = re.sub(r"^ERROR: \d+ RID allocations of type '\w*Texture\w*' were leaked at exit\.$", "", plain, flags=re.M)
        plain = re.sub(r"^ERROR: Texture with GL ID of \d+: leaked \d+ bytes\.$", "", plain, flags=re.M)
        plain = re.sub(r'^ERROR: Parameter "RenderingServer::get_singleton\(\)" is null\.\n\s+at: ~ImageTexture ', "", plain, flags=re.M)
    if process.returncode or re.search(r"(?:SCRIPT ERROR:|Parse Error:|^ERROR:)", plain, re.M):
        raise RuntimeError(f"Etapa falhou ({process.returncode}). Veja {log}\n{content[-5000:]}")


def json_file(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def finish_export(work: Path, release: Path, version: str, engine_version: str, commit: str, dirty: bool, godot: Path) -> None:
    game = release / "O_Nono_Veu"
    logs = work / "logs"
    sources = json.loads((work / "source_manifest.json").read_text(encoding="utf-8"))
    changed = [name for name, old_hash in sources.items()
               if not (ROOT / name).is_file() or digest(ROOT / name) != old_hash]
    if changed:
        raise RuntimeError("Fonte modificada desde a exportacao; gere outra copia: " + ", ".join(changed[:10]))
    for name in ("O_Nono_Veu.exe", "O_Nono_Veu.pck"):
        if not (game / name).is_file() or (game / name).stat().st_size < 1024:
            raise RuntimeError("Exportacao incompleta: " + name)
    shutil.copy2(TOOLS / "LEIA-ME.txt", game / "LEIA-ME.txt")
    legal = game / "LICENCAS"
    legal.mkdir(exist_ok=True)
    for path in (TOOLS / "legal").glob("*.txt"):
        shutil.copy2(path, legal / path.name)
    shutil.copy2(ROOT / "assets/fonts/PixelOperator-LICENSE.txt", legal / "PixelOperator-LICENSE.txt")
    shutil.copy2(ROOT / "assets/fonts/AlegreyaSans-OFL.txt", legal / "AlegreyaSans-OFL.txt")
    (legal / "CREDITOS.txt").write_text(
        "O Nono Veu: projeto de Kaua e Gustavo.\n"
        "Godot Engine: Juan Linietsky, Ariel Manzur e contribuidores; licenca MIT.\n"
        "Dependencias do motor: ver Godot-COPYRIGHT.txt.\n"
        "Alegreya Sans: Juan Pablo del Peral / Huerta Tipografica; SIL Open Font License 1.1.\n"
        "Pixel Operator: Jayvee Enaguas (HarvettFox96); CC0 1.0.\n"
        "Instrumentos das musicas: VCSL e VSCO 2 Community Edition, Versilian Studios; CC0 1.0.\n"
        "Animacoes de base: Quaternius e KayKit (Kay Lousberg); CC0 1.0.\n", encoding="utf-8")
    json_file(game / "VERSAO.json", {
        "game": "O Nono Véu", "version": version, "built_at_utc": work.name,
        "platform": "Windows x86_64", "godot": engine_version,
        "base_commit": commit, "contains_local_changes": dirty,
        "source_manifest_sha256": digest(work / "source_manifest.json"),
        "senu_3d_prototype_included": False,
    })
    # O template release nao permite --path/--script. Testamos o PCK real no
    # editor e, separadamente, iniciamos o runtime sem nenhuma dessas opcoes.
    run([godot, "--headless", "--main-pack", game / "O_Nono_Veu.pck", "--script", TOOLS / "export_smoke.gd",
         "--", "--qa", "--export-manifest=" + str(work / "source_manifest.json")],
        logs / "export_smoke.log", timeout=300, cwd=game)
    if "EXPORT_SMOKE_OK" not in (logs / "export_smoke.log").read_text(encoding="utf-8", errors="replace"):
        raise RuntimeError("O teste do executavel exportado nao confirmou sucesso.")
    run([game / "O_Nono_Veu.exe", "--headless", "--quit-after", "20", "--", "--qa"],
        logs / "release_startup.log", timeout=300, cwd=game, allow_retained_resources=True)
    compiler = Path(os.environ.get("NONO_BUILD_COMPILER", str(ROOT / "build/dependencies/inno/ISCC.exe")))
    run([compiler, "/Qp", "/DGameSource=" + str(game), "/DReleaseOutput=" + str(release),
         "/DGameVersion=" + version,
         "/DGameIcon=" + str(ROOT / "assets/ui/icon_v.ico"), TOOLS / "windows_setup.iss"], logs / "installer_compile.log")
    archive = release / "O_Nono_Veu_Windows_Portatil.zip"
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as package:
        for path in sorted(game.rglob("*")):
            if path.is_file():
                package.write(path, path.relative_to(release).as_posix())
    deliverables = [release / "O_Nono_Veu_Setup.exe", archive]
    (release / "SHA256SUMS.txt").write_text(
        "".join(f"{digest(path)}  {path.name}\n" for path in deliverables), encoding="ascii")
    json_file(work / "build_result.json", {"release": str(release), "game": str(game),
                                          "logs": str(logs), "version": version})
    (ROOT / "build/ULTIMA_ENTREGA.txt").write_text(str(release) + "\n", encoding="utf-8")
    print(f"Entrega pronta: {release}")
    print(f"Logs e origem: {work}")
    for path in deliverables:
        print(f"{path.name}: {path.stat().st_size / 1024 / 1024:.1f} MiB")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", default="0.1.0-demo")
    parser.add_argument("--godot", type=Path)
    parser.add_argument("--compiler", type=Path)
    parser.add_argument("--resume-export", type=Path, help="Concluir uma exportacao existente cuja fonte nao mudou")
    args = parser.parse_args()
    if not re.fullmatch(r"[0-9A-Za-z][0-9A-Za-z._-]{0,63}", args.version):
        raise RuntimeError("Use uma versao curta com letras, numeros, ponto, hifen ou sublinhado.")
    candidates = [args.godot] if args.godot else [
        Path.home() / "Downloads/Godot_v4.7.2-stable_win64_console.exe",
        Path("A:/Ferramentas/godot/Godot_v4.7.2-stable_win64_console.exe"),
    ]
    godot = next((path for path in candidates if path and path.is_file()), None)
    deps = ROOT / "build/dependencies"
    compiler = args.compiler or deps / "inno/ISCC.exe"
    templates = deps / "templates"
    required = [compiler, templates / "version.txt",
                templates / "windows_release_x86_64.exe", templates / "windows_debug_x86_64.exe",
                TOOLS / "legal/Godot-LICENSE.txt", TOOLS / "legal/Godot-COPYRIGHT.txt"]
    if not godot or any(not path.is_file() for path in required):
        missing = [str(path) for path in required if not path.is_file()]
        raise RuntimeError("Ferramentas ausentes. Consulte docs/DISTRIBUICAO_WINDOWS.md. "
                           + ("Godot 4.7.2 nao encontrado. " if not godot else "") + ", ".join(missing))
    engine_version = subprocess.check_output([str(godot), "--version"], text=True).strip()
    if not engine_version.startswith("4.7.2.stable."):
        raise RuntimeError(f"Godot diferente da base do projeto: {engine_version}")
    if (templates / "version.txt").read_text().strip() != "4.7.2.stable":
        raise RuntimeError("Templates de exportacao diferentes do Godot 4.7.2.")
    os.environ["NONO_BUILD_COMPILER"] = str(compiler)
    if args.resume_export:
        work = args.resume_export.resolve(strict=True)
        if not work.is_relative_to((ROOT / "build/windows").resolve()):
            raise RuntimeError("A retomada exige uma pasta de exportacao dentro de build/windows.")
        export_log = (work / "logs/export.log").read_text(encoding="utf-8", errors="replace")
        if "savepack" not in export_log or re.search(r"SCRIPT ERROR:|Parse Error:|^ERROR:", export_log, re.M):
            raise RuntimeError("A exportacao anterior nao esta valida para retomada.")
        state = json.loads((work / "source_state.json").read_text(encoding="utf-8"))
        release = ROOT / "build/releases" / f"{args.version}-{work.name}"
        finish_export(work, release, args.version, engine_version, state["commit"], bool(state["local_changes"]), godot)
        return

    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    work = ROOT / "build/windows" / stamp
    stage = work / "source"
    release = ROOT / "build/releases" / f"{args.version}-{stamp}"
    game = release / "O_Nono_Veu"
    logs = work / "logs"
    for path in (stage, game, logs):
        path.mkdir(parents=True, exist_ok=False)
    # Evita que uma importacao na pasta principal percorra os projetos de exportacao.
    (ROOT / "build/.gdignore").touch()

    original_paths = [ROOT / "project.godot", ROOT / "export_presets.cfg"]
    for directory in ("assets", "scripts", "resources", "scenes"):
        for path in sorted((ROOT / directory).rglob("*")):
            if path.is_file() and not any(part.startswith(".") for part in path.relative_to(ROOT).parts):
                if path.suffix not in (".tmp", ".log", ".pyc"):
                    original_paths.append(path)
    source_hashes = {}
    for original in original_paths:
        relative = original.relative_to(ROOT)
        target = stage / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        before = digest(original)
        shutil.copy2(original, target)
        if digest(original) != before or digest(target) != before:
            raise RuntimeError(f"Arquivo mudou durante a copia: {relative}; execute novamente.")
        source_hashes[relative.as_posix()] = before
    staged_templates = stage / "build/dependencies/templates"
    staged_templates.mkdir(parents=True)
    for name in ("windows_release_x86_64.exe", "windows_debug_x86_64.exe"):
        shutil.copy2(templates / name, staged_templates / name)
    (stage / "build/.gdignore").touch()
    json_file(work / "source_manifest.json", source_hashes)
    try:
        commit = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        status = subprocess.check_output(["git", "status", "--porcelain"], cwd=ROOT, text=True)
    except (OSError, subprocess.CalledProcessError):
        commit, status = "indisponivel", "indisponivel"
    json_file(work / "source_state.json", {"commit": commit, "local_changes": status.splitlines()})

    # Cache e apenas uma aceleracao: o importador ainda valida hashes e reimporta
    # arquivos ausentes/alterados. Nao copiamos preferencias ou plugins do editor.
    imported_cache = ROOT / ".godot/imported"
    if imported_cache.is_dir():
        shutil.copytree(imported_cache, stage / ".godot/imported")

    run([godot, "--headless", "--editor", "--path", stage, "--import", "--quit"], logs / "import.log", timeout=2400)
    run([godot, "--headless", "--path", stage, "--export-release", "Windows Desktop",
         game / "O_Nono_Veu.exe"], logs / "export.log", timeout=1200)
    for name in ("O_Nono_Veu.exe", "O_Nono_Veu.pck"):
        if not (game / name).is_file() or (game / name).stat().st_size < 1024:
            raise RuntimeError(f"Exportacao incompleta: {name}")
    changed = [name for name, old_hash in source_hashes.items()
               if not (ROOT / name).is_file() or digest(ROOT / name) != old_hash]
    if changed:
        raise RuntimeError("A fonte mudou durante a exportacao. A copia foi preservada; "
                           "execute novamente para entregar a versao atual: " + ", ".join(changed[:10]))

    finish_export(work, release, args.version, engine_version, commit, bool(status), godot)


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, subprocess.SubprocessError) as error:
        print(f"ERRO: {error}", file=sys.stderr)
        sys.exit(1)
