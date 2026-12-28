window.MirrorbrainFix = {
  // pinned mirror URL -> { mirror_id, file_id }, used for CDN play stats
  pinned: {},

  normalize: function (url) {
    try { return new URL(url, document.baseURI).href; } catch (e) { return url; }
  },

  selectMirror: function (url, cb) {
    // Always request CDN via https
    url = url.replace(/^http:/, 'https:');
    return fetch(url, { headers: { Accept: 'application/json' } })
      .then((response) => response.json())
      .then((dom) => {
        const mirror = dom.MirrorList[0];
        const src = mirror.HttpURL + dom.FileInfo.Path;
        if (mirror.ID != null && dom.FileInfo.ID != null) {
          MirrorbrainFix.pinned[MirrorbrainFix.normalize(src)] = {
            mirror_id: mirror.ID,
            file_id: dom.FileInfo.ID
          };
        }
        cb(src);
      })
      // Best-effort: on any failure keep the original src so the player still builds.
      .catch(function () { /* no mirror — leave the source untouched */ });
  },

  // Report a play of a pinned mirror URL to the CDN stats endpoint.
  // No-op if the source wasn't pinned with IDs or sendBeacon is unavailable.
  reportPlay: function (src) {
    const info = MirrorbrainFix.pinned[MirrorbrainFix.normalize(src)];
    if (!info || typeof navigator.sendBeacon !== 'function') { return; }
    try {
      navigator.sendBeacon('https://cdn-api.media.ccc.de/play?' + new URLSearchParams(info));
    } catch (e) { /* stats are best-effort */ }
  }
}
