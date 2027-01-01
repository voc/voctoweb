/**
 * Set the MediaSession metadata so OS media controls such as MPRIS can show some nicer info than only the page title
 */
export function setupMediaSession() {
  const jsonLd = document.querySelector('script[type="application/ld+json"]');
  if (!jsonLd || !('mediaSession' in navigator)) { return; }

  const metadata = JSON.parse(jsonLd.textContent);
  navigator.mediaSession.metadata = new MediaMetadata({
    title: metadata.name,
    artist: (metadata.author || []).map(function (author) { return author.name; }).join(', '),
    album: metadata.recordedAt.name,
    artwork: metadata.thumbnailUrl ? [{ src: metadata.thumbnailUrl }] : []
  });
}
