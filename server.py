import http.server
import os
import socketserver

PORT = int(os.environ.get("PORT", "8080"))
HOST = "0.0.0.0" if os.environ.get("K_SERVICE") else "127.0.0.1"
WEB_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "build", "web")


class SpaHandler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=WEB_DIR, **kwargs)

    def end_headers(self):
        self.send_header("Cache-Control", "no-cache, no-store, must-revalidate")
        self.send_header("Pragma", "no-cache")
        self.send_header("Expires", "0")
        super().end_headers()

    def _rewrite_path(self):
        clean = self.path.split("?", 1)[0].rstrip("/")
        if clean == "/download":
            self.path = "/download.html"
            return
        if clean == "/privacy":
            self.path = "/privacy.html"
            return
        rel = clean.lstrip("/")
        full_path = os.path.join(WEB_DIR, rel)
        if rel and not os.path.exists(full_path):
            self.path = "/index.html"

    def do_HEAD(self):
        self._rewrite_path()
        return super().do_HEAD()

    def do_GET(self):
        self._rewrite_path()
        return super().do_GET()


if __name__ == "__main__":
    with socketserver.TCPServer((HOST, PORT), SpaHandler) as httpd:
        print(f"Serving MediCare Web at http://{HOST}:{PORT}")
        httpd.serve_forever()
