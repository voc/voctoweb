import { useEffect, useState } from "react";
import { Video, VideoPlayer } from "@videojs/react/video";
import { ShakaVideo } from "@videojs/react/media/shaka-video";
import { VideoSkin } from "@/components/videojs/video/skin";
import { MenusContext } from "./option-menu.jsx";
import { setupShakaMenus } from "./shaka-menus.js";
import "./player.css";

function DashVideo({ config, onMenus }) {
  const [adapter, setAdapter] = useState(null);
  const [source] = useState({
    src: config.dash,
    engine: {
      shaka: {
        preferredVideo: [{ role: "main" }],
        preferredAudio: [{ language: config.language }],
      },
    },
  });

  useEffect(() => {
    // TODO: fall back to the progressive files where Shaka is not supported
    if (!adapter?.engine) return;
    return setupShakaMenus(adapter.engine, onMenus);
  }, [adapter, onMenus]);

  return (
    <ShakaVideo
      mediaRef={setAdapter}
      source={source}
      playsInline
      crossOrigin="anonymous"
    />
  );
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
  const [menus, setMenus] = useState({});
  return (
    <MenusContext value={menus}>
      <VideoPlayer>
        <VideoSkin>
          {config.dash ? (
            <DashVideo config={config} onMenus={setMenus} />
          ) : (
            <ProgressiveVideo config={config} />
          )}
        </VideoSkin>
      </VideoPlayer>
    </MenusContext>
  );
}
