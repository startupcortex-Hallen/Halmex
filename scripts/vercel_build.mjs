import { execSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const outDir = path.join('.vercel', 'output');
const staticDir = path.join(outDir, 'static');
fs.rmSync(outDir, { recursive: true, force: true });
fs.mkdirSync(staticDir, { recursive: true });
execSync(`tar -xzf deploy_site.tar.gz -C "${staticDir}"`, { stdio: 'inherit' });
fs.writeFileSync(
  path.join(outDir, 'config.json'),
  JSON.stringify({
    version: 3,
    routes: [{ handle: 'filesystem' }, { src: '/(.*)', dest: '/index.html' }],
  }),
);
console.log('vercel output pronto:', staticDir);
