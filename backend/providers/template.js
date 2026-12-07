// YOUR provider. Fill in the three functions, then run:  PROVIDER=template node server.js
//
// Whatever API you plug in (Innertube/Invidious-style metadata + audio sources,
// Deezer, Jamendo, your own library, ...), map its results into this shape:
//
//   Track = {
//     id:        string   // unique, stable, URL-safe-ish
//     title:     string
//     artist:    string
//     album:     string   // optional
//     artwork:   string   // optional image URL (square works best)
//     duration:  number   // optional, seconds
//     audioUrl:  string   // optional: a playable audio URL. If you leave it out,
//                         // the frontend calls resolve(id) right before playback.
//   }
//
// Tip: for sources where stream URLs expire, return tracks WITHOUT audioUrl from
// search()/featured() and only produce the URL inside resolve().

module.exports = {
  name: 'template',

  // Called for every search. Return an array of Track.
  async search(query) {
    // const r = await fetch('https://your-api.example/search?q=' + encodeURIComponent(query));
    // const data = await r.json();
    // return data.items.map(item => ({ id: item.id, title: item.name, artist: item.artist }));
    return [];
  },

  // Called for the Home tab. Return [{ title: 'Section name', tracks: [Track] }].
  async featured() {
    return [];
  },

  // Called when a track has no audioUrl. Return { audioUrl } or null.
  async resolve(id) {
    return null;
  },

  // Optional: add custom routes (e.g. an audio proxy). Return true if you handled the request.
  // async handle(req, res, url, { sendBuffer, sendJSON }) { return false; },
};
