"""Exercise mixed master records and HTTP map policy on loopback."""
import hashlib
from http.server import BaseHTTPRequestHandler, HTTPServer
import io
import ipaddress
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Thread
import unittest
import zipfile

from map import catalog, fetch, approved
from masters import EXT, HEADER, servers


def record(address):
    ip = ipaddress.ip_address(address)
    return (b"/" if ip.version == 6 else b"\\") + ip.packed + (26000).to_bytes(2, "big")


class MapServer(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/move.pk3":
            self.send_response(302)
            self.send_header("Location", "/test.pk3")
            self.end_headers()
            return
        self.send_response(200)
        self.end_headers()
        self.wfile.write(self.server.data)


class Network(unittest.TestCase):
    def test_masters(self):
        v4, v6 = record("8.8.8.8"), record("2606:4700:4700::1111")
        self.assertEqual(list(servers(HEADER + v4)), ["8.8.8.8:26000"])
        packet = EXT + record("::1") + v6 + record("10.0.0.1") + v4 + v6[:-1]
        self.assertEqual(list(servers(packet)), ["[2606:4700:4700::1111]:26000", "8.8.8.8:26000"])
        self.assertFalse(list(servers(HEADER + v6)))

    def test_approval(self):
        with TemporaryDirectory() as temp:
            path = Path(temp, "catalog")
            url = "https://example.org/a.pk3"
            path.write_text("a"*64 + " " + url)
            entries = catalog(path)
            self.assertEqual(approved(entries, "a"*64 + ".pk3"), (url, "a"*64))
            with self.assertRaises(ValueError):
                approved(entries, "b"*64 + ".pk3")
            path.write_text(("a"*64 + " " + url + "\n")*2)
            with self.assertRaises(ValueError):
                catalog(path)

    def test_map(self):
        with HTTPServer(("127.0.0.1", 0), MapServer) as server, TemporaryDirectory() as temp:
            Thread(target=server.serve_forever, daemon=True).start()
            url = f"http://127.0.0.1:{server.server_port}/"
            try:
                for i, extra in enumerate(["textures/test.png", "../escape", "autoexec.cfg", "csprogs.dat"]):
                    data = io.BytesIO()
                    with zipfile.ZipFile(data, "w") as z:
                        z.writestr("maps/test.bsp", b"fixture")
                        z.writestr(extra, b"fixture")
                    server.data = data.getvalue()
                    digest = hashlib.sha256(server.data).hexdigest()
                    out = Path(temp, str(i))
                    if i:
                        with self.assertRaises(ValueError):
                            fetch(url + "test.pk3", digest, out)
                        continue
                    self.assertEqual(fetch(url + "test.pk3", digest, out), "test.pk3")
                    self.assertEqual(out.read_bytes(), server.data)
                    with self.assertRaises(ValueError):
                        fetch(url + "test.pk3", "0" * 64, Path(temp, "bad"))
                    with self.assertRaisesRegex(ValueError, "redirects"):
                        fetch(url + "move.pk3", digest, Path(temp, "redirect"))
            finally:
                server.shutdown()


if __name__ == "__main__":
    unittest.main()
