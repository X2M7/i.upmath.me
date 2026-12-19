import assert from 'node:assert/strict';
import { deflateRawSync } from 'node:zlib';
const payload=deflateRawSync(String.raw`\sqrt{1+x^2}`).toString('base64url');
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