# Prague Table Book

A personal, single-file web app for keeping track of restaurants in Prague: places you have visited, want to visit, were recommended, or want to recommend to friends. It shows your restaurants on a real map, lets you rate and tag them, and finds a restaurant's full name and address from a short search.

There is no build step, no framework and no backend. The whole app is one HTML file (`index.html`).

## Features

- **Add by name.** Type a restaurant name; the app searches online and shows up to six matches with name and address. Pick one and it is added with exact map coordinates.
- **Interactive map.** Street map (Leaflet) with one coloured pin per restaurant. Click a pin to select the restaurant in the list; click a restaurant in the list to zoom the map to it.
- **Four lists.** Visited, Want to visit, Recommended to me, For friends. A restaurant can belong to several lists at once. A fifth tab, All, shows everything.
- **Rating.** 1–5 stars per restaurant (click the same star again to clear). Optional sort by rating.
- **Custom tags.** Free-text tags such as `italian`, `brunch`, `vegan`, with suggestions from tags you already used.
- **Search and filter.** One search box covers name, address, notes and tags. Tag chips above the list filter with one click.
- **Notes.** Free text per restaurant.
- **Backup.** Export and import the whole list as a JSON file.
- **Light and dark mode.** Follows the device setting.

## Tech stack

| Part | What is used |
|------|--------------|
| UI | Plain HTML, CSS and vanilla JavaScript (no framework) |
| Map | [Leaflet](https://leafletjs.com/) 1.9.4, loaded from cdnjs |
| Map tiles | Esri World Street Map (default) and OpenStreetMap France (switchable, top-right of the map) |
| Search / geocoding | [Photon](https://photon.komoot.io/) (free search over OpenStreetMap data) |
| Storage | Browser `localStorage` (current version) |

No API keys are needed.

## Project structure

```
index.html   the entire app: styles, markup and script
README.md    this file
```

If you keep the file under another name (for example `prague-table-book.html`), rename it to `index.html` before deploying so the host serves it at the site root.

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
  note: "Try the schnitzel"
}
```

The four list flags are defined once in the `TAGS` array (key, label, colour) and the code loops over it everywhere, so list names and colours can be changed in one place.

### State

Besides `data`, a few variables hold UI state: `filter` (active list tab), `sel` (selected restaurant id), `query` (search text), `activeLbl` (active tag filter) and `byRating` (sort mode).

### Persistence

`localStorage` key `prague-table-book-leaflet-v1` holds `JSON.stringify(data)`. The list is loaded once at start-up and `save()` writes it back after every change. All storage calls are wrapped in `try/catch`, so the app still runs if storage is unavailable.

### Render pipeline

`render()` calls four functions, each of which clears and rebuilds its part of the page:

1. `renderCloud()` – tag chips with counts, plus the suggestion list used by the tag input.
2. `renderTabs()` – the list tabs with counts.
3. `renderList()` – the restaurant cards.
4. `renderMap()` – clears the Leaflet marker layer and adds one pin per visible restaurant.

Both the list and the map read their rows from `rowsNow()`, so they always show the same set of restaurants. `rowsNow()`:

1. starts from all restaurants, or only those in the active list tab;
2. keeps those that pass `matches()` (active tag chip and search text);
3. sorts by rating if sorting is on.

`matches()` joins name, address, note and tags into one string, strips accents and case (`norm()`), and requires every word typed in the search box to appear in it.

### Adding a restaurant

`find()` calls the Photon API with the typed text, restricted to a bounding box around Prague and biased toward the city centre. Results without a name are dropped, and up to six are shown. Choosing one calls `add()`, which builds the restaurant object (coordinates come from the result), puts it in the currently open list tab (or "Want to visit" when the tab is All), selects it and zooms the map to it. `fmtAddr()` turns Photon's address fields into one line such as `Street 12, 110 00 Praha`.

### Map

Leaflet draws the map. Pins are `L.divIcon` elements coloured by the first list the restaurant belongs to. The selected pin is larger and outlined. Clicking a pin sets `sel` and re-renders, which highlights and scrolls to the matching card.

### Interaction details

- Clicking a card selects it and reveals its notes and tag input (`.item.sel .more` in CSS).
- After adding a tag, the code remembers which input to refocus (`refocus`) because `render()` rebuilds the DOM.
- Text from the geocoder, notes and tags is inserted with `textContent`, never `innerHTML`, so it cannot inject markup.

### Backup

Export downloads `data` as a JSON file. Import reads a JSON file, asks for confirmation and replaces the current list.

## Run locally

Open `index.html` in a browser. An internet connection is needed for the map tiles and the search. Data is stored in that browser only.

## Deploy

### Vercel (hosting)

1. Create a GitHub repository and upload `index.html` and `README.md` to the root.
2. In Vercel, choose **Add New → Project**, import the repository and deploy. Framework preset: **Other**. No build command and no output directory are needed, because it is a static site.
3. Open the Vercel URL on each phone and use **Add to Home Screen** to get an app-like icon.

### Supabase (shared database) – planned, not implemented yet

The current code saves to `localStorage`, so each device has its own separate list. To share one list between two phones, the storage layer needs to be replaced with Supabase. The rest of the app can stay as it is, because everything reads from the `data` array.

Suggested setup:

1. Create a Supabase project.
2. Create a table:

   ```sql
   create table restaurants (
     id          text primary key,
     name        text not null,
     address     text,
     lat         double precision,
     lon         double precision,
     visited     boolean default false,
     want        boolean default false,
     rec         boolean default false,
     friend      boolean default false,
     rating      int default 0,
     labels      text[] default '{}',
     note        text default '',
     created_at  timestamptz default now()
   );
   ```

3. Turn on **Row Level Security** and add policies. Do not leave the table open: the Supabase anon key is visible in the page source, so access must be limited by login. Create two users (you and your wife) with Supabase Auth and allow only authenticated users to read and write.
4. In the code, replace the load/`save()` logic with `supabase-js` (loaded from a CDN): fetch all rows at start-up, upsert a row when it changes, delete a row on delete, and optionally subscribe to realtime changes so a new restaurant appears on the other phone immediately.
5. Put the project URL and anon key in the page (they are designed to be public; security comes from the RLS policies, never from hiding the key).

## Limits and notes

- **Search quality.** Photon is a free community service built on OpenStreetMap data. A very new or small restaurant may be missing or have an incomplete address; in that case, search with the name plus street.
- **Usage policies.** Free map tile servers and geocoders are meant for light use, which suits a personal list. Keep the attribution that Leaflet shows in the map corner.
- **Opened from a file.** Some tile servers (including the main OpenStreetMap server) block pages opened directly from disk. That is why the default tiles are Esri's. Once the app is hosted on Vercel, other tile providers will also work.
- **Data lives in the browser** until the Supabase version is added. Use Export backup regularly.

## Possible next steps

- Supabase sync and login for two users
- Offline support (service worker) and a web app manifest, so it installs like an app
- Opening hours, price level and a visit date per restaurant
- "Open in Google Maps / Mapy.cz" navigation links
