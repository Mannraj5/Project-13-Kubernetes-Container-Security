import json
import threading
import unittest
import urllib.error
import urllib.request
from http.server import ThreadingHTTPServer

import app


class NotesApiTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), app.Handler)
        cls.base = f"http://127.0.0.1:{cls.server.server_address[1]}"
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()

    def setUp(self):
        app._notes.clear()

    def request(self, method, path, body=None):
        data = json.dumps(body).encode() if body is not None else None
        req = urllib.request.Request(self.base + path, data=data, method=method)
        try:
            with urllib.request.urlopen(req) as resp:
                return resp.status, json.loads(resp.read())
        except urllib.error.HTTPError as err:
            return err.code, json.loads(err.read())

    def test_health(self):
        self.assertEqual(self.request("GET", "/healthz"), (200, {"status": "ok"}))

    def test_create_and_list(self):
        status, note = self.request("POST", "/api/notes", {"text": " hello "})
        self.assertEqual((status, note), (201, {"id": 1, "text": "hello"}))
        self.assertEqual(self.request("GET", "/api/notes"), (200, [note]))

    def test_rejects_bad_body(self):
        for body in ({}, {"text": ""}, {"text": 5}, ["x"]):
            with self.subTest(body=body):
                self.assertEqual(self.request("POST", "/api/notes", body)[0], 400)

    def test_rejects_oversized_body(self):
        status, _ = self.request("POST", "/api/notes", {"text": "x" * app.MAX_BODY})
        self.assertEqual(status, 400)

    def test_note_limit(self):
        app._notes.extend({"id": i, "text": "x"} for i in range(app.MAX_NOTES))
        self.assertEqual(self.request("POST", "/api/notes", {"text": "one more"})[0], 507)

    def test_unknown_path(self):
        self.assertEqual(self.request("GET", "/admin")[0], 404)

    def test_no_python_version_in_server_header(self):
        with urllib.request.urlopen(self.base + "/healthz") as resp:
            self.assertNotIn("Python", resp.headers["Server"])


if __name__ == "__main__":
    unittest.main()
