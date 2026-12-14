#!/usr/bin/env python3
"""Local HTTP -> Onyx RPC forwarder. gnokey's Go transport ignores the VM
egress-proxy env vars and its direct TLS is broken by the proxy, while
Python urllib (proxy-aware) reaches the RPC fine. gnokey talks plain HTTP
to 127.0.0.1:26657; this forwards each JSON-RPC POST upstream."""
import os, ssl, sys, urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

UPSTREAM = os.environ.get("GNOLAND_RPC", "https://rpc.onyx.testnets.gno.land:443")
ctx = ssl.create_default_context(cafile="/tmp/ca-bundle.pem")

class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def _fwd(self, body):
        req = urllib.request.Request(UPSTREAM + self.path, data=body or None,
            headers={"Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=30, context=ctx) as r:
                data, code = r.read(), r.status
        except urllib.error.HTTPError as e:
            data, code = e.read(), e.code
        except Exception as e:
            data, code = ('{"error":"forwarder: %s"}' % e).encode(), 502
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)
    def do_POST(self):
        self._fwd(self.rfile.read(int(self.headers.get("Content-Length", 0))))
    def do_GET(self):
        self._fwd(None)

if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 26657
    print(f"forwarding 127.0.0.1:{port} -> {UPSTREAM}", flush=True)
    ThreadingHTTPServer(("127.0.0.1", port), H).serve_forever()
