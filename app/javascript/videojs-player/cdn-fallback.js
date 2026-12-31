import { shaka } from "@videojs/shaka-video";

const { RequestType } = shaka.net.NetworkingEngine;

const dirOf = (url) => url.slice(0, url.lastIndexOf("/") + 1);

// The CDN redirects the manifest to a mirror, and Shaka then loads all segments
// from that mirror. If it goes away or lacks a file, playback would stall, so
// failed segment requests are retried through the CDN, which can pick another
// mirror. After the first failure the mirror is not used again; otherwise every
// segment would have to wait for it to fail first.
//
// Has to be called before the manifest is loaded.
export function setupCdnFallback(engine) {
  const net = engine.getNetworkingEngine();
  let cdnDir = null;
  let mirrorDir = null;
  let mirrorFailed = false;

  net.registerResponseFilter((type, response) => {
    if (type !== RequestType.MANIFEST) return;
    cdnDir = dirOf(response.originalUri);
    mirrorDir = dirOf(response.uri);
    mirrorFailed = false;
  });

  net.registerRequestFilter((type, request) => {
    if (type !== RequestType.SEGMENT || mirrorDir === cdnDir) return;

    if (request.attempt > 0) {
      if (!mirrorFailed && request.uris[0].startsWith(mirrorDir)) {
        console.warn("Mirror failed, falling back to the CDN:", mirrorDir);
        mirrorFailed = true;
      }
      return;
    }

    const [uri] = request.uris;
    if (!uri.startsWith(mirrorDir)) return;
    const cdnUri = cdnDir + uri.slice(mirrorDir.length);
    request.uris = mirrorFailed ? [cdnUri] : [uri, cdnUri];
  });
}
