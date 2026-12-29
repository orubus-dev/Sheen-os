#!/bin/sh
set -eu
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
sh "$ROOT/tools/validate-media-cast.sh"
command -v gcc >/dev/null 2>&1 || { echo "missing host tool: gcc" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "missing host tool: python3" >&2; exit 1; }
tmp="$(mktemp -d)"
cleanup() { kill "${http_pid:-}" 2>/dev/null || true; wait "${http_pid:-}" 2>/dev/null || true; rm -rf "$tmp"; }
trap cleanup EXIT INT TERM
gcc -std=c11 -O2 -Wall -Wextra -Werror -I"$ROOT/casting/protocols/include" "$ROOT/casting/protocols/upnp-media.c" "$ROOT/casting/protocols/media-cast-cli.c" -o "$tmp/cast"
cat > "$tmp/server.py" <<'PY'
from http.server import BaseHTTPRequestHandler,HTTPServer
from xml.etree import ElementTree
import sys
calls=[]
class H(BaseHTTPRequestHandler):
    def do_GET(self):
        xml='''<?xml version="1.0"?><root><device><serviceList><service><controlURL>/wrong</controlURL></service><service><serviceType>urn:schemas-upnp-org:service:AVTransport:1</serviceType><controlURL>/upnp/control</controlURL></service><service><controlURL>/also-wrong</controlURL></service></serviceList></device></root>'''.encode()
        self.send_response(200);self.send_header('Content-Length',str(len(xml)));self.end_headers();self.wfile.write(xml)
    def do_POST(self):
        n=int(self.headers.get('Content-Length','0'));body=self.rfile.read(n);calls.append((self.headers.get('SOAPAction',''),body))
        assert self.path == '/upnp/control'
        action = 'SetAVTransportURI' if len(calls) == 1 else 'Play'
        assert calls[-1][0].endswith('#' + action + '"')
        payload = ElementTree.fromstring(body).find('.//{*}' + action)
        assert payload is not None and payload.findtext('InstanceID') == '0'
        if action == 'SetAVTransportURI':
            assert payload.findtext('CurrentURI') == 'http://media.example/live.ts?id=1&lang=en'
        else:
            assert payload.findtext('Speed') == '1'
        self.send_response(200);resp=b'<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body/></s:Envelope>';self.send_header('Content-Length',str(len(resp)));self.end_headers();self.wfile.write(resp)
    def log_message(self,*a):pass
server = HTTPServer(('127.0.0.1', 0), H)
with open(sys.argv[1], 'w') as ready:
    print(server.server_port, file=ready)
server.serve_forever()
PY
python3 "$tmp/server.py" "$tmp/port" & http_pid=$!
i=0
while [ ! -s "$tmp/port" ]; do
    kill -0 "$http_pid"
    i=$((i+1))
    [ "$i" -lt 100 ] || exit 1
    sleep 0.05
done
port="$(cat "$tmp/port")"
"$tmp/cast" "http://127.0.0.1:$port/device.xml" "http://media.example/live.ts?id=1&lang=en" > "$tmp/result.json"
python3 - "$tmp/result.json" <<'PY'
import json,sys
x=json.load(open(sys.argv[1],encoding='utf-8')); assert x['state']=='playing' and x['control_url'].endswith('/upnp/control')
print('validated UPnP AVTransport SetAVTransportURI + Play flow')
PY
echo "Media casting tests passed"
