import assert from 'node:assert/strict';
import { deflateRawSync } from 'node:zlib';

// Test through Nginx on this container only; never use production as a fixture.
const origin = 'http://127.0.0.1';
const math = String.raw`\frac{1}{1+x^2}`;
const chinese = '中文排版';
const tikz = String.raw`\begin{tikzpicture}\draw (0,0) circle (1cm);\end{tikzpicture}`;
const plain = formula => '/svg/' + encodeURIComponent(formula);
const compressed = formula => '/svgb/' + deflateRawSync(formula).toString('base64url');

for (const [name, path] of [
  ['math /svg', plain(math)],
  ['equation /svg', plain('x^2+y^2=z^2')],
  ['CJK /svgb', compressed(chinese)],
  ['TikZ /svgb', compressed(tikz)],
]) {
  const response = await fetch(origin + path, { signal: AbortSignal.timeout(25000) });
  assert.equal(response.status, 200, name);
  assert.match(response.headers.get('content-type') ?? '', /^image\/svg\+xml\b/i, name);
  const svg = await response.text();
  assert.match(svg, /<svg\b[^>]*\bxmlns=["']http:\/\/www\.w3\.org\/2000\/svg["']/, name);
  assert.match(svg, /<(?:path|use|circle|ellipse|polygon|line|polyline|rect|text|image)[\s>]/, name);
  console.log(name + ': OK');
}
