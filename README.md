# lumber-toycoon

Lumber Toycoon — **Low-Poly 3D Isometric Sawmill & Woodcraft Tycoon** built with **Godot 4.8** (GDScript, `GL Compatibility` / WebGL 2).

## Play & Develop
- Open this folder in **Godot 4.8** (`/Applications/Godot.app`).
- Press **Play (`⌘B` / `F5`)** to launch `res://scenes/main_menu.tscn`.
- Controls:
  - Click/Hold trees to chop • Click machines for **2× Boost** • Click Boiler (`3 Bark`) for **Steam Overdrive**
  - Camera: `WASD` / Arrow keys / Drag / Trackpad 2-finger pan • Scroll / Pinch / `+ −` to zoom

## Export Web (Single-Threaded HTML5 / WebGL 2)
1. In Godot Editor: **Editor → Manage Export Templates → Download and Install** (`4.8.stable`).
2. Run **Project → Export… → Web → Export Project** (uses [export_presets.cfg](./export_presets.cfg), outputs to `build/web/index.html`), **or** run via CLI:
   ```bash
   mkdir -p build/web
   /Applications/Godot.app/Contents/MacOS/Godot --headless --export-release "Web" build/web/index.html
   ```
3. Single-threaded mode (`thread_support=false`) requires **no COOP/COEP headers** and works cleanly on Vercel, Cloudflare Pages, and Nginx.
4. Deploy `build/web/` (e.g. via Vercel with `vercel.json` pointing to `build/web`) and add a Cloudflare DNS `CNAME` record for **`lumber.snoozex.my.id`** (`DNS only`).
