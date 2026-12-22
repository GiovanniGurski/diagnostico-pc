#!/usr/bin/env python3
"""Valida os artefatos de uma sessao de diagnostico.

Uso:  python -I valida-relatorio.py <pasta-da-sessao | arquivo.md> [...]

Checa:
  * diagnostico-final.md: secoes obrigatorias, nivel de confianca valido, tabela de evidencias,
    coerencia de confianca "alta" com evidencias suficientes
  * hipoteses.md: >= 3 hipoteses (### H<n>) cada uma com confianca, uma de software/configuracao
  * identificadores vazados em QUALQUER .md/.json/.txt da pasta: MAC, GUID, IPv4, e-mail, serial,
    nome do computador/usuario desta maquina, caminho C:\\Users\\<nome>
Saida: lista de FALHAS/AVISOS; codigo de saida 1 se houver falha, 0 caso contrario.
So usa a biblioteca padrao.
"""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

SECOES_FINAL = [
    "Resumo",
    "Conclusão",
    "Confiança",
    "Evidências",
    "Hipóteses descartadas",
    "Próximos passos",
    "O que o software não consegue provar",
    "Limitações",
]
SECOES_AVISO = ["Para levar à assistência técnica"]
NIVEIS = ("alta", "média", "media", "baixa", "inconclusiva")

RX_MAC = re.compile(r"(?i)\b[0-9a-f]{2}([:-])[0-9a-f]{2}(?:\1[0-9a-f]{2}){4}\b")
RX_GUID = re.compile(r"(?i)\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b")
RX_IPV4 = re.compile(r"(?<![\d.])(?:(?:25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(?:25[0-5]|2[0-4]\d|1?\d?\d)(?![\d.])")
RX_EMAIL = re.compile(r"\b[\w.+-]+@[\w-]+\.[\w.-]+\b")
RX_SERIAL = re.compile(r"(?i)\b(?:serial(?:\s*(?:number|no\.?|n[uú]mero|nº))?|s/n)\s*[:=#]\s*(?!<|\*|x{3,}|n/?a\b|nao\b|não\b)[A-Za-z0-9\-]{6,}")
RX_USERPATH = re.compile(r"(?i)[A-Z]:\\{1,2}Users\\{1,2}(?!<USER>|Public\b|Default\b|All Users\b)[^\\\s\"'<>|]+")
SEM_SENTIDO = {"user", "admin", "administrator", "owner", "pc", "desktop", "root", "default"}


def identidades_locais() -> list[str]:
    nomes = []
    for var in ("COMPUTERNAME", "USERNAME", "USER", "HOSTNAME", "LOGNAME"):
        v = os.environ.get(var, "").strip()
        if len(v) >= 3 and v.lower() not in SEM_SENTIDO and v not in nomes:
            nomes.append(v)
    return nomes


def secoes(texto: str) -> dict[str, str]:
    """Mapa titulo(##) -> corpo."""
    partes = re.split(r"(?m)^##\s+(.+?)\s*$", texto)
    out: dict[str, str] = {}
    for i in range(1, len(partes), 2):
        out[partes[i].strip()] = partes[i + 1]
    return out


def tem_secao(mapa: dict[str, str], nome: str) -> str | None:
    n = nome.lower()
    for k, v in mapa.items():
        if k.lower().startswith(n):
            return v
    return None


def corpo_nao_vazio(corpo: str) -> bool:
    limpo = re.sub(r"<[^>\n]*>", "", corpo)          # remove placeholders <...>
    limpo = re.sub(r"[|\-\s:*_`>]+", "", limpo)      # remove marcacao/tabela vazia
    return len(limpo) >= 5


def checar_final(path: Path, falhas: list[str], avisos: list[str]) -> None:
    texto = path.read_text(encoding="utf-8", errors="replace")
    mapa = secoes(texto)
    for s in SECOES_FINAL:
        corpo = tem_secao(mapa, s)
        if corpo is None:
            falhas.append(f"{path.name}: secao obrigatoria ausente: '## {s}'")
        elif not corpo_nao_vazio(corpo):
            falhas.append(f"{path.name}: secao '## {s}' esta vazia ou so com placeholder")
    for s in SECOES_AVISO:
        if tem_secao(mapa, s) is None:
            avisos.append(f"{path.name}: secao recomendada ausente: '## {s}'")

    conf = tem_secao(mapa, "Confiança") or ""
    achados = [n for n in NIVEIS if re.search(rf"(?i)\b{n}\b", conf)]
    if not achados:
        falhas.append(f"{path.name}: '## Confiança' nao declara nivel ({'/'.join(NIVEIS[:2] + NIVEIS[3:])})")
    elif len(set(a.replace('media', 'média') for a in achados)) > 1:
        # mais de um nivel citado na linha principal costuma ser texto explicativo; so avisa
        primeira = conf.strip().splitlines()[0] if conf.strip() else ""
        n1 = [n for n in NIVEIS if re.search(rf"(?i)\*\*\s*{n}\s*\*\*", primeira)]
        if len(n1) != 1:
            avisos.append(f"{path.name}: '## Confiança' cita mais de um nivel; destaque um em **negrito** na primeira linha")

    evid = tem_secao(mapa, "Evidências") or ""
    linhas_tabela = [l for l in evid.splitlines() if l.strip().startswith("|") and not re.match(r"^\s*\|[\s:\-|]+\|\s*$", l)]
    dados = max(0, len(linhas_tabela) - 1)            # menos o cabecalho
    if dados == 0:
        falhas.append(f"{path.name}: tabela de '## Evidências' sem linhas")
    elif re.search(r"(?i)\balta\b", conf) and dados < 3:
        avisos.append(f"{path.name}: confianca ALTA com apenas {dados} evidencia(s); alta exige evidencia convergente")

    prox = tem_secao(mapa, "Próximos passos") or ""
    if re.search(r"(?i)inconclusiva", conf) and not re.search(r"(?m)^\s*(?:\d+[.)]|[-*])\s+\S", prox):
        falhas.append(f"{path.name}: conclusao inconclusiva exige proximo passo concreto em '## Próximos passos'")


def checar_hipoteses(path: Path, falhas: list[str], avisos: list[str]) -> None:
    texto = path.read_text(encoding="utf-8", errors="replace")
    hip = re.findall(r"(?m)^###\s+H\d+\b.*$", texto)
    if len(hip) < 3:
        falhas.append(f"{path.name}: precisa de pelo menos 3 hipoteses (### H1, H2, H3...), achei {len(hip)}")
    for h in hip:
        if not re.search(r"(?i)confian[cç]a\s*:\s*(alta|m[eé]dia|baixa)", h):
            falhas.append(f"{path.name}: hipotese sem confianca no titulo: {h.strip()[:70]}")
    if hip and not re.search(r"(?i)software|driver|configura[cç][aã]o|bios|xmp|atualiza[cç][aã]o|overclock|sistema operacional", "\n".join(hip)):
        avisos.append(f"{path.name}: nenhuma hipotese de software/configuracao nos titulos; confira se foi considerada")
    if not re.search(r"(?i)teste mais barato", texto):
        avisos.append(f"{path.name}: nao ha 'Teste mais barato' por hipotese")


def checar_vazamentos(path: Path, locais: list[str], falhas: list[str]) -> None:
    try:
        texto = path.read_text(encoding="utf-8", errors="replace")
    except OSError as e:  # pragma: no cover
        falhas.append(f"{path.name}: nao consegui ler ({e})")
        return
    for rotulo, rx in (("MAC", RX_MAC), ("GUID", RX_GUID), ("IPv4", RX_IPV4), ("e-mail", RX_EMAIL), ("serial", RX_SERIAL), ("caminho de usuario", RX_USERPATH)):
        for m in rx.finditer(texto):
            falhas.append(f"{path.name}: possivel {rotulo} nao mascarado: '{m.group(0)[:40]}'")
            break  # um por tipo basta
    for nome in locais:
        if re.search(rf"(?i)(?<![A-Za-z0-9]){re.escape(nome)}(?![A-Za-z0-9])", texto):
            falhas.append(f"{path.name}: contem nome desta maquina/usuario ('{nome[:2]}***')")


def main(argv: list[str]) -> int:
    try:  # console do Windows costuma ser cp1252; evita erro/saida truncada com acentos
        sys.stdout.reconfigure(encoding="utf-8")
    except (AttributeError, OSError):
        pass
    if not argv:
        print(__doc__)
        return 2
    falhas: list[str] = []
    avisos: list[str] = []
    arquivos: list[Path] = []
    for a in argv:
        p = Path(a)
        if p.is_dir():
            arquivos += sorted(x for x in p.rglob("*") if x.is_file() and x.suffix.lower() in {".md", ".json", ".txt"})
        elif p.is_file():
            arquivos.append(p)
        else:
            print(f"nao encontrado: {a}")
            return 2
    if not arquivos:
        print("nenhum arquivo .md/.json/.txt encontrado")
        return 2

    locais = identidades_locais()
    for f in arquivos:
        if f.name == "diagnostico-final.md":
            checar_final(f, falhas, avisos)
        elif f.name == "hipoteses.md":
            checar_hipoteses(f, falhas, avisos)
        checar_vazamentos(f, locais, falhas)

    nomes = {f.name for f in arquivos}
    if any(a for a in argv if Path(a).is_dir()) and "diagnostico-final.md" not in nomes:
        avisos.append("diagnostico-final.md ainda nao existe na pasta (ok se a sessao nao terminou)")

    print(f"Arquivos verificados: {len(arquivos)}")
    for a in avisos:
        print(f"AVISO  {a}")
    for f in falhas:
        print(f"FALHA  {f}")
    print("RESULTADO: " + ("FALHOU" if falhas else "OK"))
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
