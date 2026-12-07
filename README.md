# Tunebox

A Spotify / YouTube Music style app: native SwiftUI iOS app + a small Node backend template.

```
tunebox/
├── backend/              Node server (no dependencies, Node 18+)
│   ├── server.js
│   └── providers/
│       ├── mock.js       offline demo (generated tones), no internet needed
│       ├── itunes.js     real search + 30s previews, no API key (default)
│       └── template.js   YOUR API goes here
└── ios/Tunebox/          SwiftUI app (iOS 16+)
```

## 1. Run the backend

```bash
cd backend
PROVIDER=mock node server.js      # offline demo
# or
node server.js                    # iTunes provider: real songs, 30s previews
```

Check it: <http://localhost:3000/api/health>

## 2. Create the Xcode project

1. Xcode > File > New > Project > iOS > **App**. Name it `Tunebox`, Interface **SwiftUI**, Language **Swift**. Set the minimum iOS version to 16.0.
2. Delete the generated `ContentView.swift` and `TuneboxApp.swift` (this repo has its own `@main`).
3. Drag everything inside `ios/Tunebox/` into the project (check "Copy items if needed").
4. Target > **Signing & Capabilities** > **+ Capability** > **Background Modes** > tick **Audio, AirPlay, and Picture in Picture**. This keeps music playing when the screen locks.
5. Target > **Info** tab, add:
   - `App Transport Security Settings` > `Allow Local Networking` = **YES** (lets the app use `http://` while you develop)
   - `Privacy - Local Network Usage Description` = `Connects to your music server`
6. Run it.

If Xcode reports Swift concurrency errors, set Build Settings > **Swift Language Version** to **5**.

## 3. Point the app at the server

- **Simulator:** the default `http://localhost:3000` just works.
- **Real iPhone:** open the app > Library > Settings and enter your Mac's Wi-Fi address (e.g. `http://192.168.1.20:3000`), then tap "Test connection". Away from home you'll need the backend hosted somewhere with `https://`.

## Plugging in your own API

Edit `backend/providers/template.js` and run with `PROVIDER=template node server.js`. Three functions:

| function | called when | returns |
|---|---|---|
| `search(query)` | user types in the search bar | `[Track]` |
| `featured()` | Home tab loads | `[{ title, tracks: [Track] }]` |
| `resolve(id)` | a track has no `audioUrl` and is about to play | `{ audioUrl }` |

```
Track = { id, title, artist, album?, artwork?, duration?, audioUrl? }
```

Search results can include `audioUrl` directly, or leave it out and supply it in `resolve()`. The second is better for sources whose stream URLs expire. Liked songs, playlists and history are saved without audio URLs and always go through `resolve()`.

Audio served from your own backend must support HTTP Range requests or iOS won't play it. `sendBuffer()` in `server.js` shows how.

## What's in the app

- **Home:** shelves from the backend, plus Recently played
- **Search:** debounced search bar, genre shortcuts, results with a ⋯ menu (play next, queue, like, add to playlist)
- **Mini player** above the tab bar, tap to expand
- **Now Playing:** big artwork with blurred backdrop, seek bar, shuffle / previous / play / next / repeat, like, queue
- **Library:** Liked Songs, Recently Played, playlists (create, reorder, delete), server settings
- Lock screen and Control Center controls, background audio
