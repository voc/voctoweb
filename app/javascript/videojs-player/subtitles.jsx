import { useEffect, useRef } from "react";
import { SubtitleLoader } from "../subtitle-loader.js";

// Browsers only support WebVTT, so SRT files are converted. That happens when the
// track is first selected, like browsers do it for WebVTT, as some talks have
// subtitles in many languages.
function SrtTrack({ src, ...props }) {
  const ref = useRef(null);

  useEffect(() => {
    const element = ref.current;
    const { textTracks } = element.parentElement;
    const controller = new AbortController();
    const { signal } = controller;
    let blobUrl;
    let requested = false;

    const load = async () => {
      if (requested || element.track.mode === "disabled") return;
      requested = true;
      try {
        const response = await fetch(src, { signal });
        if (!response.ok) throw new Error(`HTTP ${response.status}`);
        const vtt = SubtitleLoader.toVtt(await response.text());
        if (signal.aborted) return;
        blobUrl = URL.createObjectURL(new Blob([vtt], { type: "text/vtt" }));
        element.src = blobUrl;
      } catch (error) {
        if (signal.aborted) return;
        requested = false; // try again when it is selected the next time
        console.warn(`Could not load subtitles ${src}`, error);
      }
    };

    textTracks.addEventListener("change", load, { signal });
    load();
    return () => {
      controller.abort();
      if (blobUrl) URL.revokeObjectURL(blobUrl);
    };
  }, [src]);

  return <track ref={ref} {...props} />;
}

export function SubtitleTracks({ subtitles }) {
  return subtitles.map(({ src, srt, language, label }) => {
    const Track = srt ? SrtTrack : "track";
    return (
      <Track
        key={src}
        src={src}
        kind="subtitles"
        srcLang={language}
        label={label}
      />
    );
  });
}
