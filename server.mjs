#!/usr/bin/env node
/**
 * PROTOGRID — Zero-dependency local HTML prototype workbench server
 * Scans a workspace directory for local HTML prototypes, organizes them by
 * requirement/feature group, supports creating custom groups, drag-and-drop
 * mounting of new HTML files, archiving/pinning, cached headless Chrome PNG
 * thumbnails for 60fps gallery scrolling, and safe localhost serving.
 */

import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { execFile } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// Parse optional CLI flags: --dir <path> --port <number>
function parseArgs(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if ((a === '--dir' || a === '-d') && argv[i + 1]) {
      out.dir = argv[++i];
    } else if ((a === '--port' || a === '-p') && argv[i + 1]) {
      out.port = Number(argv[++i]);
    } else if (a === '--help' || a === '-h') {
      out.help = true;
    }
  }
  return out;
}

const cli = parseArgs(process.argv.slice(2));
if (cli.help) {
  console.log(`PROTOGRID — Local HTML Prototype Workbench

Usage:
  node server.mjs [--dir <workspace_path>] [--port <port>]

Options:
  -d, --dir   Directory to scan for .html prototypes (default: current working directory)
  -p, --port  Local HTTP port (default: 38420)
  -h, --help  Show this help message
`);
  process.exit(0);
}

const HUB_DIR = __dirname;
const STANDALONE = process.env.PROTOGRID_STANDALONE === '1';
const WORKSPACE_ROOT = path.resolve(
  cli.dir ||
  process.env.PROTOGRID_WORKSPACE_ROOT ||
  (STANDALONE ? process.cwd() : process.cwd())
);
const DATA_DIR = path.resolve(
  process.env.PROTOGRID_DATA_DIR || path.join(HUB_DIR, 'data')
);
const THUMBS_DIR = path.join(DATA_DIR, 'thumbs');
const IMPORTED_DIR = path.resolve(
  process.env.PROTOGRID_IMPORTED_DIR || path.join(WORKSPACE_ROOT, 'imported')
);
const PUBLIC_DIR = path.join(HUB_DIR, 'public');
const REGISTRY_PATH = path.join(DATA_DIR, 'registry.json');
const PORT = Number(cli.port || process.env.PROTOGRID_PORT || process.env.PORT || 38420);
const HOST = '127.0.0.1';

fs.mkdirSync(WORKSPACE_ROOT, { recursive: true });
fs.mkdirSync(DATA_DIR, { recursive: true });
fs.mkdirSync(THUMBS_DIR, { recursive: true });
fs.mkdirSync(IMPORTED_DIR, { recursive: true });

// Headless Chrome thumbnail generator (queue max 2 concurrent workers)
const CHROME_CANDIDATES = [
  process.env.PROTOGRID_CHROME_BIN,
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/Applications/Chromium.app/Contents/MacOS/Chromium',
  '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge',
  '/usr/bin/google-chrome',
  '/usr/bin/chromium',
  '/usr/bin/chromium-browser'
].filter(Boolean);
const CHROME_BIN = CHROME_CANDIDATES.find(p => fs.existsSync(p)) || null;
const thumbInFlight = new Map();
const thumbQueue = [];
let thumbActive = 0;
const MAX_THUMB_WORKERS = 2;

function pumpThumbQueue() {
  while (thumbActive < MAX_THUMB_WORKERS && thumbQueue.length > 0) {
    const job = thumbQueue.shift();
    thumbActive++;
    execFile(
      CHROME_BIN,
      [
        '--headless=new',
        '--disable-gpu',
        '--hide-scrollbars',
        '--window-size=1280,800',
        '--force-device-scale-factor=1',
        '--virtual-time-budget=2200',
        `--screenshot=${job.outPath}`,
        job.url
      ],
      { timeout: 15000 },
      err => {
        thumbActive--;
        const ok = !err && fs.existsSync(job.outPath) && fs.statSync(job.outPath).size > 500;
        job.resolve(ok ? job.outPath : null);
        pumpThumbQueue();
      }
    );
  }
}

function getOrBuildThumb(item) {
  const verHash = crypto
    .createHash('sha1')
    .update(`${item.relPath}:${Math.floor(item.mtimeMs)}`)
    .digest('hex')
    .slice(0, 16);
  const outPath = path.join(THUMBS_DIR, `${verHash}.png`);
  if (fs.existsSync(outPath) && fs.statSync(outPath).size > 500) {
    return Promise.resolve(outPath);
  }
  if (!CHROME_BIN) return Promise.resolve(null);
  if (thumbInFlight.has(verHash)) return thumbInFlight.get(verHash);

  const p = new Promise(resolve => {
    thumbQueue.push({
      url: `http://${HOST}:${PORT}${item.serveUrl}`,
      outPath,
      resolve: result => {
        thumbInFlight.delete(verHash);
        resolve(result);
      }
    });
    pumpThumbQueue();
  });
  thumbInFlight.set(verHash, p);
  return p;
}

const DEFAULT_GROUPS = [
  {
    id: 'req-default',
    name: '默认原型库',
    priority: 'P0',
    owner: 'Workspace',
    description: '工作区扫描或直接拖入的本地 .html 交互原型',
    builtin: true,
    order: 10
  },
  {
    id: 'req-review',
    name: '交互评审',
    priority: 'P1',
    owner: 'Review',
    description: '待评审与演示的高保真交互原型',
    builtin: true,
    order: 20
  },
  {
    id: 'req-drafts',
    name: '临时草稿',
    priority: '草稿',
    owner: 'Drafts',
    description: '实验性页面与中间产物',
    builtin: true,
    order: 90
  }
];

function stableId(relPath) {
  return 'h_' + crypto.createHash('sha1').update(relPath).digest('hex').slice(0, 12);
}

function loadRegistry() {
  if (!fs.existsSync(REGISTRY_PATH)) {
    const init = {
      version: 1,
      groups: [...DEFAULT_GROUPS],
      items: {}
    };
    saveRegistry(init);
    return init;
  }
  try {
    const parsed = JSON.parse(fs.readFileSync(REGISTRY_PATH, 'utf-8'));
    if (!Array.isArray(parsed.groups)) parsed.groups = [...DEFAULT_GROUPS];
    if (!parsed.items || typeof parsed.items !== 'object') parsed.items = {};
    const existingIds = new Set(parsed.groups.map(g => g.id));
    for (const dg of DEFAULT_GROUPS) {
      if (!existingIds.has(dg.id)) parsed.groups.push(dg);
    }
    return parsed;
  } catch {
    return { version: 1, groups: [...DEFAULT_GROUPS], items: {} };
  }
}

function saveRegistry(reg) {
  fs.writeFileSync(REGISTRY_PATH, JSON.stringify(reg, null, 2), 'utf-8');
}

function inferDefaultMeta(relPath) {
  const name = path.basename(relPath);
  const lower = relPath.toLowerCase();

  if (relPath.startsWith('imported/')) {
    const parts = relPath.split('/');
    return {
      groupId: parts[1] || 'req-default',
      badge: 'MOUNTED',
      defaultArchived: false,
      title: name.replace(/\.html?$/i, '')
    };
  }
  if (lower.includes('/draft') || lower.includes('/scratch/')) {
    return {
      groupId: 'req-drafts',
      badge: 'DRAFT',
      defaultArchived: false,
      title: name.replace(/\.html?$/i, '')
    };
  }
  return {
    groupId: 'req-default',
    badge: 'HTML',
    defaultArchived: false,
    title: name.replace(/\.html?$/i, '')
  };
}

function scanWorkspaceHtmls() {
  const results = [];
  const IGNORE_DIRS = new Set([
    '.git',
    'node_modules',
    '.DS_Store',
    'dist',
    '.vercel',
    'data',
    'macos',
    'assets'
  ]);
  const hubPublicAbs = path.resolve(PUBLIC_DIR);

  function walk(dir) {
    let entries;
    try {
      entries = fs.readdirSync(dir, { withFileTypes: true });
    } catch {
      return;
    }
    for (const ent of entries) {
      if (IGNORE_DIRS.has(ent.name)) continue;
      if (ent.name.startsWith('.') || ent.name.endsWith('.app')) continue;
      const full = path.join(dir, ent.name);
      // Avoid scanning PROTOGRID's own frontend shell if workspace == repo root
      if (path.resolve(full) === path.join(hubPublicAbs, 'index.html')) continue;
      const rel = path.relative(WORKSPACE_ROOT, full).split(path.sep).join('/');

      if (ent.isDirectory()) {
        walk(full);
      } else if (ent.isFile() && /\.html?$/i.test(ent.name)) {
        let stat;
        try {
          stat = fs.statSync(full);
        } catch {
          continue;
        }
        results.push({
          relPath: rel,
          absPath: full,
          fileName: ent.name,
          size: stat.size,
          mtimeMs: stat.mtimeMs
        });
      }
    }
  }

  walk(WORKSPACE_ROOT);
  return results;
}

function buildState() {
  const reg = loadRegistry();
  const scanned = scanWorkspaceHtmls();
  const groupIdSet = new Set(reg.groups.map(g => g.id));
  const fallbackGroupId = reg.groups[0]?.id || 'req-default';

  let changed = false;
  const items = scanned.map(f => {
    const inferred = inferDefaultMeta(f.relPath);
    let override = reg.items[f.relPath];
    if (!override) {
      override = {
        groupId: groupIdSet.has(inferred.groupId) ? inferred.groupId : fallbackGroupId,
        title: inferred.title,
        badge: inferred.badge,
        archived: inferred.defaultArchived,
        pinned: false,
        note: '',
        imported: f.relPath.startsWith('imported/')
      };
      reg.items[f.relPath] = override;
      changed = true;
    } else if (!groupIdSet.has(override.groupId)) {
      override.groupId = fallbackGroupId;
      changed = true;
    }

    return {
      id: stableId(f.relPath),
      relPath: f.relPath,
      absPath: f.absPath,
      fileName: f.fileName,
      size: f.size,
      mtimeMs: f.mtimeMs,
      groupId: override.groupId,
      title: override.title || inferred.title,
      badge: override.badge || inferred.badge,
      archived: Boolean(override.archived),
      pinned: Boolean(override.pinned),
      note: override.note || '',
      imported: Boolean(override.imported || f.relPath.startsWith('imported/')),
      serveUrl: `/serve/${f.relPath.split('/').map(encodeURIComponent).join('/')}`,
      thumbUrl: `/api/thumb/${stableId(f.relPath)}?m=${Math.floor(f.mtimeMs)}`
    };
  });

  if (changed) saveRegistry(reg);

  items.sort((a, b) => {
    if (a.pinned !== b.pinned) return a.pinned ? -1 : 1;
    return b.mtimeMs - a.mtimeMs;
  });

  const groups = [...reg.groups].sort((a, b) => (a.order || 50) - (b.order || 50));

  return {
    mode: 'local',
    workspaceRoot: WORKSPACE_ROOT,
    serverUrl: `http://${HOST}:${PORT}`,
    groups,
    items
  };
}

function findItemById(state, id) {
  return state.items.find(x => x.id === id);
}

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.htm': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.gif': 'image/gif',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.ttf': 'font/ttf',
  '.pdf': 'application/pdf'
};

function sendJson(res, status, data) {
  const body = JSON.stringify(data);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store'
  });
  res.end(body);
}

function readBody(req, maxBytes = 60 * 1024 * 1024) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;
    req.on('data', chunk => {
      total += chunk.length;
      if (total > maxBytes) {
        reject(new Error('Payload too large'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      try {
        const raw = Buffer.concat(chunks).toString('utf-8');
        resolve(raw ? JSON.parse(raw) : {});
      } catch (e) {
        reject(e);
      }
    });
    req.on('error', reject);
  });
}

function safeResolve(baseDir, relParts) {
  const target = path.resolve(baseDir, ...relParts);
  const baseWithSep = baseDir.endsWith(path.sep) ? baseDir : baseDir + path.sep;
  if (target !== baseDir && !target.startsWith(baseWithSep)) {
    return null;
  }
  return target;
}

function sanitizeFileName(name) {
  const base = path.basename(name || 'untitled.html').replace(/[\\/:*?"<>|]/g, '_').trim();
  if (!base) return 'untitled.html';
  return /\.html?$/i.test(base) ? base : `${base}.html`;
}

function openExternalTarget(target, reveal = false) {
  const plat = process.platform;
  if (plat === 'darwin') {
    execFile('/usr/bin/open', reveal ? ['-R', target] : [target], () => {});
  } else if (plat === 'win32') {
    if (reveal) execFile('explorer.exe', [`/select,${target}`], () => {});
    else execFile('cmd.exe', ['/c', 'start', '', target], () => {});
  } else {
    execFile('xdg-open', [reveal ? path.dirname(target) : target], () => {});
  }
}

const server = http.createServer(async (req, res) => {
  try {
    const parsedUrl = new URL(req.url, `http://${HOST}:${PORT}`);
    const pathname = parsedUrl.pathname;

    if (req.method === 'GET' && pathname === '/api/health') {
      return sendJson(res, 200, { ok: true, mode: 'local', port: PORT, workspaceRoot: WORKSPACE_ROOT });
    }

    if (req.method === 'GET' && pathname.startsWith('/api/thumb/')) {
      const itemId = decodeURIComponent(pathname.slice('/api/thumb/'.length));
      const st = buildState();
      const found = findItemById(st, itemId);
      if (!found) {
        res.writeHead(404);
        res.end();
        return;
      }
      const thumbPath = await getOrBuildThumb(found);
      if (!thumbPath) {
        res.writeHead(204);
        res.end();
        return;
      }
      res.writeHead(200, {
        'Content-Type': 'image/png',
        'Cache-Control': 'public, max-age=86400'
      });
      fs.createReadStream(thumbPath).pipe(res);
      return;
    }

    if (req.method === 'GET' && pathname === '/api/state') {
      return sendJson(res, 200, buildState());
    }

    if (req.method === 'POST' && pathname === '/api/rescan') {
      return sendJson(res, 200, buildState());
    }

    if (req.method === 'POST' && pathname === '/api/groups') {
      const body = await readBody(req);
      const name = String(body.name || '').trim();
      if (!name) return sendJson(res, 400, { error: '需求分组名称不能为空' });

      const reg = loadRegistry();
      const id = 'req-custom-' + Date.now().toString(36);
      const maxOrder = reg.groups.reduce((m, g) => Math.max(m, g.order || 50), 50);
      const group = {
        id,
        name,
        priority: String(body.priority || 'P1').trim().slice(0, 12),
        owner: String(body.owner || 'Owner').trim().slice(0, 24),
        description: String(body.description || '').trim().slice(0, 200),
        builtin: false,
        order: maxOrder + 5
      };
      reg.groups.push(group);
      saveRegistry(reg);
      return sendJson(res, 201, { group, state: buildState() });
    }

    if (pathname.startsWith('/api/groups/')) {
      const gid = decodeURIComponent(pathname.slice('/api/groups/'.length));
      const reg = loadRegistry();
      const idx = reg.groups.findIndex(g => g.id === gid);
      if (idx === -1) return sendJson(res, 404, { error: '分组不存在' });

      if (req.method === 'PATCH') {
        const body = await readBody(req);
        if (body.name !== undefined && String(body.name).trim()) {
          reg.groups[idx].name = String(body.name).trim();
        }
        if (body.priority !== undefined) reg.groups[idx].priority = String(body.priority).trim().slice(0, 12);
        if (body.owner !== undefined) reg.groups[idx].owner = String(body.owner).trim().slice(0, 24);
        if (body.description !== undefined) reg.groups[idx].description = String(body.description).trim().slice(0, 200);
        saveRegistry(reg);
        return sendJson(res, 200, { group: reg.groups[idx], state: buildState() });
      }

      if (req.method === 'DELETE') {
        if (reg.groups[idx].builtin) {
          return sendJson(res, 400, { error: '内置需求分组不可删除，支持重命名编辑' });
        }
        const fallbackId = reg.groups.find(g => g.id !== gid)?.id || 'req-default';
        for (const k of Object.keys(reg.items)) {
          if (reg.items[k].groupId === gid) reg.items[k].groupId = fallbackId;
        }
        reg.groups.splice(idx, 1);
        saveRegistry(reg);
        return sendJson(res, 200, { state: buildState() });
      }
    }

    if (req.method === 'PATCH' && pathname.startsWith('/api/items/')) {
      const itemId = decodeURIComponent(pathname.slice('/api/items/'.length));
      const st = buildState();
      const found = findItemById(st, itemId);
      if (!found) return sendJson(res, 404, { error: 'HTML 文件不存在' });

      const body = await readBody(req);
      const reg = loadRegistry();
      const cur = reg.items[found.relPath] || {};

      if (body.groupId !== undefined) {
        if (!reg.groups.some(g => g.id === body.groupId)) {
          return sendJson(res, 400, { error: '目标需求分组不存在' });
        }
        cur.groupId = body.groupId;
      }
      if (body.title !== undefined && String(body.title).trim()) cur.title = String(body.title).trim();
      if (body.badge !== undefined) cur.badge = String(body.badge).trim().slice(0, 20);
      if (body.archived !== undefined) cur.archived = Boolean(body.archived);
      if (body.pinned !== undefined) cur.pinned = Boolean(body.pinned);
      if (body.note !== undefined) cur.note = String(body.note).trim().slice(0, 300);

      reg.items[found.relPath] = cur;
      saveRegistry(reg);
      return sendJson(res, 200, { state: buildState() });
    }

    if (req.method === 'POST' && pathname === '/api/import') {
      const body = await readBody(req);
      const content = body.content;
      if (typeof content !== 'string' || content.trim().length === 0) {
        return sendJson(res, 400, { error: 'HTML 内容不能为空' });
      }
      const reg = loadRegistry();
      const fallbackId = reg.groups[0]?.id || 'req-default';
      const targetGroupId = reg.groups.some(g => g.id === body.groupId) ? body.groupId : fallbackId;
      const safeName = sanitizeFileName(body.fileName || 'imported.html');
      const groupFolder = path.join(IMPORTED_DIR, targetGroupId.replace(/[^a-zA-Z0-9_-]/g, '_'));
      fs.mkdirSync(groupFolder, { recursive: true });

      let destPath = path.join(groupFolder, safeName);
      if (fs.existsSync(destPath)) {
        const stem = safeName.replace(/\.html?$/i, '');
        const stamp = new Date().toISOString().replace(/[-:T.Z]/g, '').slice(0, 14);
        destPath = path.join(groupFolder, `${stem}-${stamp}.html`);
      }

      fs.writeFileSync(destPath, content, 'utf-8');
      const relPath = path.relative(WORKSPACE_ROOT, destPath).split(path.sep).join('/');
      reg.items[relPath] = {
        groupId: targetGroupId,
        title: String(body.title || safeName.replace(/\.html?$/i, '')).trim(),
        badge: String(body.badge || 'MOUNTED').trim().slice(0, 20),
        archived: false,
        pinned: false,
        note: String(body.note || '').trim().slice(0, 300),
        imported: true
      };
      saveRegistry(reg);
      const nextState = buildState();
      const created = nextState.items.find(x => x.relPath === relPath);
      return sendJson(res, 201, { item: created, state: nextState });
    }

    if (req.method === 'POST' && pathname === '/api/reveal') {
      const body = await readBody(req);
      if (body.workspace) {
        openExternalTarget(WORKSPACE_ROOT, false);
        return sendJson(res, 200, { ok: true });
      }
      const st = buildState();
      const found = findItemById(st, body.id);
      if (!found) return sendJson(res, 404, { error: '文件未找到' });
      openExternalTarget(found.absPath, true);
      return sendJson(res, 200, { ok: true });
    }

    if (req.method === 'POST' && pathname === '/api/open-browser') {
      const body = await readBody(req);
      const st = buildState();
      const found = findItemById(st, body.id);
      const targetUrl = found
        ? `http://${HOST}:${PORT}${found.serveUrl}`
        : `http://${HOST}:${PORT}/`;
      openExternalTarget(targetUrl, false);
      return sendJson(res, 200, { ok: true, url: targetUrl });
    }

    if (req.method === 'GET' && pathname.startsWith('/serve/')) {
      const rawRel = pathname.slice('/serve/'.length);
      const parts = rawRel.split('/').map(p => decodeURIComponent(p));
      const fullPath = safeResolve(WORKSPACE_ROOT, parts);
      if (!fullPath || !fs.existsSync(fullPath) || !fs.statSync(fullPath).isFile()) {
        res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
        res.end('File not found');
        return;
      }
      const ext = path.extname(fullPath).toLowerCase();
      const mime = MIME_TYPES[ext] || 'application/octet-stream';
      res.writeHead(200, {
        'Content-Type': mime,
        'Cache-Control': 'no-cache'
      });
      fs.createReadStream(fullPath).pipe(res);
      return;
    }

    if (req.method === 'GET') {
      const rel = pathname === '/' ? 'index.html' : pathname.replace(/^\/+/, '');
      const full = safeResolve(PUBLIC_DIR, rel.split('/'));
      if (full && fs.existsSync(full) && fs.statSync(full).isFile()) {
        const ext = path.extname(full).toLowerCase();
        res.writeHead(200, {
          'Content-Type': MIME_TYPES[ext] || 'application/octet-stream',
          'Cache-Control': 'no-cache'
        });
        fs.createReadStream(full).pipe(res);
        return;
      }
    }

    res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
    res.end('Not Found');
  } catch (err) {
    console.error('[PROTOGRID Error]', err);
    sendJson(res, 500, { error: String(err?.message || err) });
  }
});

server.listen(PORT, HOST, () => {
  console.log(`PROTOGRID_READY http://${HOST}:${PORT} workspace=${WORKSPACE_ROOT}`);
});
