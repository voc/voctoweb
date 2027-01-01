/*
 * Links to a moment in a talk, in the same format for all players:
 *   #t=<seconds>, #l=<audio language>, #s=<subtitle language>
 */
export function readLink() {
  const params = new URLSearchParams(window.location.hash.slice(1));
  const time = parseFloat(params.get('t'));
  return {
    time: Number.isNaN(time) ? null : time,
    language: params.get('l'),
    subtitles: params.get('s') // an empty value means the first ones
  };
}

/**
 * Make the address bar link to the current position of the media. The time is
 * left out at the end, such a link would only show the postroll.
 */
export function writeLink({ media, language, subtitles }) {
  const params = new URLSearchParams();
  const atEnd = media.currentTime >= media.duration - 1;
  if (language) { params.set('l', language); }
  if (!atEnd) { params.set('t', Math.round(media.currentTime)); }
  if (subtitles) { params.set('s', subtitles); }

  const { pathname, search } = window.location;
  const hash = params.size ? `#${params}` : '';
  // Keep the state, Turbolinks needs it to get back to this page
  window.history.replaceState(window.history.state, '', pathname + search + hash);
}
