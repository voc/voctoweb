import { readLink } from './link-hash';

/*
 * Deep-link helpers for the player, see link-hash.js for the format.
 *
 * Pure helpers, no event wiring — the player's success callback does the glue
 * (seek on canplay, hash writeback on pause/seek, view counter on playing,
 * subtitle pick for #s=). That keeps the player-specific bits next to the player
 * setup and leaves this file as portable DOM/URL plumbing.
 *
 * node  = the original <video>/<audio> element (<source> children + data-id)
 * media = the playing element / wrapper (currentTime, src, media events)
 */
class PlayerDeepLinks {
  // DOM tweaks that must happen before the player is built.
  /**
   * Prepare the player for deep links before initializing mejs for it.
   * This includes things such as removing the poster (thumbnail showing 
   * before playing) when linking to a specific time.
   */
  static prepare(node) {
    const { time, language: lang } = readLink();

    // poster is the thumbnail the player overlays until you hit play. With a #t=
    // deep link we seek before playing, and that overlay would hide the seeked 
    // frame.
    if (time !== null) {
      node.removeAttribute('poster');
    }

    // Preselect the language from the URL (#l=eng). Each <source> is a language
    // variant tagged with data-lang; the player takes the first one it can play
    // and has no "start in language X" option, so we move the requested one to
    // the front. (Used to be a startLanguage patch in source-chooser.js.)
    if (lang) {
      var match = node.querySelector('source[data-lang="' + lang + '"]');
      if (match) {
        node.insertBefore(match, node.firstChild);
      }
    }
  }

  /**
   * Get the default language by selecting the first source in the list.
   * Read this BEFORE prepare() reorders the sources.
   */
  static defaultLang(node) {
    var first = node.querySelector('source');
    return first ? (first.dataset.lang || '') : '';
  }

  /**
   * Get the current language by checking the language of the source with the
   * same url as the currently playing one.
   */
  static currentLang(node, media) {
    var sources = node.querySelectorAll('source');
    for (var i = 0; i < sources.length; i++) {
      if (sources[i].getAttribute('src') === media.src) {
        return sources[i].dataset.lang || '';
      }
    }
    return '';
  }
}

window.PlayerDeepLinks = PlayerDeepLinks;
