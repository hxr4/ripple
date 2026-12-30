# Ripple website

Run `npm ci` with Node 26 and `npm run dev` for local editing. Build with `npm run build`. Serve the generated `dist/` at the root of a static site. The page uses self-hosted fonts and images. There is no backend or analytics.

For browser checks, run `npx playwright install chromium --only-shell`, then `npm run preview -- --port 4382` and `npm test` while the preview runs. Use `npx astro preview stop` when done.

Before changing the advertised release, check the installer and archive names, signing status and system requirements in `src/pages/index.astro`. Refresh `public/picker.png` from the sample screenshot in `../docs/assets/`. The demo in `src/app.ts` simulates insertion using static strings only.

The SVGO dependency overrides select patched selector and DOM utilities. Recheck these when updating Astro.
