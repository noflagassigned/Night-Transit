"""Optional cloud preview. Serve only the exported game, never workspace files."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit
import gzip, mimetypes, os

root = Path(__file__).resolve().parents[2]/'build-v59'/'web'
files = {}
for path in root.glob('index.*'):
    if not path.is_file() or path.is_symlink():
        continue
    content = path.read_bytes()
    compact = gzip.compress(content,compresslevel=3) if path.suffix in ('.js','.wasm','.html') else None
    files['/'+path.name] = (mimetypes.guess_type(path.name)[0] or 'application/octet-stream',content,compact)
assert '/index.html' in files and '/index.wasm' in files

class Window(BaseHTTPRequestHandler):
    def response(self,body):
        route=urlsplit(self.path).path
        if route=='/': route='/index.html'
        if route not in files:
            return self.send_error(404)
        kind,data,smaller=files[route]
        self.send_response(200)
        self.send_header('Content-Type', kind)
        self.send_header('Cache-Control','private, no-cache')
        self.send_header('X-Content-Type-Options','nosniff')
        if smaller:
            self.send_header('Vary','Accept-Encoding')
            if 'gzip' in self.headers.get('Accept-Encoding',''):
                data=smaller
                self.send_header('Content-Encoding','gzip')
        self.send_header('Content-Length',str(len(data)))
        self.end_headers()
        if body:
            try: self.wfile.write(data)
            except (ConnectionResetError,BrokenPipeError): pass
    def do_HEAD(self): self.response(False)
    def do_GET(self): self.response(True)

if __name__=='__main__':
    ThreadingHTTPServer((os.environ.get('NIGHT_BIND','127.0.0.1'),3000),Window).serve_forever()
