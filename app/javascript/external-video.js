/*
 * Two-click player for videos on other hosts. Nothing on these hosts is
 * requested before the visitor clicks, or has chosen to always load videos from
 * that host. The choice stays in this browser.
 */
const STORAGE_KEY = 'external-video-hosts';

function rememberedHosts() {
  try {
    const hosts = JSON.parse(localStorage.getItem(STORAGE_KEY));
    return Array.isArray(hosts) ? hosts : [];
  } catch (e) {
    return []; // storage is blocked or broken: ask every time
  }
}

function remember(host, enabled) {
  const hosts = rememberedHosts().filter(function (h) { return h !== host; });
  if (enabled) { hosts.push(host); }
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(hosts));
  } catch (e) { /* storage is blocked: ask every time */ }
}

function startTime() {
  const seconds = parseInt(window.PlayerDeepLinks.param('t'), 10);
  return seconds > 0 ? seconds : 0;
}

function buildFrame(box, autoplay) {
  const url = new URL(box.dataset.embedUrl);
  url.searchParams.set('p2p', '0'); // would share the IP address with other viewers
  url.searchParams.set('title', '0');
  url.searchParams.set('warningTitle', '0');
  if (autoplay) { url.searchParams.set('autoplay', '1'); }
  if (startTime()) { url.searchParams.set('start', startTime() + 's'); }

  const frame = document.createElement('iframe');
  frame.referrerPolicy = 'no-referrer';
  frame.setAttribute('sandbox', 'allow-scripts allow-same-origin allow-popups allow-popups-to-escape-sandbox');
  frame.allow = 'autoplay; fullscreen; picture-in-picture';
  frame.allowFullscreen = true;
  frame.title = box.dataset.title;
  frame.src = url.toString();
  return frame;
}

function buildVideo(box) {
  const video = document.createElement('video');
  video.controls = true;
  video.preload = 'metadata';
  video.className = 'video';
  JSON.parse(box.dataset.files).forEach(function (file) {
    const source = document.createElement('source');
    source.type = file.mime_type;
    source.src = file.url;
    if (file.label) { source.title = file.label; }
    video.appendChild(source);
  });
  return video;
}

function startVideo(video, autoplay) {
  new window.MediaElementPlayer(video, window.MejsPlayer.options({
    clickToPlayPause: false,
    features: ['skipback', 'playpause', 'jumpforward', 'progress', 'current', 'duration',
      'volume', 'speed', 'fullscreen'],
    success: function (media, node, player) {
      window.PlayerGestures.attach(player, media);
      window.MejsPlayer.fixFullscreenExitResize();
      window.MejsPlayer.setupMediaSession();
      const start = startTime();
      if (start) {
        media.addEventListener('loadedmetadata', function () { media.currentTime = start; }, { once: true });
      }
      if (autoplay) { player.play(); }
    }
  }));
}

function load(box, autoplay) {
  if (box.querySelector('.external-video-media')) { return; }
  const media = document.createElement('div');
  media.className = 'external-video-media';
  box.appendChild(media);
  box.classList.add('external-video-loaded');

  if (box.dataset.provider === 'peertube') {
    media.appendChild(buildFrame(box, autoplay));
  } else {
    const video = buildVideo(box);
    media.appendChild(video);
    startVideo(video, autoplay);
  }

  if (rememberedHosts().includes(box.dataset.host)) {
    const forget = document.createElement('button');
    forget.type = 'button';
    forget.className = 'external-video-forget btn btn-default btn-xs';
    forget.dataset.externalVideo = 'forget';
    forget.textContent = 'Stop loading videos from ' + box.dataset.host + ' automatically';
    box.appendChild(forget);
  }
}

function unload(box) {
  box.querySelectorAll('.external-video-media, .external-video-forget').forEach(function (el) { el.remove(); });
  box.classList.remove('external-video-loaded');
  const checkbox = box.querySelector('.external-video-remember input');
  if (checkbox) { checkbox.checked = false; }
}

function loadIfRemembered(box) {
  if (box && !box.hidden && box.dataset.embeddable === 'true' && rememberedHosts().includes(box.dataset.host)) {
    load(box, false);
  }
}

document.addEventListener('click', function (event) {
  const button = event.target.closest('[data-external-video]');
  if (!button) { return; }
  const box = button.closest('.external-video');

  switch (button.dataset.externalVideo) {
    case 'load':
      if (box.querySelector('.external-video-remember input').checked) {
        remember(box.dataset.host, true);
      }
      load(box, true);
      break;
    case 'forget':
      remember(box.dataset.host, false);
      unload(box);
      break;
    case 'switch': {
      const boxes = box.parentNode.querySelectorAll('.external-video');
      const other = boxes[parseInt(button.dataset.index, 10)];
      box.hidden = true;
      other.hidden = false;
      loadIfRemembered(other);
      break;
    }
  }
});

function init() {
  document.querySelectorAll('.external-video').forEach(loadIfRemembered);
}

// turbolinks is only there on the main site, not in the embedded player
document.addEventListener('DOMContentLoaded', init);
document.addEventListener('turbolinks:load', init);
// Turbolinks shows cached pages again, they must not contain a loaded player
document.addEventListener('turbolinks:before-cache', function () {
  document.querySelectorAll('.external-video').forEach(unload);
});
