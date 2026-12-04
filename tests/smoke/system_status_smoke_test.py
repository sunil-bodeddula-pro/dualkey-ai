"""Starts the real control plane and model service binaries and checks they talk to each other.

Catches what unit tests cannot: missing runtime classes or modules, wrong ports, a broken gRPC transport.
"""

import json
import os
import socket
import subprocess
import sys
import time
import unittest
import urllib.request

from python.runfiles import runfiles

_STARTUP_TIMEOUT_SECONDS = 60


def _free_port() -> int:
    with socket.socket() as probe:
        probe.bind(("127.0.0.1", 0))
        return probe.getsockname()[1]


def _get_json(url: str) -> dict:
    with urllib.request.urlopen(url, timeout=5) as response:
        return json.load(response)


class SystemStatusSmokeTest(unittest.TestCase):
    def setUp(self) -> None:
        files = runfiles.Create()
        model_service_port = _free_port()
        control_plane_port = _free_port()
        env = {
            **os.environ,
            **files.EnvVars(),
            "DUALKEY_VERSION": "smoke",
            "MODEL_SERVICE_PORT": str(model_service_port),
            "CONTROL_PLANE_PORT": str(control_plane_port),
            "MODEL_SERVICE_TARGET": f"127.0.0.1:{model_service_port}",
        }
        self.processes = [
            subprocess.Popen([files.Rlocation("_main/services/model_service/server")], env=env),
            subprocess.Popen([files.Rlocation("_main/services/control_plane/server")], env=env),
        ]
        self.base_url = f"http://127.0.0.1:{control_plane_port}"

    def tearDown(self) -> None:
        for process in self.processes:
            process.terminate()
            process.wait(timeout=10)

    def _wait_for_model_service_up(self) -> dict:
        deadline = time.monotonic() + _STARTUP_TIMEOUT_SECONDS
        last_error: Exception | None = None
        while time.monotonic() < deadline:
            for process in self.processes:
                self.assertIsNone(process.poll(), "a server exited during startup; see its log above")
            try:
                status = _get_json(f"{self.base_url}/api/v1/system-status")
                if status["modelService"]["status"] == "UP":
                    return status
            except OSError as error:
                last_error = error
            time.sleep(0.5)
        self.fail(f"model service never reported UP via the control plane (last error: {last_error})")

    def test_control_plane_reports_model_service_up(self) -> None:
        status = self._wait_for_model_service_up()

        self.assertEqual(status["controlPlane"]["version"], "smoke")
        self.assertEqual(status["modelService"]["version"], "smoke")
        self.assertTrue(status["modelService"]["runtime"].startswith("python 3.13"))


if __name__ == "__main__":
    sys.exit(unittest.main())
