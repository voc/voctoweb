import { useEffect, useState } from "react";
import { Video, VideoPlayer } from "@videojs/react/video";
import { ShakaVideo } from "@videojs/react/media/shaka-video";
import { VideoSkin } from "@/components/videojs/video/skin";
import { forcedMirror, resolveOnMirror } from "./mirror.js";
import { MenusContext } from "./option-menu.jsx";
import { setupShakaMenus } from "./shaka-menus.js";
import "./player.css";

// Replaces the source URLs in the config with those on the forced mirror, if any.
// Returns null until they are resolved.
function useMirroredConfig(config) {
  const [mirror] = useState(forcedMirror);
  const [resolved, setResolved] = useState(mirror ? null : config);

  useEffect(() => {
    if (!mirror) return;
    let stale = false;
    const resolve = async () => {
      const dash = config.dash && (await resolveOnMirror(config.dash, mirror));
      // DASH talks don't use the progressive files
      const sources = dash
        ? config.sources
        : await Promise.all(
            config.sources.map(async (s) => ({
              ...s,
              src: await resolveOnMirror(s.src, mirror),
            })),
          );
      if (!stale) setResolved({ ...config, dash, sources });
    };
    resolve();
    return () => {
      stale = true;
    };
  }, [config, mirror]);

  return resolved;
}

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
export function Player({ config: originalConfig }) {
  const config = useMirroredConfig(originalConfig);
  const [menus, setMenus] = useState({});
  return (
    <MenusContext value={menus}>
      <VideoPlayer>
        <VideoSkin>
          {config?.dash && <DashVideo config={config} onMenus={setMenus} />}
          {config && !config.dash && <ProgressiveVideo config={config} />}
        </VideoSkin>
      </VideoPlayer>
    </MenusContext>
  );
}
