import { chromium } from 'playwright';
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, '../..');
const OUT = path.join(ROOT, 'docs', 'auditoria');
const DESKTOP = path.join(OUT, 'screenshots', 'desktop');
const MOBILE = path.join(OUT, 'screenshots', 'mobile');
const HTML = path.join(OUT, 'html');
const NETWORK = path.join(OUT, 'network');

const ROUTES = [
  '/',
  '/dashboard',
  '/produtos',
  '/produtos/novo',
  '/vendas',
  '/vendas/nova',
  '/fiado',
  '/fiado/novo',
  '/clientes',
  '/compras',
  '/financeiro',
  '/metas',
  '/ordem-de-servico',
  '/ordem-de-servico/nova',
  '/garantias',
  '/documentos',
  '/monitoramento',
  '/monitoramento/melhores-oportunidades',
  '/monitoramento/ultimas-oportunidades',
  '/oportunidades',
  '/repasses',
  '/buscas-programadas',
  '/buscas-programadas/nova',
  '/ferramentas/validador-imei',
  '/ferramentas/validador-imei/historico',
  '/relatorio',
  '/calculadora',
  '/minha-loja',
  '/anuncios/otimizar',
  '/anuncios/otimizar/novo',
  '/marketplace',
  '/assinatura',
  '/configuracoes',
  '/notificacoes',
  '/indicacoes',
  '/suporte',
  '/admin',
  '/planos',
  '/como-usar',
  '/termos',
  '/politica-de-privacidade'
];

const MOBILE_ROUTES = [
  '/',
  '/produtos',
  '/vendas',
  '/fiado',
  '/ordem-de-servico',
  '/buscas-programadas',
  '/monitoramento',
  '/configuracoes'
];

async function dismissDialogs(page) {
  for (const label of ['Agora não', 'Agora nao', 'Fechar', 'Entendi']) {
    const button = page.getByRole('button', { name: label, exact: true });
    if (await button.isVisible().catch(() => false)) {
      await button.click({ timeout: 2000 }).catch(() => {});
      await page.waitForTimeout(400);
    }
  }
  await page.keyboard.press('Escape').catch(() => {});
  await page.waitForTimeout(300);
}

function parseEnv(text) {
  const env = {};
  for (const rawLine of text.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;
    const eq = line.indexOf('=');
    if (eq === -1) continue;
    const key = line.slice(0, eq).trim();
    let value = line.slice(eq + 1).trim();
    if ((value.startsWith('"') && value.endsWith('"')) || (value.startsWith("'") && value.endsWith("'"))) {
      value = value.slice(1, -1);
    }
    env[key] = value;
  }
  return env;
}

function slug(route) {
  if (route === '/') return 'root';
  return route.replace(/^\//, '').replace(/[^a-zA-Z0-9]+/g, '-').replace(/-+$/g, '') || 'root';
}

async function ensureDirs() {
  for (const dir of [DESKTOP, MOBILE, HTML, NETWORK]) {
    await fs.mkdir(dir, { recursive: true });
  }
}

async function login(page, baseUrl, email, password) {
  await page.goto(`${baseUrl}/sign-in`, { waitUntil: 'domcontentloaded', timeout: 45000 });
  await page.waitForTimeout(1500);
  await page.fill('input#email', email);
  await page.fill('input#password', password);
  await page.click('button[type="submit"]');
  await page.waitForTimeout(6000);
  await dismissDialogs(page);
  return page.url();
}

async function capture(page, route, baseUrl, viewportName) {
  const name = slug(route);
  const network = [];
  const consoleErrors = [];

  const onRequest = (request) => {
    const type = request.resourceType();
    if (!['xhr', 'fetch', 'document'].includes(type)) return;
    const url = request.url();
    if (url.startsWith('data:') || url.includes('supabase.co/auth/v1/token')) return;
    network.push({
      method: request.method(),
      type,
      url,
      postData: request.postData()?.slice(0, 500) ?? null
    });
  };

  const onResponse = (response) => {
    const request = response.request();
    if (!['xhr', 'fetch', 'document'].includes(request.resourceType())) return;
    const url = response.url();
    if (url.startsWith('data:') || url.includes('supabase.co/auth/v1/token')) return;
    const entry = network.find((item) => item.url === url && !item.status);
    if (entry) entry.status = response.status();
  };

  const onConsole = (msg) => {
    if (msg.type() === 'error') consoleErrors.push(msg.text().slice(0, 1000));
  };

  page.on('request', onRequest);
  page.on('response', onResponse);
  page.on('console', onConsole);

  const target = `${baseUrl}${route}`;
  let finalUrl = target;
  let title = '';
  let bodyText = '';
  let error = null;

  try {
    await page.goto(target, { waitUntil: 'domcontentloaded', timeout: 45000 });
    await page.waitForTimeout(2500);
    await dismissDialogs(page);
    finalUrl = page.url();
    title = await page.title().catch(() => '');
    bodyText = (await page.locator('body').innerText({ timeout: 5000 }).catch(() => '')).slice(0, 4000);
  } catch (err) {
    error = String(err).slice(0, 1000);
  }

  await page.screenshot({ path: path.join(viewportName === 'desktop' ? DESKTOP : MOBILE, `${name}.png`), fullPage: true }).catch(() => {});
  const html = await page.content().catch(() => '');
  await fs.writeFile(path.join(HTML, `${name}.html`), html, 'utf8');
  await fs.writeFile(path.join(NETWORK, `${name}.json`), JSON.stringify({ route, finalUrl, network, consoleErrors }, null, 2), 'utf8');

  page.off('request', onRequest);
  page.off('response', onResponse);
  page.off('console', onConsole);

  return {
    route,
    finalUrl,
    title,
    error,
    consoleErrors,
    requestCount: network.length,
    bodyPreview: bodyText.slice(0, 800)
  };
}

async function main() {
  const envText = await fs.readFile(path.join(ROOT, '.env.audit'), 'utf8');
  const env = parseEnv(envText);
  const baseUrl = env.BRIQUEPRO_BASE_URL || 'https://www.briquepro.com.br';
  const email = env.BRIQUEPRO_AUDIT_EMAIL;
  const password = env.BRIQUEPRO_AUDIT_PASSWORD;

  if (!email || !password) {
    throw new Error('Defina BRIQUEPRO_AUDIT_EMAIL e BRIQUEPRO_AUDIT_PASSWORD em .env.audit');
  }

  await ensureDirs();

  const browser = await chromium.launch({ headless: true });
  const context = await browser.newContext({
    viewport: { width: 1440, height: 900 },
    locale: 'pt-BR',
    timezoneId: 'America/Sao_Paulo'
  });
  const page = await context.newPage();

  const loginUrl = await login(page, baseUrl, email, password);
  await page.screenshot({ path: path.join(DESKTOP, '00-pos-login.png'), fullPage: true });
  await context.storageState({ path: path.join(OUT, 'auth.json') });

  const results = [];
  results.push({
    route: '/sign-in',
    finalUrl: loginUrl,
    title: await page.title().catch(() => ''),
    error: null,
    consoleErrors: [],
    requestCount: 0,
    bodyPreview: (await page.locator('body').innerText().catch(() => '')).slice(0, 800)
  });

  for (const route of ROUTES) {
    const result = await capture(page, route, baseUrl, 'desktop');
    results.push(result);
    console.log(`${route} -> ${result.finalUrl} (${result.error ? 'ERRO' : 'ok'})`);
  }

  await context.close();

  const mobileContext = await browser.newContext({
    viewport: { width: 390, height: 844 },
    locale: 'pt-BR',
    timezoneId: 'America/Sao_Paulo',
    storageState: path.join(OUT, 'auth.json')
  });
  const mobilePage = await mobileContext.newPage();
  for (const route of MOBILE_ROUTES) {
    const result = await capture(mobilePage, route, baseUrl, 'mobile');
    results.push({ ...result, route: `${route} (mobile)` });
    console.log(`${route} (mobile) -> ${result.finalUrl} (${result.error ? 'ERRO' : 'ok'})`);
  }
  await mobileContext.close();
  await browser.close();

  await fs.writeFile(path.join(OUT, 'audit-summary.json'), JSON.stringify(results, null, 2), 'utf8');
  console.log(`Auditoria concluída: ${results.length} capturas.`);
}

main().catch((err) => {
  console.error(err);
  process.exitCode = 1;
});
