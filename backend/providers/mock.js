// Offline demo provider: fake catalog + audio generated on the fly (short synth melodies).
// Needs no internet and no API keys, so you can test the whole app flow first.

const TRACKS = [
  ['m1', 'Neon Rain', 'Luma Park', 'City Lights'],
  ['m2', 'Slow Orbit', 'Kito & The Moons', 'Gravity Well'],
  ['m3', 'Paper Planes at 3AM', 'Odessa Vale', 'Night Shift'],
  ['m4', 'Golden Hour Static', 'Luma Park', 'City Lights'],
  ['m5', 'Velvet Engine', 'Marlow', 'Machines'],
  ['m6', 'Hush Protocol', 'Kito & The Moons', 'Gravity Well'],
  ['m7', 'Cinnamon Skyline', 'Odessa Vale', 'Night Shift'],
  ['m8', 'Low Tide Letters', 'June Harbor', 'Salt'],
  ['m9', 'Afterglow Avenue', 'Marlow', 'Machines'],
  ['m10', 'Quiet Thunder', 'June Harbor', 'Salt'],
  ['m11', 'Glass Garden', 'Pale Signals', 'Static Bloom'],
  ['m12', 'Midnight Bus Route', 'Pale Signals', 'Static Bloom'],
].map(([id, title, artist, album]) => ({
  id,
  title,
  artist,
  album,
  duration: 16,
  audioUrl: `/api/demo-audio/${id}.wav`, // relative URLs are fine; the app resolves them against the server
}));

function hash(str) {
  let h = 5381;
  for (const c of str) h = (Math.imul(h, 33) + c.charCodeAt(0)) >>> 0;
  return h;
}

const wavCache = new Map();

function makeWav(id) {
  if (wavCache.has(id)) return wavCache.get(id);
  const rate = 22050;
  const secs = 16;
  const n = rate * secs;
  const h = hash(id);
  const bpm = 90 + (h % 50);
  const step = Math.floor((rate * 30) / bpm); // eighth notes
  const scale = [0, 3, 5, 7, 10, 12, 15, 17];
  const root = 110 * Math.pow(2, (h % 12) / 12);
  let seed = h;
  const rnd = () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 4294967296;
  };

  const mix = new Float32Array(n);
  let beat = 0;
  for (let start = 0; start < n; start += step, beat++) {
    const f = root * 2 * Math.pow(2, scale[Math.floor(rnd() * scale.length)] / 12);
    const len = Math.min(step * 2, n - start);
    for (let i = 0; i < len; i++) {
      const t = i / rate;
      const env = Math.min(1, t * 80) * Math.exp(-4 * t);
      mix[start + i] += (Math.sin(2 * Math.PI * f * t) * 0.6 + Math.sin(4 * Math.PI * f * t) * 0.15) * env;
    }
    if (beat % 4 === 0) {
      const blen = Math.min(step * 4, n - start);
      for (let i = 0; i < blen; i++) {
        const t = i / rate;
        mix[start + i] += Math.sin(2 * Math.PI * root * t) * 0.5 * Math.min(1, t * 50) * Math.exp(-2 * t);
      }
    }
  }

  const buf = Buffer.alloc(44 + n * 2);
  buf.write('RIFF', 0);
  buf.writeUInt32LE(36 + n * 2, 4);
  buf.write('WAVEfmt ', 8);
  buf.writeUInt32LE(16, 16);
  buf.writeUInt16LE(1, 20); // PCM
  buf.writeUInt16LE(1, 22); // mono
  buf.writeUInt32LE(rate, 24);
  buf.writeUInt32LE(rate * 2, 28);
  buf.writeUInt16LE(2, 32);
  buf.writeUInt16LE(16, 34);
  buf.write('data', 36);
  buf.writeUInt32LE(n * 2, 40);
  const fade = rate / 5;
  for (let i = 0; i < n; i++) {
    const g = i > n - fade ? (n - i) / fade : 1;
    buf.writeInt16LE(Math.round(Math.tanh(mix[i]) * 0.5 * g * 32767), 44 + i * 2);
  }
  wavCache.set(id, buf);
  return buf;
}

module.exports = {
  name: 'mock',

  async search(q) {
    const needle = q.toLowerCase();
    return TRACKS.filter((t) => `${t.title} ${t.artist} ${t.album}`.toLowerCase().includes(needle));
  },

  async featured() {
    return [
      { title: 'Made for you', tracks: TRACKS.slice(0, 6) },
      { title: 'Late night', tracks: TRACKS.slice(4, 10) },
      { title: 'Fresh finds', tracks: [...TRACKS].reverse().slice(0, 6) },
    ];
  },

  async resolve(id) {
    const t = TRACKS.find((x) => x.id === id);
    return t ? { audioUrl: t.audioUrl } : null;
  },

  // Serves the generated audio (with Range support, which iOS requires).
  async handle(req, res, url, { sendBuffer }) {
    const m = /^\/api\/demo-audio\/([\w-]+)\.wav$/.exec(url.pathname);
    if (!m) return false;
    sendBuffer(req, res, makeWav(m[1]), 'audio/wav');
    return true;
  },
};
