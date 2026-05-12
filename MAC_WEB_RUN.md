# Run Web Version On Mac

## Files to copy

Copy the whole web build output directory to the Mac:

```text
build/web
```

## Method 1: Run with Python 3

Open Terminal on the Mac:

```bash
cd /path/to/build/web
python3 -m http.server 8000
```

Then open Chrome and visit:

```text
http://localhost:8000
```

## Method 2: Run with VS Code Live Server

- Open the `build/web` folder in VS Code on the Mac.
- Start `Live Server`.
- Open the local URL in Chrome.

## Method 3: Upload to a static hosting service

You can upload the `build/web` folder to:

- Netlify
- GitHub Pages
- Vercel
- Cloudflare Pages

Then open the deployed URL in Chrome on the Mac.

## Important note

Do not open `index.html` directly with `file://`.

Flutter Web normally needs to load assets and scripts through `http://` or `https://`.
