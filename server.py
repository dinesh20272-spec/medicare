import http.server
import os
import socketserver

PORT = int(os.environ.get("PORT", "8080"))
HOST = "0.0.0.0" if os.environ.get("K_SERVICE") else "127.0.0.1"
WEB_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "build", "web")

CANONICAL_REDIRECTS = {
    "/download": "/download.html",
    "/features": "/features.html",
    "/how-it-works": "/how-it-works.html",
    "/about": "/about.html",
    "/privacy": "/privacy.html",
    "/terms": "/terms.html",
    "/contact": "/contact.html",
}


class ThreadingHTTPServer(socketserver.ThreadingMixIn, socketserver.TCPServer):
    allow_reuse_address = True
    daemon_threads = True


class SpaHandler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".xml": "application/xml; charset=utf-8",
        ".txt": "text/plain; charset=utf-8",
        ".css": "text/css; charset=utf-8",
        ".js": "application/javascript; charset=utf-8",
    }

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=WEB_DIR, **kwargs)

    def end_headers(self):
        clean = self.path.split("?", 1)[0]
        if clean in ("/sitemap.xml", "/robots.txt"):
            self.send_header("Cache-Control", "public, max-age=300")
        elif clean.endswith((".css", ".png", ".jpg", ".svg", ".ico")):
            self.send_header("Cache-Control", "public, max-age=3600")
        else:
            self.send_header("Cache-Control", "no-cache, no-store, must-revalidate")
            self.send_header("Pragma", "no-cache")
            self.send_header("Expires", "0")
        super().end_headers()

    def _check_redirect(self):
        clean = self.path.split("?", 1)[0].rstrip("/")
        if clean in CANONICAL_REDIRECTS:
            self.send_response(301)
            self.send_header("Location", CANONICAL_REDIRECTS[clean])
            self.end_headers()
            return True
        return False

    def _rewrite_path(self):
        clean = self.path.split("?", 1)[0]
        if clean in ("/", "/index.html"):
            landing_path = os.path.join(WEB_DIR, "landing.html")
            if os.path.exists(landing_path):
                self.path = "/landing.html"
                return
        if clean in ("/app", "/app/"):
            self.path = "/index.html"
            return
        rel = clean.rstrip("/").lstrip("/")
        full_path = os.path.join(WEB_DIR, rel)
        if rel and not os.path.exists(full_path):
            self.path = "/index.html"

    def do_HEAD(self):
        if self._check_redirect():
            return
        self._rewrite_path()
        return super().do_HEAD()

    def do_GET(self):
        if self._check_redirect():
            return
        self._rewrite_path()
        return super().do_GET()


if __name__ == "__main__":
    with ThreadingHTTPServer((HOST, PORT), SpaHandler) as httpd:
        print(f"Serving MediCare Web at http://{HOST}:{PORT}")
        httpd.serve_forever()
