#!/usr/bin/env python3
"""A local stand-in for ipwho.is and Open-Meteo (forecast and geocoding), for
tests/integration/weather-service.sh and scripts/run-nested.sh --fake-weather.

Usage: fake_weather_server.py. It listens on 127.0.0.1 on a free port and
prints "owned http" and "port <port>". Every request is printed as
"request <path>?<query>". Lines read from stdin change its answers:

    geo ok|refuse|fail          ipwho.is: a location, success false, or HTTP 500
    city ok|none|fail           geocoding: a result, no result, or HTTP 500
    forecast ok|invalid|fail    forecast: valid data, broken JSON, or HTTP 500
    temp <n>                    current temperature
    code <wmo code>             current weather code
    quit
"""

import datetime
import json
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

state = {"geo": "ok", "city": "ok", "forecast": "ok", "temp": 18.4, "code": 0}


def forecast(query):
    now = datetime.datetime.now().replace(minute=0, second=0, microsecond=0)
    hours = [now + datetime.timedelta(hours=i) for i in range(9)]
    days = [now.date() + datetime.timedelta(days=i) for i in range(6)]
    unit = query.get("temperature_unit", ["celsius"])[0]
    shift = 32 if unit == "fahrenheit" else 0
    return {
        "latitude": float(query["latitude"][0]),
        "longitude": float(query["longitude"][0]),
        "timezone": "Europe/Madrid",
        "current": {
            "time": now.strftime("%Y-%m-%dT%H:%M"),
            "temperature_2m": state["temp"] + shift,
            "apparent_temperature": state["temp"] - 2 + shift,
            "weather_code": state["code"],
            "is_day": 1,
            "relative_humidity_2m": 65,
            "wind_speed_10m": 12.4,
            "wind_direction_10m": 315,
            "wind_gusts_10m": 25.1,
            "pressure_msl": 1015.3,
            "cloud_cover": 20,
            "uv_index": 3.2,
            "visibility": 24140,
        },
        "hourly": {
            "time": [h.strftime("%Y-%m-%dT%H:%M") for h in hours],
            "temperature_2m": [state["temp"] - i * 0.8 + shift for i in range(9)],
            "weather_code": [[0, 2, 3, 45, 61, 80, 71, 95, 1][i] for i in range(9)],
            "precipitation_probability": [i * 10 for i in range(9)],
            "is_day": [1, 1, 1, 1, 0, 0, 0, 0, 0],
        },
        "daily": {
            "time": [d.isoformat() for d in days],
            "weather_code": [0, 3, 61, 71, 95, 2],
            "temperature_2m_max": [20.2 + shift, 17 + shift, 14 + shift, 9 + shift, 15 + shift, 19 + shift],
            "temperature_2m_min": [9.1 + shift, 8 + shift, 7 + shift, 1 + shift, 6 + shift, 8 + shift],
            "precipitation_probability_max": [10, 20, 80, 60, 90, 0],
            "precipitation_sum": [1.24, 0, 5, 2, 8, 0],
            "sunrise": [d.isoformat() + "T08:07" for d in days],
            "sunset": [d.isoformat() + "T17:22" for d in days],
        },
    }


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_args):
        pass

    def send(self, code, body):
        data = body.encode() if isinstance(body, str) else json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        url = urlparse(self.path)
        query = parse_qs(url.query)
        print(f"request {url.path}?{url.query}", flush=True)
        if url.path.startswith("/ipwho"):
            mode = state["geo"]
            if mode == "fail":
                self.send(500, "{}")
            elif mode == "refuse":
                self.send(200, {"success": False, "message": "Rate limit exceeded"})
            else:
                self.send(200, {"success": True, "latitude": 41.38879, "longitude": 2.15899,
                                "city": "Barcelona", "region": "Catalonia", "country": "Spain"})
        elif url.path == "/geocoding/v1/search":
            mode = state["city"]
            if mode == "fail":
                self.send(500, "{}")
            elif mode == "none":
                self.send(200, {"generationtime_ms": 0.1})
            else:
                self.send(200, {"results": [{"name": query["name"][0], "latitude": 40.4165, "longitude": -3.70256,
                                             "admin1": "Madrid", "country": "Spain"}]})
        elif url.path == "/forecast/v1/forecast":
            mode = state["forecast"]
            if mode == "fail":
                self.send(500, "{}")
            elif mode == "invalid":
                self.send(200, "{not json")
            else:
                self.send(200, forecast(query))
        else:
            self.send(404, "{}")


def commands(server):
    for line in sys.stdin:
        command, _, rest = line.strip().partition(" ")
        if command in ("geo", "city", "forecast"):
            state[command] = rest
        elif command == "temp":
            state["temp"] = float(rest)
        elif command == "code":
            state["code"] = int(rest)
        elif command == "quit":
            break
        print(f"done {command}", flush=True)
    server.shutdown()


def main():
    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    print(f"port {server.server_address[1]}", flush=True)
    print("owned http", flush=True)
    threading.Thread(target=commands, args=(server,), daemon=True).start()
    server.serve_forever()


if __name__ == "__main__":
    main()
