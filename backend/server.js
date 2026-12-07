// Tunebox backend: zero dependencies, just Node 18+.
//
//   PROVIDER=mock   node server.js   -> offline demo (generated tones, no internet needed)
//   PROVIDER=itunes node server.js   -> real search + 30s previews (default)
//   PROVIDER=template node server.js -> your own provider (see providers/template.js)
//
// A tiny JSON API that the iOS app talks to. Any provider can sit behind it:
//        GET /api/search?q=...   -> { tracks: [Track] }
//        GET /api/home           -> { sections: [{ title, tracks: [Track] }] }
//        GET /api/track/:id      -> { audioUrl }   (called when a track has no audioUrl yet)
//
// Track = { id, title, artist, album?, artwork?, duration? (seconds), audioUrl? }

const http = require('http');
const path = require('path');

const PORT = Number(process.env.PORT) || 3000;
const PROVIDER = process.env.PROVIDER || 'itunes';

if (!/^[a-z0-9_-]+$/i.test(PROVIDER)) {
  console.error('Invalid PROVIDER name');
  process.exit(1);
}
const provider = require(path.join(__dirname, 'providers', PROVIDER));

function sendJSON(res, status, body) {
  const data = JSON.stringify(body);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(data),
    'Cache-Control': 'no-store',
  });
  res.end(data);
}

// iOS Safari refuses to play audio unless the server answers Range requests,
// so anything you serve from this server as audio should go through here.
function sendBuffer(req, res, buf, type) {
  const m = /bytes=(\d*)-(\d*)/.exec(req.headers.range || '');
  if (m) {
    const start = m[1] ? parseInt(m[1], 10) : 0;
    let end = m[2] ? parseInt(m[2], 10) : buf.length - 1;
    if (end >= buf.length) end = buf.length - 1;
    if (isNaN(start) || start > end) {
      res.writeHead(416, { 'Content-Range': `bytes */${buf.length}` });
      return res.end();
    }
    res.writeHead(206, {
      'Content-Type': type,
      'Content-Range': `bytes ${start}-${end}/${buf.length}`,
      'Content-Length': end - start + 1,
      'Accept-Ranges': 'bytes',
    });
    return res.end(buf.subarray(start, end + 1));
  }
  res.writeHead(200, { 'Content-Type': type, 'Content-Length': buf.length, 'Accept-Ranges': 'bytes' });
  res.end(buf);
}

const server = http.createServer(async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Range');
  res.setHeader('Access-Control-Allow-Methods', 'GET, OPTIONS');
  if (req.method === 'OPTIONS') {
    res.writeHead(204);
    return res.end();
  }

  try {
    const url = new URL(req.url, 'http://localhost');
    const { pathname } = url;

    // Providers may add their own routes (the mock one serves generated audio).
    if (provider.handle && (await provider.handle(req, res, url, { sendBuffer, sendJSON }))) return;

    if (pathname === '/api/health') return sendJSON(res, 200, { ok: true, provider: PROVIDER });

    if (pathname === '/api/search') {
      const q = (url.searchParams.get('q') || '').trim();
      if (!q) return sendJSON(res, 200, { tracks: [] });
      return sendJSON(res, 200, { tracks: await provider.search(q) });
    }

    if (pathname === '/api/home') {
      return sendJSON(res, 200, { sections: await provider.featured() });
    }

    const m = /^\/api\/track\/(.+)$/.exec(pathname);
    if (m) {
      const info = await provider.resolve(decodeURIComponent(m[1]));
      if (!info || !info.audioUrl) return sendJSON(res, 404, { error: 'No audio for this track' });
      return sendJSON(res, 200, info);
    }

    if (pathname.startsWith('/api/')) return sendJSON(res, 404, { error: 'Unknown endpoint' });

    return sendJSON(res, 200, { name: 'Tunebox API', provider: PROVIDER });
  } catch (err) {
    console.error(err);
    sendJSON(res, 500, { error: 'Server error' });
  }
});

server.listen(PORT, () => {
  console.log(`Tunebox running on http://localhost:${PORT}  (provider: ${PROVIDER})`);
});
