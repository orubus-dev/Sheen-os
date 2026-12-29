#!/bin/sh
set -eu
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
sh "$ROOT/tools/validate-webrtc.sh"
command -v gcc >/dev/null 2>&1 || { echo "missing host tool: gcc" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "missing host tool: python3" >&2; exit 1; }
tmp="$(mktemp -d)"
cleanup() { rm -rf "$tmp"; }
trap cleanup EXIT INT TERM
gcc -DSHEEN_CAST_TEST_LOOPBACK -std=c11 -O2 -Wall -Wextra -Werror -I"$ROOT/casting/webrtc/include" "$ROOT/casting/webrtc/sdp.c" "$ROOT/casting/webrtc/webrtc-test.c" -o "$tmp/sdp"
"$tmp/sdp" | grep -q "sdp ok"
gcc -DSHEEN_CAST_TEST_LOOPBACK -std=c11 -O2 -Wall -Wextra -Werror -I"$ROOT/casting/webrtc/include" "$ROOT/casting/webrtc/stun-ice.c" "$ROOT/casting/webrtc/ice-cli.c" -o "$tmp/ice"
python3 - "$tmp/ice" <<'PY'
import socket, struct, subprocess, sys

ice = subprocess.Popen([sys.argv[1]], stdout=subprocess.PIPE)
try:
    assert ice.stdout.readline().strip() == b'ready'
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        s.settimeout(2)
        s.connect(('127.0.0.1', 19654))
        host, port = s.getsockname()
        cookie = 0x2112A442
        tid = bytes.fromhex('00112233445566778899aabb')
        s.send(struct.pack('!HHI12s', 0x0001, 0, cookie, tid))
        response = s.recv(2048)
        assert len(response) == 32
        assert struct.unpack('!HHI12s', response[:20]) == (0x0101, 12, cookie, tid)
        kind, size, family, mapped_port, mapped_host = struct.unpack('!HHHHI', response[20:])
        assert (kind, size, family) == (0x0020, 8, 1)
        assert mapped_port ^ (cookie >> 16) == port
        assert struct.pack('!I', mapped_host ^ cookie) == socket.inet_aton(host)
    assert ice.wait(timeout=2) == 0
finally:
    if ice.poll() is None:
        ice.kill()
        ice.wait()
print('validated STUN Binding response')
PY
echo "WebRTC SDP/STUN tests passed"
