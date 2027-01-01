"""Resolve Xonotic's masters and freeze a public IP peer list for one launch."""
import ipaddress
import select
import socket
import sys
import time

MASTERS = [("dpmaster.deathmask.net", 27950), ("dpmaster.tchr.no", 27950),
           ("dpm.dpmaster.org", 27777)]
HEADER = b"\xff" * 4 + b"getserversResponse"
EXT = b"\xff" * 4 + b"getserversExtResponse"


def endpoint(ip, port):
    return f"[{ip}]:{port}" if ip.version == 6 else f"{ip}:{port}"


def public(ip, port):
    return ip.is_global and not ip.is_multicast and not ip.is_reserved and port >= 1024


def servers(packet):
    extended = packet.startswith(EXT)
    if not extended and not packet.startswith(HEADER):
        return
    i = len(EXT if extended else HEADER)
    while i < len(packet):
        if packet[i] == 92:
            size = 4
        elif extended and packet[i] == 47:
            size = 16
        else:
            break
        end = i + 1 + size
        if end + 2 > len(packet):
            break
        ip = ipaddress.ip_address(packet[i+1:end])
        port = int.from_bytes(packet[end:end+2], "big")
        if not port:
            break
        if public(ip, port):
            yield endpoint(ip, port)
        i = end + 2


def discover():
    sockets = {}
    for host, port in MASTERS:
        try:
            addresses = socket.getaddrinfo(host, port, type=socket.SOCK_DGRAM)
        except OSError as error:
            print(host, error, file=sys.stderr)
            continue
        for family, _, _, _, addr in addresses:
            ip = ipaddress.ip_address(addr[0])
            if not public(ip, port) or endpoint(ip, port) in sockets.values():
                continue
            s = None
            try:
                s = socket.socket(family, socket.SOCK_DGRAM)
                s.connect(addr)
                query = (b"getserversExt Xonotic 3 empty full ipv4 ipv6" if ip.version == 6
                         else b"getservers Xonotic 3 empty full")
                s.send(b"\xff" * 4 + query)
                sockets[s] = endpoint(ip, port)
            except OSError as error:
                if s:
                    s.close()
                print(host, error, file=sys.stderr)
    peers = set()
    active = set()
    end = time.monotonic() + 4
    while sockets and time.monotonic() < end:
        for s in select.select(list(sockets), [], [], max(0, end-time.monotonic()))[0]:
            try:
                entries = set(servers(s.recv(65535)))
            except OSError:
                sockets.pop(s)
                s.close()
                continue
            if entries:
                active.add(sockets[s])
                peers.update(entries)
            if len(peers) > 2048:
                sys.exit("Unexpectedly large Xonotic directory")
    for s in sockets:
        s.close()
    if not peers:
        sys.exit("No public IP servers returned by Xonotic masters")
    print(f"{len(peers)} servers from {len(active)} masters", file=sys.stderr)
    print(*sorted(active), *sorted(peers))
    masters = sorted(active, key=lambda a: (not a.startswith("["), a))
    for i in range(3):
        value = masters[i] if i < len(masters) else ""
        print(f'sv_masterextra{i+1} "{value}"')


if __name__ == "__main__":
    discover()
