"""Exercise Linux providers with synthetic local CLIs and a loopback endpoint."""
import json
import os
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import threading


TASK = "synthetic-provider-smoke"
MARKER = "received synthetic provider reply"
ACTION = json.dumps({"tool": "blocked", "arg": MARKER, "before": "", "after": ""})


class LocalModel(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        assert self.path == "/v1/chat/completions"
        assert self.headers.get("Authorization") == "Bearer synthetic-only"
        assert body["model"] == "fixture" and TASK in body["messages"][0]["content"]
        self.send_response(200)
        self.end_headers()
        self.wfile.write(json.dumps({"choices": [{"message": {"content": ACTION}}]}).encode())


def fake_cli(directory, provider):
    if provider == "codex":
        reply = "\n".join(json.dumps(event) for event in [
            {"type": "item.completed", "item": {"type": "agent_message", "text": ACTION}},
            {"type": "turn.completed"},
        ])
        required = ["--ephemeral", "--sandbox", "read-only", "-"]
    else:
        model = "claude-opus-5-6"
        reply = json.dumps({"is_error": False, "result": ACTION,
                            "modelUsage": {model: {"canonicalModel": model}}})
        required = ["--no-session-persistence", "--strict-mcp-config", "--tools", ""]
    script = directory / (provider + "-fixture")
    script.write_text(
        "#!/usr/bin/python3\nimport os, sys\n"
        f"assert os.getcwd() == {str(directory)!r}\n"
        f"assert {TASK!r} in sys.stdin.read()\n"
        f"assert all(arg in sys.argv[1:] for arg in {required!r})\n"
        "assert 'BLOOD_API_KEY' not in os.environ\n"
        "assert os.environ['PATH'] == '/usr/local/bin:/usr/bin:/bin'\n"
        f"print({reply!r})\n"
    )
    script.chmod(0o700)
    link = directory / provider
    link.symlink_to(script)
    return str(link)


def exercise(binary, project, env, provider):
    result = subprocess.run([binary, "auto", TASK], cwd=project,
                            env={**env, "BLOOD_PROVIDER": provider},
                            capture_output=True, text=True, timeout=120)
    # The synthetic blocked action ends a turn with exit 1 and its reason.
    if result.returncode != 1 or MARKER not in result.stdout + result.stderr:
        raise RuntimeError(f"{provider}: exit {result.returncode}\n{result.stdout}\n{result.stderr}")
    print(f"PASS Linux {provider} synthetic provider")


def main():
    binary = Path(sys.argv[1]).resolve(strict=True)
    compiler = Path(os.environ["BLOOD_BIN"]).resolve(strict=True)
    fixture = Path(__file__).resolve().parent / "fixtures" / "sample"
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        project = root / "sample"
        shutil.copytree(fixture, project)
        home = root / "home"
        home.mkdir()
        env = {"HOME": str(home), "PATH": str(compiler.parent) + ":/usr/bin:/bin",
               "BLOOD_BIN": str(compiler), "BLOOD_DB": str(root / "db"),
               "AORTA_NO_UPDATE_CHECK": "1", "BLOOD_MAX_TURNS": "1",
               "BLOOD_MODEL": "fixture", "BLOOD_API_KEY": "synthetic-only"}
        for provider in ("codex", "claude"):
            key = f"BLOOD_{provider.upper()}_BIN"
            exercise(binary, project, {**env, key: fake_cli(root, provider)}, provider)
        with HTTPServer(("127.0.0.1", 0), LocalModel) as server:
            endpoint = f"http://127.0.0.1:{server.server_port}/v1/chat/completions"
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                exercise(binary, project, {**env, "BLOOD_ENDPOINT": endpoint}, "http")
            finally:
                server.shutdown()
                thread.join()


if __name__ == "__main__":
    main()
