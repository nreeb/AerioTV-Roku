// Media server coverage gate: every function and sub in the Plex and request server code must be
// called from a test (tests/*.test.brs). Device-only seams are instead required to have a stand-in
// in tests/support, so the fakes cannot drift from what the code calls. Exits 1 on any gap.
import { readdirSync, readFileSync } from 'node:fs';
import { posix } from 'node:path';
import { mediaServerFiles } from './media-server-files.mjs';

const { join } = posix;

const sourceFiles = mediaServerFiles();

// The files that only reach the device (registry, network, files, nodes). Tests run against fakes
// of these, so each function here must have a same-named stand-in in tests/support instead.
const seams = new Set(['source/MediaServerRegistry.brs', 'components/MediaServerHttp.brs', 'components/MediaServerNodes.brs']);

// Functions no test calls on purpose, each with the reason. Keep this short.
// Example: { someSub: 'why no test can reach it' }. Empty today: every function is called.
const allowlist = {};

const definition = /^[ \t]*(?:function|sub)[ \t]+([A-Za-z_][A-Za-z0-9_]*)/gim;
const names = (text) => [...text.matchAll(definition)].map((match) => match[1]);
const stripComments = (text) => text.split('\n').map((line) => line.replace(/'.*$/, '')).join('\n');

const tests = readdirSync('tests').filter((name) => name.endsWith('.test.brs')).map((name) => stripComments(readFileSync(join('tests', name), 'utf8'))).join('\n');
const support = readdirSync('tests/support').filter((name) => name.endsWith('.brs')).map((name) => readFileSync(join('tests/support', name), 'utf8')).join('\n');
const supportNames = new Set(names(support).map((name) => name.toLowerCase()));

const called = (name) => new RegExp(`\\b${name}\\s*\\(`, 'i').test(tests);
const gaps = [];
let total = 0;
let covered = 0;
const seen = new Set();
for (const file of sourceFiles) {
  for (const name of names(readFileSync(file, 'utf8'))) {
    total++;
    seen.add(name.toLowerCase());
    if (seams.has(file)) {
      if (supportNames.has(name.toLowerCase())) covered++;
      else gaps.push(`${file}: ${name} is a device seam with no stand-in in tests/support`);
    } else if (called(name)) {
      covered++;
    } else if (allowlist[name]) {
      covered++;
    } else {
      gaps.push(`${file}: ${name} is never called from tests/*.test.brs`);
    }
  }
}
for (const name of Object.keys(allowlist)) {
  if (!seen.has(name.toLowerCase())) gaps.push(`allowlist: ${name} is not defined in the media server code; remove it`);
  else if (called(name)) gaps.push(`allowlist: ${name} is now called from a test; remove it`);
}

console.log(`Media server coverage: ${covered} of ${total} functions in ${sourceFiles.length} files are exercised by tests.`);
for (const [name, reason] of Object.entries(allowlist)) console.log(`  allowed untested: ${name} (${reason})`);
if (gaps.length) {
  for (const gap of gaps) console.error(`  ${gap}`);
  console.error(`Media server coverage gate failed: ${gaps.length} gap(s).`);
  process.exit(1);
}
console.log('Media server coverage gate passed.');
