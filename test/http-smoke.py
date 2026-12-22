import http.client
import struct
import sys
import time
import xml.etree.ElementTree as ET
from urllib.parse import quote, urlsplit


def get(origin, path, timeout):
    connection = http.client.HTTPConnection(origin.hostname, origin.port, timeout=timeout)
    try:
        connection.request('GET', path)
        response = connection.getresponse()
        return response.status, response.headers.get_content_type(), response.read()
    finally:
        connection.close()


def get_homepage(origin):
    deadline = time.monotonic() + 30
    while True:
        try:
            status, content_type, body = get(origin, '/', timeout=3)
            if status < 500:
                return status, content_type, body
            error = f'HTTP {status}'
        except (OSError, http.client.HTTPException) as exc:
            error = str(exc)
        if time.monotonic() >= deadline:
            raise RuntimeError(f'Homepage did not become ready: {error}')
        time.sleep(0.5)


def check_response(path, status, content_type, expected_type):
    if status != 200 or content_type != expected_type:
        raise RuntimeError(f'GET {path}: expected 200 {expected_type}, got {status} {content_type}')


def main(url):
    origin = urlsplit(url)
    status, content_type, body = get_homepage(origin)
    check_response('/', status, content_type, 'text/html')
    if b'<textarea' not in body or b'name="source"' not in body:
        raise RuntimeError('GET /: formula editor is missing from the HTML')
    print('Passed: home page', flush=True)

    path = '/svg/' + quote('x^2+y^2=z^2', safe='')
    status, content_type, body = get(origin, path, timeout=30)
    check_response(path, status, content_type, 'image/svg+xml')
    root = ET.fromstring(body)
    if root.tag != '{http://www.w3.org/2000/svg}svg' or not len(root):
        raise RuntimeError(f'GET {path}: expected a nonempty SVG')
    print('Passed: SVG formula', flush=True)

    path = '/png/' + quote(r'\frac{1}{1+x}', safe='')
    status, content_type, body = get(origin, path, timeout=30)
    check_response(path, status, content_type, 'image/png')
    if len(body) < 33 or body[:16] != b'\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR':
        raise RuntimeError(f'GET {path}: invalid PNG header')
    if not all(struct.unpack('>II', body[16:24])):
        raise RuntimeError(f'GET {path}: invalid PNG dimensions')
    print('Passed: PNG formula', flush=True)


if __name__ == '__main__':
    main(sys.argv[1])
