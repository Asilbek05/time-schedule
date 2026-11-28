from argparse import ArgumentParser
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit


class LandingHandler(SimpleHTTPRequestHandler):
    extensions_map = {
        **SimpleHTTPRequestHandler.extensions_map,
        ".dmg": "application/x-apple-diskimage",
        ".sh": "text/plain; charset=utf-8",
        ".sha256": "text/plain; charset=utf-8",
    }

    def end_headers(self):
        if urlsplit(self.path).path == "/Dayline.dmg":
            self.send_header("Content-Disposition", 'attachment; filename="Dayline.dmg"')
            self.send_header("X-Content-Type-Options", "nosniff")
        super().end_headers()


def main():
    parser = ArgumentParser(description="Serve the Dayline landing on this Mac.")
    parser.add_argument("--port", type=int, default=8727)
    args = parser.parse_args()
    directory = Path(__file__).resolve().parents[1] / "landing"
    handler = partial(LandingHandler, directory=directory)
    with ThreadingHTTPServer(("127.0.0.1", args.port), handler) as server:
        print(f"Dayline landing: http://127.0.0.1:{server.server_port}/", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
