#!/usr/bin/env python3
"""A local stand-in for a chat completions backend, for
tests/integration/assistant-service.sh.

It listens on 127.0.0.1 on a free port and prints "owned http" and
"port <port>". Each request is printed as "request <method> <path> key=<key>",
then "body <json>". Lines read from stdin change its answers:

    mode ok|slow|think|broken|<http code>
    quit
"""

import json
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

state = {"mode": "ok"}


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def answer(self, code, body, kind="application/json"):
        self.send_response(code)
        self.send_header("Content-Type", kind)
        self.end_headers()
        self.wfile.write(body)

    def note(self, body=""):
        key = self.headers.get("Authorization", "")
        print(f"request {self.command} {self.path} key={key}\nbody {body}", flush=True)

    def failed(self):
        if not state["mode"].isdigit():
            return False
        self.answer(int(state["mode"]), json.dumps({"error": {"message": "said by the server"}}).encode())
        return True

    def do_GET(self):
        self.note()
        if not self.failed():
            self.answer(200, json.dumps({"object": "list", "data": [{"id": "fake-model"}, {"id": "another"}]}).encode())

    def chunk(self, delta, finish=None):
        data = {"object": "chat.completion.chunk", "choices": [{"index": 0, "delta": delta, "finish_reason": finish}]}
        self.wfile.write(f"data: {json.dumps(data)}\n\n".encode())
        self.wfile.flush()

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        self.note(json.dumps(body))
        if self.failed():
            return
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.end_headers()
        said = body["messages"][-1]["content"]
        try:
            self.chunk({"role": "assistant", "content": ""})
            if state["mode"] == "think":
                self.chunk({"reasoning_content": "hmm"})
                time.sleep(1.5)
            self.chunk({"content": "You said: "})
            if state["mode"] == "broken":
                return
            if state["mode"] == "slow":
                for _ in range(100):
                    time.sleep(0.1)
                    self.chunk({"content": "."})
            self.chunk({"content": said})
            self.chunk({"content": ""}, "stop")
            self.wfile.write(b"data: [DONE]\n\n")
        except (BrokenPipeError, ConnectionResetError):
            print("gone", flush=True)


server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
server.daemon_threads = True
threading.Thread(target=server.serve_forever, daemon=True).start()
print(f"port {server.server_address[1]}\nowned http", flush=True)
for line in sys.stdin:
    command = line.split()
    if command[:1] == ["quit"]:
        break
    if command[:1] == ["mode"]:
        state["mode"] = command[1]
    print("done", flush=True)
