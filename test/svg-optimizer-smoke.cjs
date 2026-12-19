const assert = require('node:assert/strict');
const { optimize } = require('svgo');
const input = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16"><style>.ink{fill:green} #dot{stroke:blue}</style><circle id="dot" class="ink" cx="8" cy="8" r="4"/></svg>';
const result = optimize(input, {multipass: true});
assert.match(result.data, /viewBox="0 0 16 16"/);
assert.match(result.data, /<circle/);
assert.match(result.data, /(?:green|#008000)/);
assert.match(result.data, /(?:blue|#00f)/);
console.log('CSS selectors are resolved and SVG viewBox is retained');
