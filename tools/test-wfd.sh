#!/bin/sh
set -eu
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
sh "$ROOT/tools/validate-wfd.sh"
command -v gcc >/dev/null 2>&1 || { echo "missing host tool: gcc" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "missing host tool: python3" >&2; exit 1; }
tmp="$(mktemp -d)"
cleanup() { rm -rf "$tmp"; }
trap cleanup EXIT INT TERM
gcc -DSHEEN_CAST_TEST_LOOPBACK -std=c11 -O2 -Wall -Wextra -Werror -pthread -I"$ROOT/casting/wfd/include" "$ROOT/casting/wfd/wfd-rtsp.c" "$ROOT/casting/wfd/wfd-cli.c" -o "$tmp/wfd"
python3 - "$tmp/wfd" <<'PY'
import socket, subprocess, sys

# Keep the CLI's stdin open until the complete exchange has finished.
server = subprocess.Popen([sys.argv[1]], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
try:
    assert server.stdout.readline().strip() == b'19554', 'RTSP listener failed to start'
    with socket.create_connection(('127.0.0.1',19554), timeout=2) as s:
        def tx(request):
            s.sendall(request.encode())
            reply = b''
            while b'\r\n\r\n' not in reply:
                chunk = s.recv(8192)
                assert chunk, 'EOF before RTSP headers'
                reply += chunk
            head, body = reply.split(b'\r\n\r\n', 1)
            length = int(head.split(b'Content-Length: ')[1].split(b'\r\n')[0])
            while len(body) < length:
                chunk = s.recv(length - len(body))
                assert chunk, 'EOF before RTSP body'
                body += chunk
            return (head + b'\r\n\r\n' + body).decode()
        r=tx('OPTIONS rtsp://127.0.0.1/sheensink RTSP/1.0\r\nCSeq: 1\r\n\r\n'); assert '200 OK' in r and 'SETUP' in r
        r=tx('GET_PARAMETER rtsp://127.0.0.1/sheensink RTSP/1.0\r\ncSeQ: 2\r\n\r\n'); assert '200 OK' in r and 'CSeq: 2' in r and 'wfd_video_formats' in r and 'wfd_client_rtp_ports' in r
        r=tx('SETUP rtsp://127.0.0.1/sheensink RTSP/1.0\r\nCSeq: 3\r\n\r\n'); assert '200 OK' in r and 'server_port=19555' in r
        r=tx('PLAY rtsp://127.0.0.1/sheensink RTSP/1.0\r\nCSeq: 4\r\n\r\n'); assert '200 OK' in r
        r=tx('TEARDOWN rtsp://127.0.0.1/sheensink RTSP/1.0\r\nCSeq: 5\r\n\r\n'); assert '200 OK' in r
finally:
    server.stdin.close()
    try:
        server.wait(timeout=3)
    except subprocess.TimeoutExpired:
        server.kill()
        server.wait()
        raise
assert server.returncode == 0
print('validated WFD RTSP negotiation flow')
PY
echo "Wireless display RTSP tests passed"
