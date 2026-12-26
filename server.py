from datetime import datetime, timezone
from email.message import EmailMessage
import base64
import http.server
import json
import os
import re
import secrets
import smtplib
import socketserver
import urllib.error
import urllib.request

PORT = int(os.environ.get("PORT", "8080"))
HOST = "0.0.0.0" if os.environ.get("K_SERVICE") else "127.0.0.1"
WEB_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "build", "web")

SUPPORT_EMAIL = "medicare.customercaree@gmail.com"
SMTP_USER = os.environ.get("GMAIL_SMTP_USER", SUPPORT_EMAIL).strip() or SUPPORT_EMAIL
SMTP_APP_PASSWORD = os.environ.get("GMAIL_SMTP_APP_PASSWORD", "").strip()
FIREBASE_PROJECT_ID = "ascendant-firmament-t4flp"
FIREBASE_DATABASE_ID = "medicare-db"
FIREBASE_WEB_API_KEY = os.environ.get(
    "FIREBASE_WEB_API_KEY",
    "AIzaSyBXu7pC6-7HUT6mQ-2K6fz3bXDYC-8Xzn8",
)
ADMIN_EMAILS = {
    "dinesh20272@gmail.com",
    "medicare.customercaree@gmail.com",
}

EMAIL_RE = re.compile(r"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$")

CANONICAL_REDIRECTS = {
    "/download": "/download.html",
    "/features": "/features.html",
    "/how-it-works": "/how-it-works.html",
    "/about": "/about.html",
    "/privacy": "/privacy.html",
    "/terms": "/terms.html",
    "/contact": "/contact.html",
    "/support": "/support.html",
}


def _generate_ticket_id() -> str:
    day = datetime.now(timezone.utc).strftime("%Y%m%d")
    suffix = secrets.token_hex(3).upper()
    return f"MC-{day}-{suffix}"


def _verify_admin_id_token(id_token: str):
    if not id_token:
        return None, "Missing Authorization bearer token."
    url = (
        "https://identitytoolkit.googleapis.com/v1/accounts:lookup"
        f"?key={FIREBASE_WEB_API_KEY}"
    )
    payload = json.dumps({"idToken": id_token}).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=payload,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        users = data.get("users") or []
        if not users:
            return None, "Invalid Firebase token."
        user = users[0]
        email = (user.get("email") or "").strip().lower()
        verified = bool(user.get("emailVerified"))
        if not verified or email not in ADMIN_EMAILS:
            return None, "Unauthorized: administrator access required."
        return user, None
    except urllib.error.HTTPError as e:
        return None, f"Token verification failed ({e.code})."
    except Exception as e:
        return None, f"Token verification error: {e}"


def _get_gcp_access_token():
    """Fetch Cloud Run service account token from metadata server when running on GCP."""
    if not os.environ.get("K_SERVICE"):
        return None
    req = urllib.request.Request(
        "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token",
        headers={"Metadata-Flavor": "Google"},
    )
    try:
        with urllib.request.urlopen(req, timeout=3) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            return data.get("access_token")
    except Exception:
        return None


def _save_website_ticket_to_firestore(ticket: dict) -> bool:
    token = _get_gcp_access_token()
    if not token:
        return False
    ticket_id = ticket["ticketId"]
    now_iso = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
    url = (
        f"https://firestore.googleapis.com/v1/projects/{FIREBASE_PROJECT_ID}"
        f"/databases/{FIREBASE_DATABASE_ID}/documents/support_tickets"
        f"?documentId={ticket_id}"
    )
    fields = {
        "ticketId": {"stringValue": ticket_id},
        "customerName": {"stringValue": ticket["customerName"]},
        "customerEmail": {"stringValue": ticket["customerEmail"]},
        "category": {"stringValue": ticket["category"]},
        "subject": {"stringValue": ticket["subject"]},
        "description": {"stringValue": ticket["description"]},
        "status": {"stringValue": "new"},
        "source": {"stringValue": ticket.get("source", "website")},
        "emailDelivered": {"booleanValue": bool(ticket.get("emailDelivered"))},
        "ackEmailDelivered": {"booleanValue": bool(ticket.get("ackEmailDelivered"))},
        "createdAt": {"timestampValue": now_iso},
        "updatedAt": {"timestampValue": now_iso},
    }
    if ticket.get("screenshotBase64"):
        fields["screenshotBase64"] = {"stringValue": ticket["screenshotBase64"]}
    if ticket.get("emailError"):
        fields["emailError"] = {"stringValue": ticket["emailError"][:500]}

    body = json.dumps({"fields": fields}).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=body,
        headers={
            "Content-Type": "application/json",
            "Authorization": f"Bearer {token}",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=8) as resp:
            return 200 <= resp.status < 300
    except Exception:
        return False


def _send_gmail_message(msg: EmailMessage):
    password = os.environ.get("GMAIL_SMTP_APP_PASSWORD", SMTP_APP_PASSWORD).strip()
    user = os.environ.get("GMAIL_SMTP_USER", SMTP_USER).strip() or SUPPORT_EMAIL
    if not password:
        raise RuntimeError(
            "Support email is not configured on the server "
            "(missing GMAIL_SMTP_APP_PASSWORD)."
        )
    with smtplib.SMTP("smtp.gmail.com", 587, timeout=15) as smtp:
        smtp.ehlo()
        smtp.starttls()
        smtp.ehlo()
        smtp.login(user, password)
        smtp.send_message(msg)


def _send_support_and_ack_emails(data: dict) -> tuple[bool, bool, str | None]:
    ticket_id = data["ticketId"]
    customer_name = data["customerName"]
    customer_email = data["customerEmail"]
    category = data["category"]
    subject = data["subject"]
    description = data["description"]
    source = data.get("source", "android_app")
    screenshot_b64 = data.get("screenshotBase64")

    support_msg = EmailMessage()
    support_msg["From"] = f"MediCare Support <{SMTP_USER}>"
    support_msg["To"] = SUPPORT_EMAIL
    support_msg["Reply-To"] = customer_email
    support_msg["Subject"] = f"[{ticket_id}] {category}: {subject}"
    support_msg.set_content(
        f"New MediCare Customer Support Request\n\n"
        f"Ticket ID: {ticket_id}\n"
        f"Customer Name: {customer_name}\n"
        f"Customer Email: {customer_email}\n"
        f"Category: {category}\n"
        f"Source: {source}\n"
        f"Subject: {subject}\n\n"
        f"Description:\n{description}\n"
    )

    if screenshot_b64:
        try:
            raw_b64 = screenshot_b64.split(",", 1)[-1]
            img_bytes = base64.b64decode(raw_b64, validate=True)
            if len(img_bytes) <= 2_000_000:
                support_msg.add_attachment(
                    img_bytes,
                    maintype="image",
                    subtype="jpeg",
                    filename=f"{ticket_id}_screenshot.jpg",
                )
        except Exception:
            pass

    email_sent = False
    ack_sent = False
    err_msg = None
    try:
        _send_gmail_message(support_msg)
        email_sent = True
    except Exception as e:
        return False, False, str(e)

    ack_msg = EmailMessage()
    ack_msg["From"] = f"MediCare Customer Support <{SMTP_USER}>"
    ack_msg["To"] = customer_email
    ack_msg["Reply-To"] = SUPPORT_EMAIL
    ack_msg["Subject"] = "We Received Your Message – MediCare Support"
    ack_msg.set_content(
        "Hello,\n"
        "Thank you for contacting MediCare Customer Support!\n"
        "We have successfully received your request.\n"
        f"Your support ticket ID is: {ticket_id}\n"
        "Our team will review your request and get back to you as soon as possible.\n"
        "Please keep your ticket ID for future communication.\n"
        "Thank you for choosing MediCare.\n"
        "Best regards,\n"
        "MediCare Customer Support\n"
        f"{SUPPORT_EMAIL}\n"
    )
    try:
        _send_gmail_message(ack_msg)
        ack_sent = True
    except Exception as e:
        err_msg = f"Support email delivered, but acknowledgement failed: {e}"

    return email_sent, ack_sent, err_msg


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

    def _send_json(self, code: int, payload: dict):
        body = json.dumps(payload).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.end_headers()
        self.wfile.write(body)

    def _read_json_body(self):
        length = int(self.headers.get("Content-Length", "0") or "0")
        if length <= 0 or length > 2_500_000:
            return None
        raw = self.rfile.read(length)
        return json.loads(raw.decode("utf-8"))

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

    def do_OPTIONS(self):
        self.send_response(204)
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.end_headers()

    def do_POST(self):
        clean = self.path.split("?", 1)[0]
        if clean == "/api/support/submit":
            try:
                data = self._read_json_body() or {}
            except Exception:
                self._send_json(400, {"ok": False, "error": "Invalid JSON body."})
                return

            name = (data.get("customerName") or "").strip()
            email = (data.get("customerEmail") or "").strip()
            category = (data.get("category") or "Other Issues").strip()
            subject = (data.get("subject") or "").strip()
            description = (data.get("description") or "").strip()
            source = (data.get("source") or "website").strip()
            ticket_id = (data.get("ticketId") or "").strip() or _generate_ticket_id()

            if not name or not EMAIL_RE.match(email) or len(subject) < 2 or len(description) < 5:
                self._send_json(
                    400,
                    {
                        "ok": False,
                        "error": "Please provide a valid name, email, subject, and description.",
                    },
                )
                return

            ticket_payload = {
                "ticketId": ticket_id,
                "customerName": name[:120],
                "customerEmail": email[:320],
                "category": category[:80],
                "subject": subject[:200],
                "description": description[:4000],
                "source": source,
                "screenshotBase64": data.get("screenshotBase64"),
            }

            email_sent, ack_sent, err_msg = _send_support_and_ack_emails(ticket_payload)
            ticket_payload["emailDelivered"] = email_sent
            ticket_payload["ackEmailDelivered"] = ack_sent
            if err_msg:
                ticket_payload["emailError"] = err_msg

            saved_to_db = False
            if source == "website":
                saved_to_db = _save_website_ticket_to_firestore(ticket_payload)

            if not email_sent:
                self._send_json(
                    503,
                    {
                        "ok": False,
                        "ticketId": ticket_id,
                        "emailSent": False,
                        "ackSent": False,
                        "savedToDatabase": saved_to_db,
                        "error": err_msg or "Failed to deliver support email.",
                    },
                )
                return

            self._send_json(
                200,
                {
                    "ok": True,
                    "ticketId": ticket_id,
                    "emailSent": email_sent,
                    "ackSent": ack_sent,
                    "savedToDatabase": saved_to_db,
                    "warning": err_msg,
                },
            )
            return

        if clean == "/api/support/reply":
            auth_header = self.headers.get("Authorization", "")
            token = auth_header[7:].strip() if auth_header.startswith("Bearer ") else ""
            admin_user, auth_err = _verify_admin_id_token(token)
            if auth_err or admin_user is None:
                self._send_json(401, {"ok": False, "error": auth_err or "Unauthorized."})
                return

            try:
                data = self._read_json_body() or {}
            except Exception:
                self._send_json(400, {"ok": False, "error": "Invalid JSON body."})
                return

            ticket_id = (data.get("ticketId") or "").strip()
            customer_email = (data.get("customerEmail") or "").strip()
            customer_name = (data.get("customerName") or "Customer").strip()
            subject = (data.get("subject") or "MediCare Support").strip()
            reply_body = (data.get("replyBody") or "").strip()

            if not ticket_id or not EMAIL_RE.match(customer_email) or not reply_body:
                self._send_json(
                    400,
                    {"ok": False, "error": "Ticket ID, customer email, and reply are required."},
                )
                return

            reply_msg = EmailMessage()
            reply_msg["From"] = f"MediCare Customer Support <{SMTP_USER}>"
            reply_msg["To"] = customer_email
            reply_msg["Reply-To"] = SUPPORT_EMAIL
            reply_msg["Subject"] = f"Re: [{ticket_id}] {subject}"
            reply_msg.set_content(
                f"Hello {customer_name},\n\n"
                f"{reply_body}\n\n"
                f"---\n"
                f"Ticket ID: {ticket_id}\n"
                f"MediCare Customer Support\n"
                f"{SUPPORT_EMAIL}\n"
            )
            try:
                _send_gmail_message(reply_msg)
                self._send_json(200, {"ok": True, "emailSent": True, "ticketId": ticket_id})
            except Exception as e:
                self._send_json(
                    502,
                    {"ok": False, "emailSent": False, "error": f"Failed to send reply email: {e}"},
                )
            return

        self._send_json(404, {"ok": False, "error": "Not found."})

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
