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

    def do_GET(self):
        path = self.path.split("?", 1)[0].lstrip("/")
        full_path = os.path.join(WEB_DIR, path)
        if path and not os.path.exists(full_path):
            self.path = "/index.html"
        return super().do_GET()


if __name__ == "__main__":
    with socketserver.TCPServer((HOST, PORT), SpaHandler) as httpd:
        print(f"Serving MediCare Web at http://{HOST}:{PORT}")
        httpd.serve_forever()
