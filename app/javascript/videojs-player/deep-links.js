import { useContext, useEffect, useRef, useState } from "react";
import { useMedia, usePlayer } from "@videojs/react";
import { MenusContext } from "./option-menu.jsx";
import { writeLink } from "../link-hash.js";

// DASH has two-letter language codes and the progressive files three-letter ones,
// but links should work for both.
export function sameLanguage(a, b) {
  const normalize = (code) => {
    try {
      return new Intl.Locale(code).language;
    } catch {
      return null; // links can contain anything
    }
  };
  return !!a && !!b && normalize(a) === normalize(b);
}

// Applies the time and subtitles of the link the page was opened with, and keeps
// the address bar up to date with the current state. The language is only added
// if it is not the default one.
export function DeepLinks({ link, defaultLanguage }) {
  const media = useMedia();
  const { audio } = useContext(MenusContext);
  const language = audio?.options.find(
    (option) => option.value === audio.value,
  )?.language;
  const textTracks = usePlayer((state) => state.textTrackList);
  const selectSubtitles = usePlayer((state) => state.selectSubtitlesTrack);
  const subtitles = textTracks.filter((track) => track.kind === "subtitles");
  const shown = subtitles.find((track) => track.mode === "showing")?.language;

  // Only once the video is ready. Shaka ignores earlier seeks, and browsers may
  // show subtitles in the viewer's language in addition to earlier choices.
  const [ready, setReady] = useState(false);
  useEffect(() => {
    if (!media) return;
    const onReady = () => setReady(true);
    if (media.readyState >= HTMLMediaElement.HAVE_FUTURE_DATA) onReady();
    media.addEventListener("canplay", onReady, { once: true });
    return () => media.removeEventListener("canplay", onReady);
  }, [media]);

  const applied = useRef(false);
  useEffect(() => {
    if (!ready || applied.current) return;
    applied.current = true;
    if (link.time !== null) media.currentTime = link.time;
    if (link.subtitles !== null && subtitles.length) {
      const match = subtitles.find((t) => t.language === link.subtitles);
      selectSubtitles((match ?? subtitles[0]).id);
    }
  }, [ready, media, link, subtitles, selectSubtitles]);

  useEffect(() => {
    if (!media) return;
    const update = () => {
      writeLink({
        media,
        language: language === defaultLanguage ? null : language,
        subtitles: shown,
      });
    };
    media.addEventListener("pause", update);
    media.addEventListener("seeked", update);
    return () => {
      media.removeEventListener("pause", update);
      media.removeEventListener("seeked", update);
    };
  }, [media, defaultLanguage, language, shown]);

  return null;
}
