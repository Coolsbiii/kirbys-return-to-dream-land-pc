"""Pack the extracted Kirby dump into stored zips and unpack them again.

The CI play test moves the 6 GiB ExeFS + RomFS between workflow runs as GitHub release assets
(or an artifact) instead of downloading it from archive.org every time. The zips are STORED (no
compression): the game files are already compressed, so deflating them again only costs time.
GitHub caps one release asset at 2 GiB per file, so the dump is split into parts of up to
--part-mb each (default 1800 MiB) that unpack back into the same tree.

    python scripts/ci/zip_dump.py pack-parts C:\\dump C:\\parts --part-mb 1800
    python scripts/ci/zip_dump.py unpack --src C:\\parts\\dump-part-00.zip --dst C:\\dump

Standard library only.
"""
import argparse
import hashlib
import json
import os
import sys
import zipfile
from pathlib import Path

CHUNK = 4 << 20
MAX_NAME = 400
MIN_ROMFS_FILES = 1000  # an extracted Kirby RomFS has thousands of files; fewer means a broken dump


def collect(src):
    src = Path(src)
    files = []
    for top in ('exefs', 'romfs'):
        root = src / top
        if not root.is_dir():
            sys.exit(f'{root} is missing: not an extracted dump folder')
        for p in sorted(root.rglob('*')):
            if p.is_file():
                files.append((p, f'{top}/{p.relative_to(root).as_posix()}'))
    romfs = sum(1 for _, arc in files if arc.startswith('romfs/'))
    if romfs < MIN_ROMFS_FILES:
        sys.exit(f'only {romfs} romfs files under {src}: refusing to pack an incomplete tree')
    return files, romfs


def pack_parts(src, outdir, part_mb, move=False):
    files, romfs = collect(src)
    outdir = Path(outdir)
    outdir.mkdir(parents=True, exist_ok=True)
    for old in outdir.glob('dump-part-*.zip'):
        old.unlink()
    limit = part_mb << 20
    parts = []
    zf = None
    cur_size = 0

    def new_part():
        nonlocal zf, cur_size
        name = outdir / f'dump-part-{len(parts):02d}.zip'
        parts.append({'name': name.name, 'files': 0, 'bytes': 0})
        zf = zipfile.ZipFile(name, 'w', zipfile.ZIP_STORED, allowZip64=True)
        cur_size = 0

    new_part()
    print(f'packing {len(files)} files ({romfs} romfs) into parts of at most {part_mb} MiB under {outdir}', flush=True)
    for i, (p, arc) in enumerate(files, 1):
        sz = p.stat().st_size
        if cur_size and cur_size + sz > limit:
            zf.close()
            new_part()
        zf.write(p, arc)
        if move:
            p.unlink()  # (the runner's disk is the limit: the dump only has to exist once)
        cur_size += sz
        parts[-1]['files'] += 1
        parts[-1]['bytes'] += sz
        if i % 5000 == 0:
            print(f'  {i}/{len(files)} packed, part {len(parts) - 1}', flush=True)
    zf.close()
    manifest = {'files': len(files), 'romfs_files': romfs, 'parts': parts}
    (outdir / 'dump-parts.json').write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
    for part in parts:
        p = outdir / part['name']
        h = hashlib.sha256()
        with open(p, 'rb') as f:
            for chunk in iter(lambda: f.read(CHUNK), b''):
                h.update(chunk)
        print(f'  {part["name"]}: {part["files"]} files, {part["bytes"] / 2**30:.2f} GiB, sha256 {h.hexdigest()}', flush=True)
    print(f'wrote {len(parts)} parts ({sum(p["bytes"] for p in parts) / 2**30:.2f} GiB)', flush=True)


def unpack(srcs, dst, remove=False):
    dst = Path(dst)
    dst.mkdir(parents=True, exist_ok=True)
    total = 0
    for src in srcs:
        src = Path(src)
        with zipfile.ZipFile(src) as zf:
            infos = [i for i in zf.infolist() if not i.is_dir()]
            print(f'unpacking {len(infos)} entries from {src.name} into {dst}', flush=True)
            done = 0
            for info in infos:
                name = info.filename.replace('\\', '/')
                if len(name) > MAX_NAME or name.startswith('/') or '..' in name.split('/'):
                    continue
                if not (name.startswith('exefs/') or name.startswith('romfs/')):
                    continue
                target = dst / name
                if target.is_file() and target.stat().st_size == info.file_size:
                    done += 1
                    continue
                target.parent.mkdir(parents=True, exist_ok=True)
                part = target.with_name(target.name + '.part')
                with zf.open(info) as s, open(part, 'wb') as d:
                    while True:
                        buf = s.read(CHUNK)
                        if not buf:
                            break
                        d.write(buf)
                os.replace(part, target)
                done += 1
                if done % 5000 == 0:
                    print(f'  {done}/{len(infos)} unpacked', flush=True)
            total += done
        if remove:
            src.unlink(missing_ok=True)
            print(f'removed {src.name} after unpacking', flush=True)
    if not (dst / 'exefs' / 'main').is_file():
        sys.exit(f'{dst}/exefs/main is missing: the archive is not the game dump')
    print(f'unpacked {total} files into {dst}', flush=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest='cmd', required=True)
    pp = sub.add_parser('pack-parts')
    pp.add_argument('src', type=Path)
    pp.add_argument('outdir', type=Path)
    pp.add_argument('--part-mb', type=int, default=1800)
    pp.add_argument('--move', action='store_true', help='delete each file once it is in a part (frees disk on the runner)')
    u = sub.add_parser('unpack')
    u.add_argument('--src', type=Path, nargs='+', required=True)
    u.add_argument('--dst', type=Path, required=True)
    u.add_argument('--remove', action='store_true', help='delete each source zip once it is unpacked')
    args = ap.parse_args()
    if args.cmd == 'pack-parts':
        pack_parts(args.src, args.outdir, args.part_mb, args.move)
    else:
        unpack(args.src, args.dst, args.remove)


if __name__ == '__main__':
    main()
