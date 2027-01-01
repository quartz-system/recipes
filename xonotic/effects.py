"""Build a PCM overlay from the verified local 0.8.6 audio. Keep originals."""
from pathlib import Path
from subprocess import run
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZipInfo
import sys
import stat

data = Path(sys.argv[1])
with TemporaryDirectory(dir=data) as tmp, ZipFile(data / "zz-quartz-effects.pk3", "x") as overlay:
    wav = Path(tmp) / "effect.wav"
    for pack in sorted(data.glob("xonotic-*-*.pk3")):
        rate = ["-ar", "22050"] if pack.name.endswith("-music.pk3") else []
        with ZipFile(pack) as source:
            for name in sorted(source.namelist()):
                if not name.startswith("sound/") or not name.endswith(".ogg"):
                    continue
                # DarkPlaces follows the original PK3 symlinks. Mirror them for WAV.
                info = source.getinfo(name)
                if stat.S_ISLNK(info.external_attr >> 16):
                    alias = ZipInfo(name[:-3] + "wav")
                    alias.external_attr = info.external_attr
                    overlay.writestr(alias, source.read(name)[:-3] + b"wav")
                    continue
                run(["ffmpeg", "-loglevel", "error", "-y", "-f", "ogg", "-i", "pipe:0",
                     "-map_metadata", "-1", "-bitexact", *rate, "-c:a", "pcm_s16le", str(wav)],
                    input=source.read(name), check=True)
                overlay.writestr(ZipInfo(name[:-3] + "wav"), wav.read_bytes())
