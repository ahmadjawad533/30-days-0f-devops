import http.server
import os
from pathlib import Path
import threading
import unittest
import urllib.error
import urllib.request

from server import AppHandler, get_version


class TestLab19App(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.httpd = http.server.HTTPServer(("127.0.0.1", 0), AppHandler)
        cls.port = cls.httpd.server_address[1]
        cls.thread = threading.Thread(target=cls.httpd.serve_forever, daemon=True)
        cls.thread.start()

    @classmethod
    def tearDownClass(cls):
        cls.httpd.shutdown()
        cls.httpd.server_close()

    def test_version_file(self):
        v = get_version(Path(__file__).resolve().parent)
        self.assertTrue(len(v) > 0)

    def test_health_ok(self):
        os.environ["FAIL_HEALTH"] = "0"
        with urllib.request.urlopen(f"http://127.0.0.1:{self.port}/health") as resp:
            self.assertEqual(resp.status, 200)
            self.assertIn("ok", resp.read().decode())

    def test_health_fail_switch(self):
        os.environ["FAIL_HEALTH"] = "1"
        try:
            with self.assertRaises(urllib.error.HTTPError) as ctx:
                urllib.request.urlopen(f"http://127.0.0.1:{self.port}/health")
            self.assertEqual(ctx.exception.code, 500)
        finally:
            os.environ["FAIL_HEALTH"] = "0"


if __name__ == "__main__":
    unittest.main()
