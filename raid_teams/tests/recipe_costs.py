"""Compare the bundled costs with SpellReagents hotfixes in a local Forever DBCache.bin."""

import argparse
import re
import struct
from pathlib import Path


def hotfixes(data):
    # Forever 1.60.1 uses hotfix cache version 9. Only changed records are present.
    magic, version, build = struct.unpack_from("<4sII", data)
    if magic != b"XFTH" or version != 9:
        raise ValueError("Unsupported hotfix cache header")
    pos = 44
    records = {}
    while pos < len(data):
        tag, table, size, status = struct.unpack_from("<4s12xI4xII", data, pos)
        pos += 32
        if tag != magic or pos + size > len(data):
            raise ValueError("Invalid or truncated hotfix record")
        if table == 0xAB66C99F and status == 1:  # SpellReagents
            if size != 76:
                raise ValueError("Unsupported SpellReagents format")
            spell, *values = struct.unpack_from("<I8I8H", data, pos)
            items = sorted((i, q) for i, q in zip(values[:8], values[8:]) if i and q)
            if spell in records and records[spell] != items:
                raise ValueError(f"Conflicting reagent records for spell {spell}")
            records[spell] = items
        pos += size
    return build, records


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path, help="Path to the installed client's DBCache.bin")
    build, records = hotfixes(parser.parse_args().cache.read_bytes())
    source = (Path(__file__).resolve().parents[1] / "ForeverRaidTeams" / "Recipes.lua").read_text(encoding="utf-8")
    ids = {name: int(item) for name, item in re.findall(r'\["([^"]+)"\] = \{(\d+), "', source)}
    recipes = re.findall(r'^add\(\d+, (\d+), [^,]+, "([^"]+)", [^,]+, \d+, "([^"]+)"', source, re.M)
    if len(recipes) != source.count("\nadd("):
        raise ValueError("Unrecognized recipe row")
    checked = changed = 0
    for spell, name, materials in recipes:
        live = records.get(int(spell))
        if live is None:
            continue
        checked += 1
        bundled = sorted((ids[item], int(count)) for count, item in
                         (entry.split("x ", 1) for entry in materials.split(", ")))
        if bundled != live:
            changed += 1
            print(f"{spell} {name}  bundled {bundled}  hotfix {live}")
    print(f"Build {build}  {checked}/{len(recipes)} recipes have cached hotfixes  {changed} differences")
    return int(not checked or changed > 0)


if __name__ == "__main__":
    raise SystemExit(main())
