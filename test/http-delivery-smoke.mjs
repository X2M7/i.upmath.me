import assert from 'node:assert/strict';

const base = 'http://127.0.0.1';
const get = (path, options = {}) => fetch(base + path,
    {signal: AbortSignal.timeout(10000), ...options});
const home = await get('/');
assert.equal(home.status, 200);
assert.match(home.headers.get('content-type') ?? '', /^text\/html\b/i);
const html = await home.text();
assert.match(html, /<textarea\b[^>]*\bname="source"/, 'The formula editor must be present');
const result = html.match(/\/latex\.js\?[0-9a-f]{16}/);
assert(result, 'The homepage must pin the generated script using its content hash');
const script = await get(result[0]);
assert.equal(script.status, 200);
const scriptBody = await script.text();
assert(scriptBody.length > 0);
assert.doesNotMatch(scriptBody, /i\.upmath\.me/, 'Generated JS must not point to upstream');
const headers = await get('/latex.js', {method: 'HEAD'});
assert.equal(headers.status, 200);
assert.match(headers.headers.get('cache-control') ?? '', /^max-age=300(?:,|$)/i);
console.log('Homepage fingerprint, renderer script and cache headers: OK');
