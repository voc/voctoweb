import { useState } from "react";
import { Video, VideoPlayer } from "@videojs/react/video";
import { ShakaVideo } from "@videojs/react/media/shaka-video";
import { VideoSkin } from "@/components/videojs/video/skin";
import "./player.css";

function DashVideo({ config }) {
  const [source] = useState({
    src: config.dash,
    engine: {
      shaka: {
        preferredVideo: [{ role: "main" }],
        preferredAudio: [{ language: config.language }],
      },
    },
  });
  // TODO: fall back to the progressive files where Shaka is not supported
  return <ShakaVideo source={source} playsInline crossOrigin="anonymous" />;
}

function ProgressiveVideo({ config }) {
  return (
    <Video playsInline crossOrigin="anonymous" preload="metadata">
      {config.sources.map(({ src, type }) => (
        <source key={src} src={src} type={type} />
      ))}
    </Video>
  );
}

// TODO: time deep links, timelens, subtitles, CDN fallback
export function Player({ config }) {
  return (
    <VideoPlayer>
      <VideoSkin>
        {config.dash ? (
          <DashVideo config={config} />
        ) : (
          <ProgressiveVideo config={config} />
        )}
      </VideoSkin>
    </VideoPlayer>
  );
}
