// Puts everything into one file, index.html, that opens with a double-click: node build.mjs
import './check.mjs';
import { build } from 'esbuild';
import { readFileSync, writeFileSync } from 'node:fs';

const made = await build({ entryPoints: ['src/main.js'], bundle: true, minify: true, write: false, format: 'iife', target: 'es2022', legalComments: 'inline' });
const code = made.outputFiles[0].text.replaceAll('</script', '<\\/script');
writeFileSync('index.html', readFileSync('src/page.html', 'utf8').replace('/*CODE*/', () => code));
console.log('index.html', Math.round(code.length / 1024), 'KB');
