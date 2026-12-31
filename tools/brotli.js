// Writes name.br beside the big export files. Brotli makes the first download about a third smaller than gzip.
// Usage: node tools/brotli.js folder [the previous index.wasm.br, reused when the engine hasn't changed]
const fs = require("fs");
const path = require("path");
const zlib = require("zlib");
const [dir, old] = process.argv.slice(2);
for (const f of ["index.wasm", "index.pck", "index.js"]) {
	const raw = fs.readFileSync(path.join(dir, f));
	const out = path.join(dir, f + ".br");
	if (f === "index.wasm" && old && fs.existsSync(old) && zlib.brotliDecompressSync(fs.readFileSync(old)).equals(raw)) {
		fs.copyFileSync(old, out);
		continue;
	}
	const c = zlib.constants;
	fs.writeFileSync(out, zlib.brotliCompressSync(raw, { params: { [c.BROTLI_PARAM_QUALITY]: 11, [c.BROTLI_PARAM_LGWIN]: 24, [c.BROTLI_PARAM_SIZE_HINT]: raw.length } }));
}
