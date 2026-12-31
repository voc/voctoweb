import { useEffect, useRef, useState } from "react";
import { useMedia, usePlayer } from "@videojs/react";
import { writeLink } from "../link-hash.js";

// Makes the linked language the first choice. DASH has one source with all
// languages, while each progressive file only has its own.
export function preferLanguage(config, language) {
  if (!language) return config;
  const isLinked = (source) => source.language === language;
  return {
    ...config,
    languages: [language, ...config.languages],
    sources: [
      ...config.sources.filter(isLinked),
      ...config.sources.filter((source) => !isLinked(source)),
    ],
  };
}

// Applies the time and subtitles of the link the page was opened with, and keeps
// the address bar up to date with the current state. The language is only added
// if it is not the default one.
export function DeepLinks({ link, config, defaultLanguage }) {
  const media = useMedia();
  const audioTracks = usePlayer((state) => state.audioTrackList);
  const audioLanguage = audioTracks.find((track) => track.enabled)?.language;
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
      const source = config.sources.find((s) => s.src === media.currentSrc);
      const language = config.dash ? audioLanguage : source?.language;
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
  }, [media, config, defaultLanguage, audioLanguage, shown]);

  return null;
}
