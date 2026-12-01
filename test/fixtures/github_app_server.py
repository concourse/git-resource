"""Local TLS Git/GitHub fixture. All credentials and repositories are test-only."""

import base64
import json
import os
from pathlib import Path
import re
import ssl
import subprocess
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit


root = Path(sys.argv[1])
apps = {"101": "org-a", "202": "org-b", "303": "org-c"}
repositories = {
    "org-a/parent.git": ("x-access-token", "token-101", "app-101"),
    "org-a/same.git": ("x-access-token", "token-101", "app-101"),
    "org-b/child.git": ("x-access-token", "token-202", "app-202"),
    "org-c/nested.git": ("x-access-token", "token-303", "app-303"),
    "org-d/pat.git": ("pat-user", "pat-token", "pat"),
    "org-e/pat-parent.git": ("pat-user", "pat-token", "pat"),
}


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *_):
        pass

    def respond(self, status, body, headers=None):
        self.send_response(status)
        for key, value in (headers or {}).items():
            self.send_header(key, value)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def app_request(self, path):
        try:
            jwt = self.headers.get("Authorization", "").removeprefix("Bearer ")
            payload = jwt.split(".")[1]
            app = json.loads(base64.urlsafe_b64decode(payload + "=" * (-len(payload) % 4)))["iss"]
            version = "2022-11-28" if app == "303" else "2026-03-10"
            if self.headers.get("X-GitHub-Api-Version") != version:
                raise ValueError("version")
            if self.command == "GET" and path == f"/api/v3/orgs/{apps[app]}/installation":
                self.respond(200, json.dumps({"id": int(app)}).encode())
            elif self.command == "POST" and path == f"/api/v3/app/installations/{app}/access_tokens":
                self.respond(201, json.dumps({"token": f"token-{app}"}).encode())
            else:
                raise ValueError("installation")
        except (ValueError, KeyError, IndexError):
            self.respond(403, b'{"message":"fixture rejects App or installation"}')

    def handle_request(self):
        parsed = urlsplit(self.path)
        if parsed.path.startswith("/api/v3/"):
            self.app_request(parsed.path)
            return
        match = re.match(r"^/(.+?\.git)(?:/|$)", parsed.path)
        repository = match.group(1) if match else ""
        if repository not in repositories:
            self.respond(404, b"not found")
            return
        try:
            basic = self.headers.get("Authorization", "").removeprefix("Basic ")
            username, password = base64.b64decode(basic).decode().split(":", 1)
        except (ValueError, UnicodeError):
            username, password = "", ""
        credential = next((label for user, token, label in repositories.values()
                           if (username, password) == (user, token)), "anonymous")
        with (root / "requests").open("a") as log:
            log.write(json.dumps({"repository": repository, "credential": credential}) + "\n")
        if (username, password) != repositories[repository][:2]:
            self.respond(401, b"", {"WWW-Authenticate": 'Basic realm="fixture"'})
            return
        if repository == "org-b/child.git" and (root / "deny-child").exists():
            self.respond(403, b"fixture denies repository access")
            return
        length = int(self.headers.get("Content-Length", "0"))
        env = dict(os.environ, GIT_PROJECT_ROOT=str(root / "bare"), GIT_HTTP_EXPORT_ALL="1",
                   PATH_INFO=parsed.path, QUERY_STRING=parsed.query, REQUEST_METHOD=self.command,
                   CONTENT_TYPE=self.headers.get("Content-Type", ""), CONTENT_LENGTH=str(length),
                   REMOTE_USER=username, HTTP_GIT_PROTOCOL=self.headers.get("Git-Protocol", ""))
        result = subprocess.run(["git", "http-backend"], input=self.rfile.read(length),
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env, check=True)
        header_block, body = re.split(b"\r?\n\r?\n", result.stdout, maxsplit=1)
        headers = {}
        status = 200
        for line in header_block.decode().splitlines():
            key, value = line.split(":", 1)
            if key.lower() == "status":
                status = int(value.strip().split()[0])
            else:
                headers[key] = value.strip()
        self.respond(status, body, headers)

    do_GET = handle_request
    do_POST = handle_request


server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
tls.load_cert_chain(root / "server.crt", root / "server.key")
server.socket = tls.wrap_socket(server.socket, server_side=True)
(root / "port").write_text(str(server.server_address[1]))
server.serve_forever()
