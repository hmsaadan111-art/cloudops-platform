"""Sample service used to demonstrate the platform end to end.

Dependency-free (Python standard library only) so the container image stays
small and has a minimal attack surface. Exposes:
  GET /            service info
  GET /healthz     liveness probe
  GET /readyz      readiness probe
  GET /metrics     Prometheus metrics (text exposition format)
Logs are written to stdout as one JSON object per line, ready for Filebeat/ELK.
"""
import json
import logging
import os
import signal
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

SERVICE = os.getenv("SERVICE_NAME", "cloudops-api")
VERSION = os.getenv("APP_VERSION", "dev")
ENVIRONMENT = os.getenv("APP_ENV", "local")
PORT = int(os.getenv("PORT", "8080"))
START = time.time()

_lock = threading.Lock()
REQUESTS = {}          # (method, path, status) -> count
LATENCY_SUM = {}       # path -> seconds
LATENCY_COUNT = {}     # path -> count
BUCKETS = (0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1.0, 2.5)
LATENCY_BUCKETS = {}   # (path, le) -> count
READY = threading.Event()


class JsonFormatter(logging.Formatter):
    def format(self, record):
        payload = {
            "ts": time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime(record.created)) + "Z",
            "level": record.levelname.lower(),
            "service": SERVICE,
            "env": ENVIRONMENT,
            "version": VERSION,
            "msg": record.getMessage(),
        }
        payload.update(getattr(record, "extra_fields", {}))
        return json.dumps(payload)


log = logging.getLogger(SERVICE)
_h = logging.StreamHandler(sys.stdout)
_h.setFormatter(JsonFormatter())
log.addHandler(_h)
log.setLevel(os.getenv("LOG_LEVEL", "INFO").upper())


def observe(method, path, status, seconds):
    with _lock:
        key = (method, path, status)
        REQUESTS[key] = REQUESTS.get(key, 0) + 1
        LATENCY_SUM[path] = LATENCY_SUM.get(path, 0.0) + seconds
        LATENCY_COUNT[path] = LATENCY_COUNT.get(path, 0) + 1
        for le in BUCKETS:
            if seconds <= le:
                LATENCY_BUCKETS[(path, le)] = LATENCY_BUCKETS.get((path, le), 0) + 1


def render_metrics():
    lines = [
        "# HELP app_info Static information about the running build.",
        "# TYPE app_info gauge",
        f'app_info{{service="{SERVICE}",version="{VERSION}",env="{ENVIRONMENT}"}} 1',
        "# HELP app_uptime_seconds Seconds since the process started.",
        "# TYPE app_uptime_seconds gauge",
        f"app_uptime_seconds {time.time() - START:.3f}",
        "# HELP http_requests_total Total HTTP requests.",
        "# TYPE http_requests_total counter",
    ]
    with _lock:
        for (m, p, s), v in sorted(REQUESTS.items()):
            lines.append(f'http_requests_total{{method="{m}",path="{p}",status="{s}"}} {v}')
        lines += [
            "# HELP http_request_duration_seconds Request latency.",
            "# TYPE http_request_duration_seconds histogram",
        ]
        for path in sorted(LATENCY_COUNT):
            for le in BUCKETS:
                lines.append(
                    f'http_request_duration_seconds_bucket{{path="{path}",le="{le}"}} '
                    f"{LATENCY_BUCKETS.get((path, le), 0)}"
                )
            lines.append(f'http_request_duration_seconds_bucket{{path="{path}",le="+Inf"}} {LATENCY_COUNT[path]}')
            lines.append(f'http_request_duration_seconds_sum{{path="{path}"}} {LATENCY_SUM[path]:.6f}')
            lines.append(f'http_request_duration_seconds_count{{path="{path}"}} {LATENCY_COUNT[path]}')
    return "\n".join(lines) + "\n"


class Handler(BaseHTTPRequestHandler):
    server_version = "cloudops"
    sys_version = ""

    def _send(self, status, body, ctype="application/json"):
        data = body if isinstance(body, bytes) else body.encode()
        self.send_response(status)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):  # noqa: N802
        t0 = time.perf_counter()
        path = self.path.split("?", 1)[0]
        if path == "/healthz":
            status, body = 200, json.dumps({"status": "ok"})
        elif path == "/readyz":
            ready = READY.is_set()
            status, body = (200 if ready else 503), json.dumps({"ready": ready})
        elif path == "/metrics":
            status = 200
            self._send(status, render_metrics(), "text/plain; version=0.0.4")
            observe("GET", path, status, time.perf_counter() - t0)
            return
        elif path == "/":
            status, body = 200, json.dumps(
                {"service": SERVICE, "version": VERSION, "env": ENVIRONMENT,
                 "uptime_seconds": round(time.time() - START, 1)}
            )
        else:
            path = "/<unknown>"  # keep metric cardinality bounded
            status, body = 404, json.dumps({"error": "not found"})
        self._send(status, body)
        elapsed = time.perf_counter() - t0
        observe("GET", path, status, elapsed)
        if path not in ("/healthz", "/readyz", "/metrics"):
            rec = log.makeRecord(log.name, logging.INFO, "", 0, "request", None, None)
            rec.extra_fields = {"method": "GET", "path": path, "status": status,
                                "duration_ms": round(elapsed * 1000, 2),
                                "client": self.headers.get("X-Forwarded-For", self.client_address[0])}
            log.handle(rec)

    def log_message(self, *args):  # silence default stderr access log
        pass


def build_server(port=PORT):
    return ThreadingHTTPServer(("0.0.0.0", port), Handler)


def main():
    server = build_server()

    def shutdown(signum, _frame):
        log.info(f"received signal {signum}, draining")
        READY.clear()                      # fail readiness first so the LB stops sending traffic
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGTERM, shutdown)
    signal.signal(signal.SIGINT, shutdown)
    READY.set()
    log.info(f"listening on :{PORT}")
    server.serve_forever()
    log.info("stopped")


if __name__ == "__main__":
    main()
