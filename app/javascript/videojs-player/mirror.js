const MIRRORS_URL = "https://cdn-api.media.ccc.de/";

function fetchJson(url) {
  return fetch(url, { headers: { Accept: "application/json" } }).then((r) =>
    r.ok ? r.json() : Promise.reject(new Error(`${url}: HTTP ${r.status}`)),
  );
}

// Name of the mirror to force, from ?mirror=<name>.
export function forcedMirror() {
  return new URLSearchParams(location.search).get("mirror");
}

// Resolves a CDN URL to the same file on the named mirror. DASH segments follow,
// because they are resolved relative to the manifest. Only mirrors known to the
// CDN are accepted, so a link can't make the player load from arbitrary hosts.
// Falls back to the original URL if the mirror can't be used.
export async function resolveOnMirror(url, name) {
  try {
    const [{ MirrorList }, { FileInfo }] = await Promise.all([
      fetchJson(MIRRORS_URL),
      fetchJson(url),
    ]);
    const mirror = MirrorList.find((m) => m.Name === name);
    if (!mirror) {
      const names = MirrorList.map((m) => m.Name).join(", ");
      throw new Error(`unknown mirror "${name}", available: ${names}`);
    }
    const resolved = mirror.HttpURL + FileInfo.Path;
    console.info("Forced mirror:", resolved);
    return resolved;
  } catch (e) {
    console.warn("Could not force mirror, using the CDN instead:", e);
    return url;
  }
}
