import assert from 'node:assert/strict';
import { deflateRawSync } from 'node:zlib';
const payload=deflateRawSync(String.raw`\sqrt{1+x^2}`).toString('base64url');
const fraction = encodeURIComponent(String.raw`\frac{1}{1+x}`);
const png = await fetch('http://127.0.0.1/png/' + fraction, {signal: AbortSignal.timeout(30000)});
assert.equal(png.status, 200);
assert.match(png.headers.get('content-type') ?? '', /^image\/png\b/i);
const image = Buffer.from(await png.arrayBuffer());
assert(image.length >= 33);
assert.equal(image.subarray(0, 16).toString('hex'), '89504e470d0a1a0a0000000d49484452');
assert(image.readUInt32BE(16) > 0 && image.readUInt32BE(20) > 0, 'Expected nonempty PNG dimensions');
console.log('Plain /png: OK');

for (const [type, valid] of [['png', '89504e47'], ['jpg', 'ffd8ffe0']]) {
    const url='http://127.0.0.1/'+type+'b/'+payload;
    const res=await fetch(url, {signal:AbortSignal.timeout(25000)});
    assert.equal(res.status, 200);
    const bytes=Buffer.from(await res.arrayBuffer());
    assert.equal(bytes.subarray(0,4).toString('hex'), valid);
    const cached=await fetch(url, {signal:AbortSignal.timeout(25000)});
    assert.equal(cached.status, 200);
    assert.deepEqual(Buffer.from(await cached.arrayBuffer()), bytes);
    console.log(type+': cold/cached OK');
}
