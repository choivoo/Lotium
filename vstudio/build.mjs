import { build } from 'esbuild'; import { readFileSync, writeFileSync } from 'fs';
await build({ entryPoints: ['src/main.js'], bundle: true, minify: true, format: 'esm', target: ['es2020', 'safari15'], outfile: 'public/app.js' });
writeFileSync('public/licenses.txt', 'three.js (MIT)\n\n' + readFileSync('node_modules/three/LICENSE', 'utf8') + '\n\nMediaPipe Tasks Vision 및 모델 (Apache License 2.0)\nhttps://www.apache.org/licenses/LICENSE-2.0\n');
