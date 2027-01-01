#!/usr/bin/python3
"""Fetch one explicitly approved map. Never follow server-supplied URLs."""
import hashlib
import os
from pathlib import Path
import re
import sys
from urllib.parse import urlsplit
import urllib.request
import zipfile

LIMIT = 64 << 20


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, *args):
        fp.close()
        raise ValueError("Map redirects are disabled")


def filename(url, digest):
    source = urlsplit(url)
    name = source.path.split("/")[-1]
    if (source.scheme not in ("http", "https") or not source.hostname or source.username is not None
            or not re.fullmatch(r"[A-Za-z0-9_-][A-Za-z0-9_.-]{0,54}\.pk3", name)
            or not re.fullmatch(r"[0-9a-f]{64}", digest)):
        raise ValueError("Expected HTTP(S) map.pk3 URL and SHA-256")
    return name


def fetch(url, digest, output):
    name = filename(url, digest)
    sha = hashlib.sha256()
    with urllib.request.build_opener(NoRedirect).open(url, timeout=15) as response, output.open("xb") as f:
        while chunk := response.read(65536):
            if f.tell() + len(chunk) > LIMIT:
                raise ValueError("Map exceeds 64 MiB")
            sha.update(chunk)
            f.write(chunk)
    if sha.hexdigest() != digest:
        raise ValueError("Map SHA-256 mismatch")
    with zipfile.ZipFile(output) as archive:
        entries = archive.infolist()
        if len(entries) > 8192 or sum(e.file_size for e in entries) > 256 << 20:
            raise ValueError("Map expansion limit exceeded")
        found = False
        for e in entries:
            path = e.filename.lower()
            if (path.startswith("/") or "\\" in path or ".." in path.split("/")
                    or path.endswith((".cfg", ".rc", ".dat", ".pk3", ".so", ".dll", ".exe"))
                    or e.compress_type not in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED)):
                raise ValueError("Unexpected map content")
            found |= path.startswith("maps/") and path.endswith(".bsp") and e.file_size > 0
        if not found or archive.testzip():
            raise ValueError("Missing map or corrupt PK3")
    return name


def catalog(path):
    entries = {}
    names = set()
    for line in path.read_text().splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        digest, url = line.split()
        name = filename(url, digest)
        if len(url) >= 1024 or name.lower() in names or len(entries) >= 512:
            raise ValueError("Long URL, duplicate filename or too many maps")
        names.add(name.lower())
        entries[url] = digest
    return entries


def approved(entries, name):
    for url, digest in entries.items():
        if name == digest + ".pk3":
            return url, digest
    raise ValueError("Unapproved map")


if __name__ == "__main__":
    try:
        if sys.argv[1] == "approve":
            print()
            for url, digest in catalog(Path(sys.argv[2])).items():
                print(url)
                print(digest)
        elif len(sys.argv) == 2:
            path = Path(os.environ["QUARTZ_MAP_CATALOG"])
            url, digest = approved(catalog(path), sys.argv[1])
            output = path.parent / sys.argv[1]
            fetch(url, digest, output)
            sys.stdout.buffer.write(output.read_bytes())
        else:
            print(fetch(sys.argv[1], sys.argv[2].lower(), Path(sys.argv[3])))
    except (OSError, ValueError, RuntimeError, zipfile.BadZipFile) as error:
        sys.exit(str(error))
