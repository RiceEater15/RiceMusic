// Real provider: Apple's public iTunes Search API. No key needed.
// Gives real songs, artwork and 30-second previews, which makes it a good
// stand-in until you wire up your own source in template.js.

const cache = new Map();
const TTL = 10 * 60 * 1000;

async function getJSON(url) {
  const hit = cache.get(url);
  if (hit && Date.now() - hit.t < TTL) return hit.v;
  const r = await fetch(url, { signal: AbortSignal.timeout(8000) });
  if (!r.ok) throw new Error('iTunes API ' + r.status);
  const v = await r.json();
  cache.set(url, { t: Date.now(), v });
  return v;
}

const toTrack = (r) => ({
  id: String(r.trackId),
  title: r.trackName,
  artist: r.artistName,
  album: r.collectionName,
  artwork: (r.artworkUrl100 || '').replace('100x100bb', '600x600bb'),
  duration: 30, // previews are 30s clips
  audioUrl: r.previewUrl,
});

const usable = (r) => r.trackId && r.previewUrl && r.trackName;

async function search(q, limit = 25) {
  const url =
    'https://itunes.apple.com/search?media=music&entity=song&limit=' + limit + '&term=' + encodeURIComponent(q);
  const data = await getJSON(url);
  return (data.results || []).filter(usable).map(toTrack);
}

module.exports = {
  name: 'itunes',
  search,

  async featured() {
    const picks = [
      ['Top hits', 'top hits'],
      ['Hip-Hop', 'hip hop'],
      ['Rock classics', 'rock classics'],
      ['Chill', 'chill vibes'],
      ['Electronic', 'electronic dance'],
    ];
    const sections = await Promise.all(
      picks.map(async ([title, term]) => ({ title, tracks: await search(term, 12).catch(() => []) }))
    );
    return sections.filter((s) => s.tracks.length);
  },

  async resolve(id) {
    const data = await getJSON('https://itunes.apple.com/lookup?id=' + encodeURIComponent(id));
    const r = (data.results || []).find(usable);
    return r ? { audioUrl: r.previewUrl } : null;
  },
};
