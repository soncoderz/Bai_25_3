const fs = require('fs/promises');
const path = require('path');
const http = require('http');
const mongoose = require('mongoose');

const app = require('../app');

const PORT = 3102;
const ROOT_DIR = path.resolve(__dirname, '..');
const DATA_DIR = path.join(ROOT_DIR, 'docs', 'report-data');
const PAGE_DIR = path.join(ROOT_DIR, 'docs', 'report-pages');
const DATA_FILE = path.join(DATA_DIR, 'inventory-demo-run.json');
const INDEX_FILE = path.join(PAGE_DIR, 'index.html');

function escapeHtml(value) {
  return String(value)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function slugifyTitle(value) {
  return value
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
}

function prettyJson(value) {
  if (typeof value === 'undefined') {
    return '';
  }

  return JSON.stringify(value, null, 2);
}

function methodColor(method) {
  switch (method) {
    case 'GET':
      return '#18a957';
    case 'POST':
      return '#ff6c37';
    case 'PUT':
      return '#0f83ff';
    case 'DELETE':
      return '#e53935';
    default:
      return '#5b6470';
  }
}

async function ensureDirectories() {
  await fs.mkdir(DATA_DIR, { recursive: true });
  await fs.mkdir(PAGE_DIR, { recursive: true });
}

async function startServer() {
  const server = http.createServer(app);

  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(PORT, resolve);
  });

  return server;
}

async function closeServer(server) {
  await new Promise((resolve, reject) => {
    server.close((error) => {
      if (error) {
        reject(error);
        return;
      }

      resolve();
    });
  });
}

async function apiRequest(baseUrl, method, endpoint, body) {
  const response = await fetch(`${baseUrl}${endpoint}`, {
    method,
    headers: body ? { 'Content-Type': 'application/json' } : {},
    body: body ? JSON.stringify(body) : undefined
  });

  const text = await response.text();
  let jsonBody = null;

  if (text) {
    try {
      jsonBody = JSON.parse(text);
    } catch (error) {
      jsonBody = text;
    }
  }

  if (!response.ok) {
    throw new Error(`${method} ${endpoint} failed with status ${response.status}: ${text}`);
  }

  return {
    status: response.status,
    body: jsonBody
  };
}

function buildPage(step) {
  const requestBody = step.requestBody ? prettyJson(step.requestBody) : '// No request body';
  const responseBody = prettyJson(step.responseBody);
  const color = methodColor(step.method);

  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>${escapeHtml(step.title)}</title>
  <style>
    :root {
      --ink: #19202a;
      --muted: #5f6b7a;
      --line: #d9dde5;
      --panel: #ffffff;
      --panel-soft: #f6f7fb;
      --accent: ${color};
      --bg-a: #fff3ec;
      --bg-b: #f4f8ff;
    }

    * {
      box-sizing: border-box;
    }

    body {
      margin: 0;
      font-family: "Segoe UI", Tahoma, Geneva, Verdana, sans-serif;
      color: var(--ink);
      background:
        radial-gradient(circle at top left, rgba(255, 108, 55, 0.22), transparent 32%),
        radial-gradient(circle at bottom right, rgba(15, 131, 255, 0.18), transparent 28%),
        linear-gradient(135deg, var(--bg-a), var(--bg-b));
    }

    .frame {
      width: 1400px;
      min-height: 900px;
      margin: 0 auto;
      padding: 32px;
    }

    .topbar {
      display: flex;
      justify-content: space-between;
      align-items: center;
      margin-bottom: 24px;
      padding: 18px 22px;
      background: rgba(255, 255, 255, 0.72);
      border: 1px solid rgba(255, 255, 255, 0.85);
      border-radius: 24px;
      backdrop-filter: blur(16px);
      box-shadow: 0 18px 60px rgba(26, 36, 52, 0.08);
    }

    .brand {
      display: flex;
      gap: 14px;
      align-items: center;
      font-weight: 700;
      font-size: 28px;
    }

    .brand-mark {
      width: 18px;
      height: 18px;
      border-radius: 999px;
      background: var(--accent);
      box-shadow: 0 0 0 10px rgba(255, 108, 55, 0.14);
    }

    .subtitle {
      font-size: 15px;
      color: var(--muted);
    }

    .title-card {
      margin-bottom: 20px;
      padding: 24px 28px;
      border-radius: 28px;
      background: linear-gradient(145deg, rgba(255,255,255,0.92), rgba(255,255,255,0.74));
      box-shadow: 0 22px 70px rgba(26, 36, 52, 0.12);
      border: 1px solid rgba(255, 255, 255, 0.9);
    }

    .title-card h1 {
      margin: 0 0 10px;
      font-size: 34px;
      line-height: 1.15;
    }

    .request-line {
      display: flex;
      align-items: center;
      gap: 16px;
      font-size: 16px;
      color: var(--muted);
      word-break: break-all;
    }

    .method {
      flex: 0 0 auto;
      padding: 8px 14px;
      border-radius: 999px;
      color: #fff;
      background: var(--accent);
      font-weight: 700;
      letter-spacing: 0.04em;
    }

    .panels {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 20px;
    }

    .panel {
      border-radius: 28px;
      overflow: hidden;
      background: var(--panel);
      border: 1px solid var(--line);
      box-shadow: 0 18px 60px rgba(26, 36, 52, 0.1);
    }

    .panel-head {
      display: flex;
      justify-content: space-between;
      align-items: center;
      padding: 18px 22px;
      background: var(--panel-soft);
      border-bottom: 1px solid var(--line);
      font-weight: 700;
    }

    .status {
      color: var(--accent);
    }

    pre {
      margin: 0;
      padding: 22px;
      min-height: 620px;
      font-size: 15px;
      line-height: 1.52;
      white-space: pre-wrap;
      word-break: break-word;
      color: #0d1b2a;
      background:
        linear-gradient(180deg, rgba(255,255,255,0.98), rgba(247,249,252,0.98));
    }
  </style>
</head>
<body>
  <div class="frame">
    <div class="topbar">
      <div class="brand">
        <span class="brand-mark"></span>
        <span>Postman Inventory Demo</span>
      </div>
      <div class="subtitle">Generated from live API responses</div>
    </div>
    <div class="title-card">
      <h1>${escapeHtml(step.title)}</h1>
      <div class="request-line">
        <span class="method">${escapeHtml(step.method)}</span>
        <span>${escapeHtml(step.url)}</span>
      </div>
    </div>
    <div class="panels">
      <section class="panel">
        <div class="panel-head">
          <span>Request Body</span>
          <span>${step.requestBody ? 'application/json' : 'empty'}</span>
        </div>
        <pre>${escapeHtml(requestBody)}</pre>
      </section>
      <section class="panel">
        <div class="panel-head">
          <span>Response Body</span>
          <span class="status">HTTP ${escapeHtml(step.status)}</span>
        </div>
        <pre>${escapeHtml(responseBody)}</pre>
      </section>
    </div>
  </div>
</body>
</html>`;
}

async function writePages(manifest) {
  const links = [];

  for (const step of manifest.steps) {
    const fileName = `${slugifyTitle(step.title)}.html`;
    const filePath = path.join(PAGE_DIR, fileName);
    await fs.writeFile(filePath, buildPage(step), 'utf8');
    step.pageFile = fileName;
    links.push(`<li><a href="./${encodeURI(fileName)}">${escapeHtml(step.title)}</a></li>`);
  }

  const indexHtml = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Inventory Report Pages</title>
  <style>
    body {
      margin: 0;
      padding: 48px;
      font-family: "Segoe UI", Tahoma, Geneva, Verdana, sans-serif;
      background: linear-gradient(135deg, #fff4ec, #f2f7ff);
      color: #19202a;
    }

    .card {
      max-width: 960px;
      padding: 32px 36px;
      border-radius: 28px;
      background: rgba(255, 255, 255, 0.92);
      box-shadow: 0 22px 70px rgba(26, 36, 52, 0.12);
    }

    h1 {
      margin-top: 0;
    }

    ul {
      line-height: 1.9;
      font-size: 18px;
    }

    a {
      color: #0f83ff;
      text-decoration: none;
    }
  </style>
</head>
<body>
  <div class="card">
    <h1>Inventory Report Pages</h1>
    <p>Generated at ${escapeHtml(manifest.generatedAt)}</p>
    <ul>${links.join('')}</ul>
  </div>
</body>
</html>`;

  await fs.writeFile(INDEX_FILE, indexHtml, 'utf8');
}

async function runDemo() {
  const baseUrl = `http://localhost:${PORT}`;
  const stamp = new Date().toISOString().replace(/[-:.TZ]/g, '').slice(0, 14);
  const steps = [];

  async function recordStep(title, method, endpoint, requestBody) {
    const result = await apiRequest(baseUrl, method, endpoint, requestBody);
    const step = {
      title,
      method,
      url: `${baseUrl}${endpoint}`,
      status: result.status,
      requestBody: requestBody || null,
      responseBody: result.body
    };

    steps.push(step);
    return result.body;
  }

  const category = await recordStep('1. Create Category', 'POST', '/api/v1/categories', {
    name: `Inventory Report Category ${stamp}`,
    image: 'https://example.com/category.png'
  });

  const product = await recordStep('2. Create Product', 'POST', '/api/v1/products', {
    title: `Inventory Report Product ${stamp}`,
    price: 120,
    description: 'San pham test inventory de dua vao bao cao',
    images: ['https://example.com/product.png'],
    category: category._id
  });

  const inventories = await recordStep('3. Get All Inventories', 'GET', '/api/v1/inventories');
  const inventory = inventories.find((item) => item.product && item.product._id === product._id);

  if (!inventory) {
    throw new Error('Inventory was not created automatically for the new product');
  }

  await recordStep('4. Get Inventory By ID', 'GET', `/api/v1/inventories/${inventory._id}`);
  await recordStep('5. Add Stock', 'POST', '/api/v1/inventories/add-stock', {
    product: product._id,
    quantity: 10
  });
  await recordStep('6. Remove Stock', 'POST', '/api/v1/inventories/remove-stock', {
    product: product._id,
    quantity: 2
  });
  await recordStep('7. Reservation', 'POST', '/api/v1/inventories/reservation', {
    product: product._id,
    quantity: 5
  });
  await recordStep('8. Sold', 'POST', '/api/v1/inventories/sold', {
    product: product._id,
    quantity: 3
  });

  return {
    generatedAt: new Date().toISOString(),
    baseUrl,
    categoryId: category._id,
    productId: product._id,
    inventoryId: inventory._id,
    steps
  };
}

async function main() {
  await ensureDirectories();
  const server = await startServer();

  try {
    const manifest = await runDemo();
    await writePages(manifest);
    await fs.writeFile(DATA_FILE, JSON.stringify(manifest, null, 2), 'utf8');
    console.log(JSON.stringify({
      dataFile: path.relative(ROOT_DIR, DATA_FILE),
      indexFile: path.relative(ROOT_DIR, INDEX_FILE),
      stepPages: manifest.steps.map((step) => step.pageFile)
    }, null, 2));
  } finally {
    await closeServer(server);
    await mongoose.disconnect();
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
