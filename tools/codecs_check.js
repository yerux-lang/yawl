// makes inputs that reach each shape of both formats, packs them and compares what the decoders give back
const fs = require('fs');
const zlib = require('zlib');
const { execFileSync } = require('child_process');
const work = process.argv[2];

let seed = 1;
const random = n => { seed = (seed * 48271) % 2147483647; return seed % n; };
const letters = 'abcdefghijklmnopqrstuvwxyzABCDEFGH0123456789 ';
const text = (length, kinds) => Array.from({ length }, () => letters[random(kinds)]).join('');
const words = ['yawl', 'server', 'route', 'handler', 'layer', 'response', 'the', 'of', 'a', 'canción', '✓'];

const inputs = ['', 'a', 'abc', 'a'.repeat(400000), 'canción árbol ✓ '.repeat(3000),
  Array.from({ length: 60000 }, () => words[random(words.length)]).join(' '),
  text(300000, letters.length),
  Array.from({ length: 80000 }, () => String.fromCodePoint([32 + random(95), 160 + random(1800), 19968 + random(20000)][random(3)])).join(''),
  JSON.stringify(Array.from({ length: 2000 }, (_, i) => ({ id: i, name: `user${i}`, ok: i % 3 === 0 })))];
for (let i = 0; i < 150; i++) inputs.push(text(random(600), 1 + random(40)));

const files = inputs.map((data, i) => { const file = `${work}/in${i}`; fs.writeFileSync(file, data); return file; });
execFileSync(`${work}/pack`, files);
let bad = 0;
for (const file of files) {
  const plain = fs.readFileSync(file);
  const decoders = [['br', packed => zlib.brotliDecompressSync(packed)]];
  if (zlib.zstdDecompressSync) decoders.push(['zst', packed => zlib.zstdDecompressSync(packed)]);
  else decoders.push(['zst', () => execFileSync('zstd', ['-dcq', `${file}.zst`], { maxBuffer: 1 << 24 })]);
  for (const [ending, decode] of decoders) {
    try {
      if (!decode(fs.readFileSync(`${file}.${ending}`)).equals(plain)) throw new Error('differs');
    } catch (problem) {
      bad++;
      console.log(`${file} (${plain.length} bytes) ${ending}: ${problem.message}`);
    }
  }
}
console.log(`codecs: ${files.length} inputs, ${bad} wrong`);
process.exit(bad === 0 ? 0 : 1);
