"""
ShellShield - Lightweight Web Server
Built using Python's standard library (http.server). Zero external dependencies required.
Serves the minimal engineering frontend and provides JSON API endpoints.
"""

import os
import json
import http.server
import socketserver
from datetime import datetime

# Import core analytical functions from checker.py
from checker import (
    calculate_shannon_entropy,
    check_character_rules,
    check_breach,
    check_banned_words,
    estimate_time_to_crack,
    evaluate_strength,
)

PORT = 5000
DATA_DIR = "data"
LOG_FILE = os.path.join("logs", "reports.log")

# Select all available breach databases (plaintext + SHA-1 hash list)
BREACH_FILES = []
_db_labels = []

if os.path.exists(os.path.join(DATA_DIR, "rockyou.txt")):
    BREACH_FILES.append(os.path.join(DATA_DIR, "rockyou.txt"))
    _db_labels.append("RockYou.txt (14.3M)")
elif os.path.exists(os.path.join(DATA_DIR, "breach_list.txt")):
    BREACH_FILES.append(os.path.join(DATA_DIR, "breach_list.txt"))
    _db_labels.append("SecLists Top 10k")

if os.path.exists(os.path.join(DATA_DIR, "sha1_breach_list.txt")):
    BREACH_FILES.append(os.path.join(DATA_DIR, "sha1_breach_list.txt"))
    _db_labels.append("SHA-1 DB (10k)")

BREACH_FILE = BREACH_FILES if BREACH_FILES else None
DB_NAME = " + ".join(_db_labels) if _db_labels else "None (Wordlist missing)"

BANNED_FILE = os.path.join(DATA_DIR, "banned_words.txt")
if not os.path.exists(BANNED_FILE):
    BANNED_FILE = None


def log_event(category: str, message: str):
    """Appends timestamped event to logs/reports.log using standard format."""
    os.makedirs("logs", exist_ok=True)
    timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    with open(LOG_FILE, "a", encoding="utf-8") as f:
        f.write(f"[{timestamp}] [{category}] {message}\n")


class ShellShieldHandler(http.server.BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        # Silence default HTTP server console noise for a clean terminal
        return

    def send_json(self, data, status=200):
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Access-Control-Allow-Origin", "*")
        self.end_headers()
        self.wfile.write(json.dumps(data).encode("utf-8"))

    def do_GET(self):
        if self.path == "/" or self.path == "/index.html":
            html_path = os.path.join("web", "index.html")
            if os.path.exists(html_path):
                self.send_response(200)
                self.send_header("Content-Type", "text/html; charset=utf-8")
                self.end_headers()
                with open(html_path, "rb") as f:
                    self.wfile.write(f.read())
            else:
                self.send_error(404, "web/index.html not found")
        elif self.path == "/api/logs":
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.end_headers()
            if os.path.exists(LOG_FILE):
                with open(LOG_FILE, "r", encoding="utf-8", errors="ignore") as f:
                    lines = f.readlines()
                    recent = "".join(lines[-30:])
                    self.wfile.write(recent.encode("utf-8"))
            else:
                self.wfile.write(b"No logs recorded yet.\n")
        else:
            self.send_error(404, "Not Found")

    def do_POST(self):
        content_len = int(self.headers.get("Content-Length", 0))
        post_body = self.rfile.read(content_len).decode("utf-8", errors="ignore")

        if self.path == "/api/check":
            try:
                payload = json.loads(post_body)
                pwd = payload.get("password", "")
                if not pwd:
                    self.send_json({"error": "Empty password"}, status=400)
                    return

                entropy = calculate_shannon_entropy(pwd)
                rules = check_character_rules(pwd)
                is_breached, sha1_hash = check_breach(pwd, BREACH_FILE)
                banned_matches = check_banned_words(pwd, BANNED_FILE)
                crack_time = estimate_time_to_crack(pwd)
                rating, _ = evaluate_strength(rules, entropy, is_breached, banned_matches)

                # Log event
                log_event("WEB_CHECK", f"Password analyzed (Length: {len(pwd)}, SHA1: {sha1_hash}) - Rating: {rating}")

                response = {
                    "password_length": len(pwd),
                    "entropy_bits": entropy,
                    "sha1_hash": sha1_hash,
                    "is_breached": is_breached,
                    "banned_matches": banned_matches,
                    "crack_time_estimate": crack_time,
                    "rating": rating,
                    "rules": rules,
                    "active_db": DB_NAME
                }
                self.send_json(response)
            except Exception as e:
                self.send_json({"error": str(e)}, status=500)

        elif self.path == "/api/batch":
            try:
                payload = json.loads(post_body)
                passwords = payload.get("passwords", [])
                results = []

                for pwd in passwords:
                    if not pwd:
                        continue
                    entropy = calculate_shannon_entropy(pwd)
                    rules = check_character_rules(pwd)
                    is_breached, sha1_hash = check_breach(pwd, BREACH_FILE)
                    banned_matches = check_banned_words(pwd, BANNED_FILE)
                    crack_time = estimate_time_to_crack(pwd)
                    rating, _ = evaluate_strength(rules, entropy, is_breached, banned_matches)

                    results.append({
                        "password": pwd,
                        "entropy_bits": entropy,
                        "is_breached": is_breached,
                        "crack_time_estimate": crack_time,
                        "rating": rating
                    })

                log_event("WEB_BATCH", f"Batch of {len(results)} passwords analyzed via web interface")
                self.send_json(results)
            except Exception as e:
                self.send_json({"error": str(e)}, status=500)
        else:
            self.send_error(404, "Not Found")


def run_server(port=PORT):
    # Allow port reuse so restarting the server does not fail with "Address already in use"
    socketserver.TCPServer.allow_reuse_address = True
    with socketserver.TCPServer(("", port), ShellShieldHandler) as httpd:
        print("=" * 60)
        print("  SHELLSHIELD MINIMAL WEB INTERFACE")
        print("=" * 60)
        print(f"[*] Active Breach Database : {DB_NAME}")
        print(f"[*] Local URL             : http://localhost:{port}")
        print("[*] Press Ctrl+C in this terminal to stop the server.")
        print("=" * 60)
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            print("\n[!] Server stopped.")


if __name__ == "__main__":
    run_server()
