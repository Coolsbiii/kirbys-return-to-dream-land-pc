"""Download a file over HTTP in parallel byte ranges.

archive.org hands out a few hundred KB/s per connection, so a 5 GB archive over one
connection takes hours. This opens --threads range requests at once (archive.org answers
206 for them) and writes each piece straight into the file at its offset.

    python scripts/ci/dl.py <url> <out file> [--threads 8]

Standard library only. Exits non-zero when the file doesn't come out the expected size.
"""
import argparse
import os
import sys
import threading
import time
import urllib.request

CHUNK = 1 << 20
MIN_PIECE = 8 << 20


def content_length(url):
    req = urllib.request.Request(url, method='HEAD', headers={'User-Agent': 'kirby-rtdl-ci/1'})
    with urllib.request.urlopen(req, timeout=60) as r:
        n = r.headers.get('Content-Length')
        if not n:
            sys.exit(f'{url}: no Content-Length')
        return int(n)


def fetch_piece(url, fd, start, end, done, lock):
    pos = start
    fails = 0
    while pos <= end:
        try:
            req = urllib.request.Request(url, headers={'Range': f'bytes={pos}-{end}', 'User-Agent': 'kirby-rtdl-ci/1'})
            with urllib.request.urlopen(req, timeout=180) as r:
                if r.status != 206:
                    raise RuntimeError(f'range ignored (HTTP {r.status})')
                while pos <= end:
                    buf = r.read(CHUNK)
                    if not buf:
                        break
                    os.pwrite(fd, buf, pos)
                    pos += len(buf)
                    with lock:
                        done[0] += len(buf)
            fails = 0
        except Exception as e:  # noqa: BLE001 - any network error just retries this piece
            fails += 1
            if fails > 12:
                raise
            print(f'  retry {fails}: {e}', flush=True)
            time.sleep(5)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument('url')
    ap.add_argument('out')
    ap.add_argument('--threads', type=int, default=8)
    ap.add_argument('--pieces', type=int, default=0, help='how many ranges (default: threads)')
    args = ap.parse_args()

    total = content_length(args.url)
    n = args.pieces or args.threads
    print(f'{total} bytes in {n} ranges -> {args.out}', flush=True)

    fd = os.open(args.out, os.O_RDWR | os.O_CREAT | os.O_TRUNC, 0o644)
    os.ftruncate(fd, total)
    piece = max(MIN_PIECE, (total + n - 1) // n)
    done = [0]
    lock = threading.Lock()
    errors = []

    def run(start):
        end = min(start + piece - 1, total - 1)
        try:
            fetch_piece(args.url, fd, start, end, done, lock)
        except Exception as e:  # noqa: BLE001
            errors.append(e)

    threads = []
    for start in range(0, total, piece):
        t = threading.Thread(target=run, args=(start,))
        t.start()
        threads.append(t)
        while sum(1 for x in threads if x.is_alive()) >= args.threads:
            time.sleep(0.5)
            report(done, total)
    for t in threads:
        t.join()
    report(done, total, final=True)
    os.close(fd)
    if errors:
        sys.exit(f'download failed: {errors[0]}')
    if os.path.getsize(args.out) != total:
        sys.exit(f'{args.out}: size {os.path.getsize(args.out)} != {total}')


_t0 = time.time()


def report(done, total, final=False):
    if not final and time.time() - _t0 < 60:
        return
    el = time.time() - _t0
    mb = done[0] / 2**20
    print(f'  {mb:.0f}/{total / 2**20:.0f} MiB ({done[0] / 2**20 / max(el, 1):.2f} MiB/s)', flush=True)
    if not final:
        globals()['_t0'] = time.time()


if __name__ == '__main__':
    main()
