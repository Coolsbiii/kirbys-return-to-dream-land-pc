"""Census of an extracted Kirby's Return to Dream Land Deluxe dump.

Writes the pin numbers the port needs -- every ExeFS module's size and SHA-256, the main
program's build ID (the version key the address tables select on), the RomFS file count and
total size -- to a JSON file and prints a markdown summary.

    python scripts/ci/census.py <dump dir> [--json tools/data/kirby-pins.json]

Standard library only.
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

CHUNK = 4 << 20


def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(CHUNK), b''):
            h.update(chunk)
    return h.hexdigest()


def build_id(path):
    """The 20-byte build ID at 0x40 of an NSO0 program, or '' when it is not a program."""
    with open(path, 'rb') as f:
        head = f.read(0x60)
    if len(head) < 0x60 or head[:4] != b'NSO0':
        return ''
    return head[0x40:0x54].hex().upper()


def census(dump):
    dump = Path(dump)
    exefs = dump / 'exefs'
    romfs = dump / 'romfs'
    if not (exefs / 'main').is_file():
        sys.exit(f'{exefs}/main is missing: not an extracted dump')
    mods = []
    for p in sorted(exefs.iterdir()):
        if p.is_file():
            mods.append({'name': p.name, 'size': p.stat().st_size, 'sha256': sha256(p),
                         'build_id': build_id(p) if p.name in ('main', 'sdk', 'subsdk0', 'subsdk1', 'rtld') else ''})
    files = 0
    total = 0
    if romfs.is_dir():
        for p in romfs.rglob('*'):
            if p.is_file():
                files += 1
                total += p.stat().st_size
    main = next((m for m in mods if m['name'] == 'main'), None)
    return {
        'title_id': '01006B601380E000',
        'name': "Kirby's Return to Dream Land Deluxe",
        'main_build_id': main['build_id'] if main else '',
        'exefs': mods,
        'romfs_files': files,
        'romfs_bytes': total,
    }


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument('dump', type=Path)
    ap.add_argument('--json', type=Path)
    args = ap.parse_args()
    c = census(args.dump)
    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(json.dumps(c, indent=2) + '\n', encoding='utf-8')
    print(f"# {c['name']} ({c['title_id']}) census\n")
    print(f"- main build ID: `{c['main_build_id']}`")
    print(f"- romfs: {c['romfs_files']} files, {c['romfs_bytes']} bytes ({c['romfs_bytes'] / 2**30:.2f} GiB)\n")
    print('| exefs module | size | sha256 | build ID |')
    print('|---|---|---|---|')
    for m in c['exefs']:
        print(f"| {m['name']} | {m['size']} | `{m['sha256']}` | `{m['build_id']}` |")
    print('\nPin file: ' + (str(args.json) if args.json else '(not written)'))


if __name__ == '__main__':
    main()
