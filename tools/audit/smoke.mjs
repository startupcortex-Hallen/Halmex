import { chromium } from 'playwright';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dirname, '../..');

const browser = await chromium.launch({ headless: true });
const page = await browser.newPage({ viewport: { width: 1440, height: 900 }, locale: 'pt-BR' });
const errors = [];
page.on('console', (msg) => {
  if (msg.type() === 'error') errors.push(msg.text());
});
page.on('pageerror', (error) => errors.push(String(error)));

await page.goto('http://localhost:8080', { waitUntil: 'domcontentloaded', timeout: 60000 });
await page.waitForTimeout(8000);

const canvas = await page.locator('canvas').count();
const bodyText = await page.locator('body').innerText().catch(() => '');
await page.screenshot({ path: path.join(root, 'docs', 'auditoria', 'screenshots', 'app-login.png'), fullPage: true });

console.log(JSON.stringify({ canvas, title: await page.title(), bodyText: bodyText.slice(0, 500), errors }, null, 2));
await browser.close();
