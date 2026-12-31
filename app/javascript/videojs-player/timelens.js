import { useEffect } from "react";
import { useCreateTextTrack, usePlayer } from "@videojs/react";
import "./timelens.css";

const toSeconds = (time) =>
  time.split(":").reduce((total, part) => total * 60 + Number(part), 0);

// Timelens writes the sprite position as `sheet.jpg?xywh=x,y,w,h`, but Video.js
// only understands the standard `#xywh=`, so we parse the file ourselves. Accepts
// both, so that fixing the timelens files won't break this. Image URLs are
// relative to the file, Video.js resolves them.
export function parseTimelens(vtt) {
  const cue = /^([\d:.]+)[ \t]+-->[ \t]+([\d:.]+).*\r?\n(.+)/gm;
  const position = /[?#]xywh=(?:pixel:)?(\d+),(\d+),(\d+),(\d+)\s*$/;
  return Array.from(vtt.matchAll(cue), ([, start, end, image]) => {
    const url = image.replace(position, "").trim();
    const [x, y, width, height] =
      image.match(position)?.slice(1).map(Number) ?? [];
    return {
      startTime: toSeconds(start),
      endTime: toSeconds(end),
      // Without a position the cue is a whole image
      value: width ? { url, width, height, coords: { x, y } } : { url },
    };
  });
}

// Props for the skin to use the timeline image as a thick seekbar, see timelens.css.
export function timelineProps(url) {
  if (!url) return {};
  return {
    className: "has-timeline",
    style: { "--timeline-image": `url(${JSON.stringify(url)})` },
  };
}

// Shows the timelens images in the seekbar preview.
export function Timelens({ src }) {
  useCreateTextTrack({
    kind: "metadata",
    label: "thumbnails",
    src,
    format: parseTimelens,
  });
  const { cues, src: base, crossOrigin } =
    usePlayer((state) => state.thumbnailsTrack) ?? {};
  const started = usePlayer((state) => state.started);

  // A talk has several MB of sprite sheets. Load them once playback starts, so
  // that scrubbing is instant without costing visitors who never press play.
  useEffect(() => {
    if (!started || !base) return;
    const urls = cues.map((cue) => new URL(cue.value.url, base).href);
    for (const url of new Set(urls)) {
      const image = new Image();
      // Has to match the preview image to be reused from the cache
      image.crossOrigin = crossOrigin;
      image.src = url;
    }
  }, [started, cues, base, crossOrigin]);

  return null;
}
