import { readLink, writeLink } from './link-hash';

/*
 * Shared mediaelement setup for the 3 different players that use it (video, audio, playlist).
 * Holds the mediaelement-specific bits the partials would otherwise duplicate.
 */
class MejsPlayer {
  /**
   * Build the player options object by combining the defaults the provided extra options.
   */
  static options(extra) {
    const svg = document.body.dataset;
    return Object.assign({
      enableAutosize: true,
      stretching: 'responsive', // matches the Ruby `stretching` helper
      autoRewind: false, // the rewind's 'seeked' event would hide the postroll right after it opens
      iconSprite: svg.mejsControlsSvg,
      iconSpritePathSkipBack: svg.mejsSkipBackSvg,
      iconSpritePathJumpForward: svg.mejsJumpForwardSvg,
      skipBackInterval: 15
    }, extra);
  }

  /**
   * Before the mejs player is built, the media has to be prepared. This is the
   * pre-build counterpart to init(): it finds the <video>/<audio> node and
   *  - applies deeplink source reordering
   *  - pins sources to mirrors
   *  - converts subtitle tracks to webvtt blobs
   * Resolves to the node once all the async work is done; so you can await and use it
   */
  static async prepare() {
    const node = document.querySelector('video, audio');

    // Capture the default language before reordering moves the requested one to
    // the front; init() reads it back (off the node) to keep the hash in sync.
    node.mejsDefaultLang = PlayerDeepLinks.defaultLang(node);
    PlayerDeepLinks.prepare(node);

    const promises = [];
    node.querySelectorAll('source').forEach(function (source) {
      promises.push(MejsPlayer.pinMirror(source));
    });
    // SubtitleLoader returns one promise per subtitle track
    Array.prototype.push.apply(promises, SubtitleLoader.prepare(node));

    await Promise.all(promises);
    return node;
  }

  /**
   * Pin a single <source> to a CDN mirror, rewriting its src in place. Returns
   * the pending request so callers can await it. Best-effort — on failure the
   * original src is left untouched (see mirrorbrain-fix.js).
   * @param source a <source> element
   */
  static pinMirror(source) {
    return MirrorbrainFix.selectMirror(source.src, function (mirror) {
      source.setAttribute('src', mirror);
    });
  }

  /**
   * After the mejs player is built, we need to take care of some other things
   * This is currently:
   *  - deep links
   *  - view counting
   *  - a fix for a bug in mejs that causes the player to resize incorrectly exiting fullscreen
   *  - media session metadata
   * @param player the MediaElement player object
   * @param media the MediaElement media object
   * @param node the underlying video/audio node
   */
  static init(player, media, node) {
    window.player = player;
    window.mediaElement = media;
    node.preload = 'metadata';
    MejsPlayer.wireDeepLinks(player, media, node, node.mejsDefaultLang);
    MejsPlayer.countViews(media, node);
    MejsPlayer.fixFullscreenExitResize();
    MejsPlayer.hideIdleCursor(player);
    MejsPlayer.setupMediaSession();
  }

  /**
   * Set the MediaSession metadata so OS media controls such as MPRIS can show some nicer info than only the page title
   */
  static setupMediaSession() {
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

  /**
   * Hide the cursor when the the mouse is idling over the player.
   * This usually only triggers when the controls are hidden and behaves
   * like most video players like YouTube for example.
   * @param player the MediaElement player object
   */
  static hideIdleCursor(player) {
    if (!player.isVideo) { return; }
    const container = player.getElement(player.container);
    container.addEventListener('controlshidden', function () {
      container.classList.add('mejs-cursor-idle');
    });
    container.addEventListener('controlsshown', function () {
      container.classList.remove('mejs-cursor-idle');
    });
  }

  /**
   * Under some circumstances fullscreen will have some weirdness with stale height
   * we do this to dirty fix it by making MediaElement recompute it's size
   */
  static fixFullscreenExitResize() {
    if (MejsPlayer.fullscreenResizeBound) { return; }
    MejsPlayer.fullscreenResizeBound = true;
    const onChange = function () {
      const inFullscreen = document.fullscreenElement || document.webkitFullscreenElement;
      if (!inFullscreen) {
        // defer so the browser has finished restoring the normal layout first
        setTimeout(function () { window.dispatchEvent(new Event('resize')); }, 0);
      }
    };
    document.addEventListener('fullscreenchange', onChange);
    document.addEventListener('webkitfullscreenchange', onChange);
  }

  /**
   * Wire up the deep linking functionality, used to apply the time, language, and subtitles.
   * @param player the MediaElement player object
   * @param media 
   * @param node 
   * @param defaultLang 
   */
  static wireDeepLinks(player, media, node, defaultLang) {
    let { time, subtitles: srt } = readLink(); // time is cleared after the first seek

    // #s= picks a subtitle track (empty value = first available)
    if (srt !== null) {
      const subtitles = player.tracks.filter(function (t) { return t.kind === 'subtitles'; });
      if (subtitles.length) {
        const match = subtitles.filter(function (t) { return t.srclang === srt; });
        player.setTrack((match.length ? match[0] : subtitles[0]).trackId);
      }
    }

    // #t= seeks once the media is ready, first time only
    if (time !== null) {
      media.addEventListener('canplay', function () {
        if (time !== null) {
          media.currentTime = time;
          time = null;
        }
      });
    }

    // Keep the hash pointing at the current position (and language, once it's
    // been changed from the default).
    function updateHash() {
      const lang = PlayerDeepLinks.currentLang(node, media);
      writeLink({ media: media, language: lang === defaultLang ? null : lang, subtitles: srt });
    }
    media.addEventListener('pause', updateHash);
    media.addEventListener('seeked', updateHash);
  }

  /**
   * Report a play to the recordings view counter whenever playback starts,
   * server will ensure it's not double counted.
   * 
   * @param media the MediaElement media object
   * @param node the original <video>/<audio> element (carries data-id)
   */
  static countViews(media, node) {
    MejsPlayer.onFirstPlaying(node, function () {
      MirrorbrainFix.reportPlay(media.src);
      MejsPlayer.count(node.dataset.id, media.src);
    });
  }

  /**
   * Run cb on the first 'playing' event of every source loaded into node.
   * Listens on the native <video>/<audio> element, because the mejs media
   * wrapper's addEventListener ignores options like `once`. Re-arms on
   * 'loadstart' so playlist tracks / source switches are each counted once.
   * @param node the native <video>/<audio> element
   * @param cb the callback
   */
  static onFirstPlaying(node, cb) {
    const arm = function () {
      node.removeEventListener('playing', cb); // avoid stacking listeners
      node.addEventListener('playing', cb, { once: true });
    };
    node.addEventListener('loadstart', arm);
    arm();
  }

  /**
   * Count a view for the event, server will ensure it's not double counted.
   * @param eventId the recording's event id
   * @param src the media source that started playing
   */
  static count(eventId, src) {
    const token = document.querySelector('meta[name="csrf-token"]');
    return fetch('/public/recordings/count', {
      method: 'POST',
      headers: token ? { 'X-CSRF-Token': token.content } : {},
      body: new URLSearchParams({ event_id: eventId, src: src })
    }).catch(function () { /* counting is best-effort */ });
  }
}

// The media session survives turbolinks visits, so clear it before the next page is shown
document.addEventListener('turbolinks:before-render', function () {
  if ('mediaSession' in navigator) { navigator.mediaSession.metadata = null; }
});

window.MejsPlayer = MejsPlayer;
