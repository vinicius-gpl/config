#!/usr/bin/env python3
"""Converte um inventário Ansible em INI (inventory.ini, hosts.ini) para YAML.

    python configuration/servers/ini2yml.py configuration/servers/hetzner/hosts.ini
    -> grava configuration/servers/hetzner/hosts.yml ao lado (ou o caminho do 2º argumento)

Cobre o formato usado aqui: comentários, [grupo], [grupo:vars], uma linha por host com
`chave=valor` e continuação de linha com `\\`. Os comentários do topo vão para o topo do YAML.
"""
import json
import re
import shlex
import sys
from pathlib import Path

# Valor que o YAML lê igual ao INI sem aspas; o resto vai entre aspas.
PLAIN = re.compile(r"^[A-Za-z0-9_./:@+-]+$")
YAML_SPECIAL = {"yes", "no", "on", "off", "null", "~", "y", "n"}


def scalar(value: str) -> str:
    if value in ("true", "false") or re.fullmatch(r"-?\d+", value):
        return value
    if value and PLAIN.match(value) and value.lower() not in YAML_SPECIAL and not value[0] in "-:@":
        return value
    return json.dumps(value, ensure_ascii=False)


def key(name: str) -> str:
    return name if PLAIN.match(name) and not name[0] in "-:@" else json.dumps(name)


def parse(text: str):
    header, groups, order = [], {}, []
    group, seen_content = "ungrouped", False
    lines = text.splitlines()
    i = 0
    while i < len(lines):
        line = lines[i].rstrip()
        while line.endswith("\\") and i + 1 < len(lines):
            i += 1
            line = line[:-1].rstrip() + " " + lines[i].strip()
        i += 1
        stripped = line.strip()
        if not stripped:
            continue
        if stripped[0] in "#;":
            if not seen_content:
                header.append(stripped.lstrip("#; ").rstrip())
            continue
        seen_content = True
        if stripped.startswith("["):
            group = stripped.strip("[]")
            continue
        name, kind = (group[:-5], "vars") if group.endswith(":vars") else (group, "hosts")
        if name not in groups:
            groups[name] = {"hosts": {}, "vars": {}}
            order.append(name)
        if kind == "vars":
            k, _, v = stripped.partition("=")
            groups[name]["vars"][k.strip()] = v.strip().strip("'\"")
            continue
        parts = shlex.split(stripped, posix=True)
        host_vars = {}
        for part in parts[1:]:
            k, _, v = part.partition("=")
            host_vars[k] = v
        groups[name]["hosts"][parts[0]] = host_vars
    return header, groups, order


def render(header, groups, order) -> str:
    out = [f"# {h}" if h else "#" for h in header]
    out.append("all:")
    out.append("  children:")
    for name in order:
        g = groups[name]
        out.append(f"    {key(name)}:")
        if g["hosts"]:
            out.append("      hosts:")
            for host, host_vars in g["hosts"].items():
                out.append(f"        {key(host)}:" + ("" if host_vars else " {}"))
                for k, v in host_vars.items():
                    out.append(f"          {key(k)}: {scalar(v)}")
        if g["vars"]:
            out.append("      vars:")
            for k, v in g["vars"].items():
                out.append(f"        {key(k)}: {scalar(v)}")
    return "\n".join(out) + "\n"


def main() -> int:
    if len(sys.argv) not in (2, 3):
        print(__doc__.strip(), file=sys.stderr)
        return 2
    src = Path(sys.argv[1])
    dest = Path(sys.argv[2]) if len(sys.argv) == 3 else src.with_suffix(".yml")
    dest.write_text(render(*parse(src.read_text(encoding="utf-8"))), encoding="utf-8", newline="\n")
    print(f"{src} -> {dest}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
