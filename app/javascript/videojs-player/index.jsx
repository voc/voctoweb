// Video.js player for voctoweb (opt-in ?player=videojs). Built by esbuild as its
// own entry point, so React and Shaka Player are not part of application.js and
// only load via _player_video_videojs.html.erb. Everything is self-hosted (no
// third-party CDN at runtime).

import { createRoot } from "react-dom/client";
import { Player } from "./player.jsx";

const roots = new Map();

function mountAll() {
  for (const el of document.querySelectorAll(".videojs-player[data-config]")) {
    if (roots.has(el)) continue;
    const root = createRoot(el);
    root.render(<Player config={JSON.parse(el.dataset.config)} />);
    roots.set(el, root);
  }
}

function unmountAll() {
  for (const root of roots.values()) root.unmount();
  roots.clear();
}

// This bundle loads in the (cached) player partial, so Turbolinks may re-evaluate
// it on navigation. Register listeners once.
if (!window.__voctowebVideojsInit) {
  window.__voctowebVideojsInit = true;
  document.addEventListener("turbolinks:load", mountAll);
  // Stop playback and keep rendered markup out of the Turbolinks page cache.
  document.addEventListener("turbolinks:before-cache", unmountAll);
  document.addEventListener("turbolinks:before-render", unmountAll);
  if (document.readyState !== "loading") mountAll();
  else document.addEventListener("DOMContentLoaded", mountAll);
}
