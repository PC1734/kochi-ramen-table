# Kochi Ramen Table — handoff to Claude Code

Single-page scrollytelling site for a vegan ramen & dumpling cooking class in Kochi.
Live: https://pc1734.github.io/kochi-ramen-table/  (GitHub Pages, branch `main`, root).
Current `index.html` is a working v1: vanilla HTML/CSS/JS, scroll-scrubbed `<video>`.

## Why we're here
Team feedback on v1: (1) visible lag between frames while scrolling, (2) video quality is soft.
Root cause of both: scrubbing a `<video>` via `currentTime`. Seeking is async and throttled
(worst on iOS Safari), and the file had to be crushed to ~15 MB to fit hosting limits.

## v2 plan — canvas image sequence (the Apple-product-page technique)
1. `scripts/extract-frames.sh` turns `source/step-1..6.mp4` into `frames/desktop/NNNN.webp`
   (1280w, native res of the clips) and `frames/mobile/NNNN.webp` (720w) at 10 fps (~480 frames; ~38 MB / ~18 MB). Tune fps/quality there.
2. Page draws the current frame on a full-viewport `<canvas>` (size × devicePixelRatio,
   `object-fit: cover` math on desktop/landscape, `contain` + blurred wash on portrait phones —
   keep the portrait behaviour from v1, the team liked seeing the full frame).
3. Scroll → target frame index; rAF loop lerps a float index toward it (≈0.2 factor) and draws
   `Math.round(index)`. No `<video>` at all.
4. Loading strategy (this is what makes it feel instant):
   - Decode frames with `createImageBitmap` from `fetch` responses; keep an array of bitmaps.
   - Load every 8th frame first (coarse sequence appears within ~1 s), then fill in the gaps,
     prioritising frames near the current scroll position. Show a thin progress bar until the
     coarse pass is done; draw whichever nearest loaded frame exists meanwhile.
   - Pick desktop vs mobile set by `matchMedia('(max-width: 820px)')`.
   - Evict nothing; ~480 bitmaps at 1280×720 is fine on desktop. On mobile use the 720w set.
5. Frames host: NOT in this repo (GitHub Pages is fine for HTML but not ~30 MB of frames
   per deploy). Use Cloudflare R2 (free, no egress fees) or Supabase Storage (public bucket;
   2 GB/month free egress — fine for team review, tight for launch). Set a `FRAMES_BASE` const
   in index.html; CORS must allow GET from the Pages origin. Keep a `frames/` folder in
   `.gitignore` for local dev with a tiny static server (`python3 -m http.server`).
6. Keep: the six stage captions + ticks, Listen (music) toggle, bridge, photo slots
   (`photos/*.jpg` auto-detected), host card, price card, booking form + WhatsApp link.
   All sample content (host, prices, dates) is labelled "Sample" — the owner will replace it.

## Pushing it further (after v2 works)
- Source clips are AI-generated watercolour at 1280×720. For real sharpness regenerate at
  1920×1080 or 4K and re-run the script; the pipeline doesn't change.
- Ingredient callouts anchored to the frame (e.g. "shiitake" label that fades in at frame ~40).
- Preloader that paints the first frame in as a watercolour wash while frames stream.
- Subtle film grain / paper texture overlay on the canvas; match the cold-press paper look.
- Let the last frame "settle" onto the page: canvas becomes the bridge background.
- Real photography in the photo slots; a 30 s real-footage loop would beat any illustration.
- Form backend: Formspree (one `action=` attribute) or a Cloudflare Worker.

## Conventions
- No build step; `index.html` must work on static hosting. Vanilla JS, one file + assets.
- Fonts: Cormorant Garamond (display) + Plus Jakarta Sans (UI). Palette: paper #F7F5F0,
  ink #1E292B, teal #3A6B6C, miso gold #C98A3E.
- Test on a real iPhone, not only desktop Chrome — Safari is where video scrubbing failed.
- Deploy = push to `main`.
