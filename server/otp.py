#!/usr/bin/env python3
"""Receives login codes from gramsrv on localhost and writes them to /root/codes.txt."""
import hashlib, hmac, json, os, time
from http.server import BaseHTTPRequestHandler, HTTPServer

SECRET = os.environ["OTP_SECRET"].encode()
OUT = os.environ.get("OTP_FILE", "/root/codes.txt")
PORT = int(os.environ.get("OTP_PORT", "9009"))


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        body = self.rfile.read(min(int(self.headers.get("Content-Length", 0)), 65536))
        stamp = self.headers.get("X-Telesrv-Timestamp", "")
        want = "sha256=" + hmac.new(SECRET, stamp.encode() + b"." + body, hashlib.sha256).hexdigest()
        if not hmac.compare_digest(want, self.headers.get("X-Telesrv-Signature", "")):
            return self.send_error(401)
        data = json.loads(body)
        line = f"{time.strftime('%H:%M:%S')}  {data.get('recipient')}  code: {data.get('code')}\n"
        with open(os.open(OUT, os.O_WRONLY | os.O_APPEND | os.O_CREAT, 0o600), "a") as f:
            f.write(line)
        self.send_response(204)
        self.end_headers()

    def log_message(self, *args):
        pass


HTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
