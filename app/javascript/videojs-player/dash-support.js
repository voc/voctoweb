// Shaka's own check also accepts browsers that can only play HLS, like Safari on
// older iPhones.
function canPlayDash() {
  const MediaSource = window.ManagedMediaSource ?? window.MediaSource;
  return !!MediaSource?.isTypeSupported?.('video/mp4; codecs="avc1.42E01E"');
}

// Makes the player use the progressive files where DASH can't be played.
export function withSupportedDash(config) {
  return config.dash && !canPlayDash() ? { ...config, dash: null } : config;
}
