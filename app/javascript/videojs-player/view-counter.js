import { useEffect, useRef } from "react";
import { useMedia } from "@videojs/react";

// Reports a view when a file starts playing for the first time. The server finds
// the recording by its filename, and ignores repeated views.
export function ViewCounter({ config }) {
  const media = useMedia();
  const counted = useRef(null);

  useEffect(() => {
    if (!media) return;
    const count = () => {
      const src = config.dash ?? media.currentSrc;
      if (counted.current === src) return;
      counted.current = src;
      fetch("/public/recordings/count", {
        method: "POST",
        body: new URLSearchParams({ event_id: config.eventId, src }),
      }).catch(() => {}); // not important enough to bother anyone
    };
    media.addEventListener("playing", count);
    return () => media.removeEventListener("playing", count);
  }, [media, config]);

  return null;
}
