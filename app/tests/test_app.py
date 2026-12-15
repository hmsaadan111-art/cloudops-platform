import json
import sys
import threading
import unittest
import urllib.error
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
import app  # noqa: E402


class AppTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = app.build_server(0)
        cls.base = f"http://127.0.0.1:{cls.server.server_address[1]}"
        app.READY.set()
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()

    def get(self, path):
        try:
            with urllib.request.urlopen(self.base + path, timeout=5) as r:
                return r.status, r.read().decode(), r.headers
        except urllib.error.HTTPError as e:
            return e.code, e.read().decode(), e.headers

    def test_health(self):
        status, body, _ = self.get("/healthz")
        self.assertEqual(status, 200)
        self.assertEqual(json.loads(body)["status"], "ok")

    def test_ready_toggles(self):
        app.READY.clear()
        self.assertEqual(self.get("/readyz")[0], 503)
        app.READY.set()
        self.assertEqual(self.get("/readyz")[0], 200)

    def test_info(self):
        status, body, headers = self.get("/")
        self.assertEqual(status, 200)
        self.assertIn("version", json.loads(body))
        self.assertEqual(headers["X-Content-Type-Options"], "nosniff")

    def test_unknown_path_is_404_and_bounded(self):
        self.assertEqual(self.get("/does-not-exist")[0], 404)
        _, metrics, _ = self.get("/metrics")
        self.assertIn('path="/<unknown>"', metrics)
        self.assertNotIn("does-not-exist", metrics)

    def test_metrics_format(self):
        self.get("/")
        status, body, headers = self.get("/metrics")
        self.assertEqual(status, 200)
        self.assertTrue(headers["Content-Type"].startswith("text/plain"))
        self.assertIn("# TYPE http_requests_total counter", body)
        self.assertIn('http_request_duration_seconds_bucket{path="/",le="+Inf"}', body)


if __name__ == "__main__":
    unittest.main()
