# Prague Table Book

A personal, single-file web app for keeping track of restaurants in Prague: places you have visited, want to visit, were recommended, or want to recommend to friends. It shows your restaurants on a real map, lets you rate and tag them, and finds a restaurant's full name and address from a short search.

There is no build step and no framework. The app is one static HTML file (`index.html`). Shared storage and login are provided by Supabase, and hosting by Vercel. Without Supabase settings it still runs, storing the list in the browser only.

## Features

- **Add by name.** Type a restaurant name; the app searches online and shows up to six matches with name and address. Pick one and it is added with exact map coordinates.
- **Phone layout.** On a phone the map fills the screen and the list is a bottom sheet: swipe down to see more map, swipe up to see more of the list (collapsed, half or full), or tap the handle to cycle. Selecting a pin or adding a restaurant brings the sheet to half height so both the map and the card are visible.
- **Interactive map.** Street map (Leaflet) with one coloured pin per restaurant. Click a pin to select the restaurant in the list; click a restaurant in the list to zoom the map to it.
- **Four lists.** Visited, Want to visit, Recommended to me, For friends. A restaurant can belong to several lists at once. A fifth tab, All, shows everything.
- **Rating.** 1–5 stars per restaurant (click the same star again to clear). Optional sort by rating.
- **Custom tags.** Free-text tags such as `italian`, `brunch`, `vegan`, with suggestions from tags you already used.
- **Search and filter.** One search box covers name, address, notes and tags. Tag chips above the list filter with one click.
- **Notes.** Free text per restaurant.
- **Shared between two phones.** Sign in with email and password; changes appear on the other device within seconds (Supabase realtime).
- **Works offline.** The last synced list is cached on the device and the app shell is cached by a service worker; edits made offline are uploaded when the connection returns.
- **Install as an app.** Web app manifest and icons, so "Add to Home Screen" gives a full-screen app.
- **Backup.** Export the list as JSON; import merges (adds or updates by id).
- **Light and dark mode.** Follows the device setting.

## Tech stack

| Part | What is used |
|------|--------------|
| UI | Plain HTML, CSS and vanilla JavaScript (no framework) |
| Map | [Leaflet](https://leafletjs.com/) 1.9.4, loaded from cdnjs |
| Map tiles | Esri World Street Map (default) and OpenStreetMap France (switchable, top-right of the map) |
| Search / geocoding | [Photon](https://photon.komoot.io/) (free search over OpenStreetMap data) |
| Database + login + realtime | [Supabase](https://supabase.com/) via `supabase-js` 2.120.1 (jsDelivr CDN) |
| Local cache | Browser `localStorage` |
| Hosting | Vercel (static site) |

The only key is the Supabase **anon (public) key**, which is designed to be in the page; security comes from row-level security and login (see below).

## Project structure

```
index.html            the entire app: styles, markup and script
manifest.webmanifest  web app manifest (name, colours, icons)
sw.js                 service worker: network-first with offline fallback
icon.svg, icon-*.png  app icons
vercel.json           security headers and no-cache for sw.js
supabase-schema.sql   table, row-level security, realtime and keep-alive setup (safe to re-run)
.github/workflows/keep-alive.yml  daily ping so the free Supabase project is not paused
README.md             this file
```

## How the code works

The script follows a simple pattern: **one array of restaurants is the single source of truth, and `render()` redraws the whole UI from it** after every change.

### Data model

Each restaurant is an object in the `data` array:

```js
{
  id: "lk3j9a2x",          // generated from timestamp + random chars
  name: "Lokál Dlouhááá",
  address: "Dlouhá 33, 110 00 Praha",
  lat: 50.0899, lon: 14.4262,  // from the geocoder; used for the map pin
  visited: false,          // the four list memberships
  want: true,
  rec: false,
  friend: false,
  rating: 4,               // 0 or missing = unrated, otherwise 1–5
  labels: ["czech", "beer"], // custom tags, stored lowercase
  note: "Try the schnitzel",
  created_at: "2026-12-03T09:00:00.000Z"  // used for newest-first order
}
```

The four list flags are defined once in the `TAGS` array (key, label, colour) and the code loops over it everywhere, so list names and colours can be changed in one place.

### State

Besides `data`, a few variables hold UI state: `filter` (active list tab), `sel` (selected restaurant id), `query` (search text), `activeLbl` (active tag filter) and `byRating` (sort mode).

### Data cleaning

Every restaurant coming from anywhere (search result, Supabase, a backup file, the cache) goes through `clean()`, which forces the same fields and types (booleans, rating 0–5, lowercase unique tags, valid ISO date, numeric or null coordinates). This keeps the rest of the code simple and makes imports safe.

### Persistence and sync

Two layers work together:

- **Local cache.** `localStorage` key `prague-table-book-cache-v2` holds the list after every change, so the app opens instantly and offline.
- **Supabase.** When `SUPABASE_URL` and `SUPABASE_ANON_KEY` are set, `persist(r)` marks the restaurant as *dirty* and `flush()` uploads dirty rows (`upsert`) and deletions one at a time. If the network fails, the status line shows "Offline – will retry" and the upload is retried every 15 seconds and when the browser goes back online. A version counter ensures an edit made while an upload is in flight is not lost.
- **Durable offline queue.** Unsynced edits are also written to `localStorage` (`prague-table-book-dirty-v1`), so closing the app while offline does not lose them; they upload on the next start.
- **Catch-up on return.** Phones pause live connections in the background, so the app re-reads the list whenever it returns to the foreground or the network comes back.
- **Realtime.** After sign-in the app loads all rows, then subscribes to `postgres_changes` on the table. Remote inserts, updates and deletes update `data` and re-render. Rows with unsynced local edits are ignored, updates are applied to the existing in-memory object so an open note field stays valid, identical echoes of your own writes are skipped, and if you are typing in a note or tag field the redraw waits until you leave the field.
- **Auth.** Email and password through Supabase Auth. If there is no session, a login screen covers the app. Sign out clears the local cache on that device.
- **Local-only mode.** If the two config constants are still placeholders, the app skips Supabase entirely and shows "Local only – not synced".
- **First run.** If the cloud table is empty but this browser holds restaurants from the older single-device version, the app offers to upload them.

### Render pipeline

`render()` calls four functions, each of which clears and rebuilds its part of the page:

1. `renderCloud()` – tag chips with counts, plus the suggestion list used by the tag input.
2. `renderTabs()` – the list tabs with counts.
3. `renderList()` – the restaurant cards.
4. `renderMap()` – clears the Leaflet marker layer and adds one pin per visible restaurant, then opens the popup of the selected pin if it was just chosen.

Both the list and the map read their rows from `rowsNow()`, so they always show the same set of restaurants. `rowsNow()`:

1. starts from all restaurants, or only those in the active list tab;
2. keeps those that pass `matches()` (active tag chip and search text);
3. sorts by rating if sorting is on.

`matches()` joins name, address, note and tags into one string, strips accents and case (`norm()`), and requires every word typed in the search box to appear in it.

### Adding a restaurant

`find()` calls the Photon API with the typed text, restricted to a bounding box around Prague and biased toward the city centre. Results without a name, streets, districts and other non-venue types, and duplicates are dropped, and up to six are shown. Adding a restaurant that is already in the list just selects the existing one. Choosing one calls `add()`, which builds the restaurant object (coordinates come from the result), puts it in the currently open list tab (or "Want to visit" when the tab is All), clears any search or tag filter so the new entry is visible, selects it and zooms the map to it. `fmtAddr()` turns Photon's address fields into one line such as `Street 12, 110 00 Praha`.

### Map

Leaflet draws the map. Pins are `L.divIcon` elements coloured by the first list the restaurant belongs to. The selected pin is larger and outlined. Clicking a pin sets `sel` and re-renders, which highlights and scrolls to the matching card.

### Interaction details

- Clicking a card selects it and reveals its notes and tag input (`.item.sel .more` in CSS).
- After adding a tag, the code remembers which input to refocus (`refocus`) because `render()` rebuilds the DOM.
- Text from the geocoder, notes and tags is inserted with `textContent`, never `innerHTML`, so it cannot inject markup.

### Backup

Export downloads `data` as a JSON file. Import validates a JSON file, asks for confirmation and **merges** it: restaurants with a matching id are updated, others are added (and synced to Supabase).

## Run locally

Open `index.html` in a browser (local-only mode, data stays in that browser). An internet connection is needed for the map tiles and the search. To test Supabase locally, serve the folder over http, for example `python3 -m http.server 8000`, because the service worker and login need an http(s) address.

## Deploy: Supabase + Vercel

### 1. Supabase (database and login)

1. Create a project at supabase.com.
2. Open **SQL Editor → New query**, paste the contents of `supabase-schema.sql` and run it. This creates the `restaurants` table, restricts it to signed-in users (row-level security) and turns on realtime.
3. Open **Authentication → Sign In / Providers** (or **Settings**) and **turn off "Allow new users to sign up"**. This is important: with sign-ups open, anyone who finds your site could create an account and read your list.
4. Open **Authentication → Users → Add user → Create new user**, enter an email and password for yourself and one for your wife, and tick **Auto Confirm User**.
5. Open **Project Settings → API** and copy the **Project URL** and the **anon public** key.
6. In `index.html`, replace the two placeholders at the top of the script:

   ```js
   const SUPABASE_URL='https://xxxxxxxx.supabase.co';
   const SUPABASE_ANON_KEY='eyJ...';
   ```

   The anon key is meant to be public. Never put the `service_role` key in the page.

### 2. GitHub and Vercel (hosting)

1. Put all files from this folder in the root of a GitHub repository.
2. In Vercel choose **Add New → Project**, import the repository, framework preset **Other**, leave build command and output directory empty, and deploy.
3. Open the Vercel address on each phone, sign in, and use **Add to Home Screen**. Any later `git push` redeploys automatically.

If the repository is public, the URL and anon key are visible to everyone. That is safe as long as sign-ups are disabled and the row-level security policies from `supabase-schema.sql` are in place, but you can use a private repository if you prefer.

### Moving your existing list

- From the older single-browser version: on first sign-in the app offers to upload restaurants found in that browser's storage.
- From another browser or device: use **Export backup** there, then **Import backup** in the signed-in app.

## Limits and notes

- **Concurrent edits.** Saving writes the whole restaurant row, so if two people edit the same restaurant at the same moment, the last save wins.
- **No password reset screen.** Users are created by hand in Supabase; reset a password there (Authentication → Users).
- **Security headers.** `vercel.json` sets basic headers. A strict Content-Security-Policy and Subresource Integrity hashes on the CDN scripts would be a further hardening step; they are not included because the page uses inline script and I could not verify the hashes offline.

- **Search quality.** Photon is a free community service built on OpenStreetMap data. A very new or small restaurant may be missing or have an incomplete address; in that case, search with the name plus street.
- **Usage policies.** Free map tile servers and geocoders are meant for light use, which suits a personal list. Keep the attribution that Leaflet shows in the map corner.
- **Opened from a file.** Some tile servers (including the main OpenStreetMap server) block pages opened directly from disk. That is why the default tiles are Esri's. Once the app is hosted on Vercel, other tile providers will also work.
- **Backups.** Supabase keeps your data, but an occasional Export backup is a cheap safety net. Free Supabase projects pause after a week without activity. The GitHub Action `keep-alive.yml` writes one row to the `keep_alive` table every day to prevent this; it needs the repository secrets `SUPABASE_URL` and `SUPABASE_ANON_KEY` and the `keep_alive` part of `supabase-schema.sql`. If the action shows a red cross in GitHub → Actions, re-run `supabase-schema.sql`.
- **Keep the config when updating `index.html`.** The Supabase URL and key live at the top of the script in `index.html`. If you replace the file with a copy that still has the `YOUR-PROJECT` placeholders, the app silently drops to "Local only – not synced".
- **Shared list.** Both of you see and can edit everything; there is no per-user ownership.

## Possible next steps

- Opening hours, price level and a visit date per restaurant
- "Open in Google Maps / Mapy.cz" navigation links
