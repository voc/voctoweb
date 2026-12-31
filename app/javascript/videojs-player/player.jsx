import { useCallback, useEffect, useState } from "react";
import { Video, VideoPlayer } from "@videojs/react/video";
import { ShakaVideo } from "@videojs/react/media/shaka-video";
import { VideoSkin } from "@/components/videojs/video/skin";
import { readLink } from "../link-hash.js";
import { AppearanceContext, useAppearance } from "./appearance.jsx";
import { setupCdnFallback } from "./cdn-fallback.js";
import { DeepLinks, preferLanguage } from "./deep-links.js";
import { forcedMirror, resolveOnMirror } from "./mirror.js";
import { MenusContext } from "./option-menu.jsx";
import { setupShakaMenus } from "./shaka-menus.js";
import { SubtitleTracks } from "./subtitles.jsx";
import { Timelens, timelineProps } from "./timelens.js";
import { ViewCounter } from "./view-counter.js";
import "./play-artwork.css";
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
        preferredAudio: config.languages.map((language) => ({ language })),
      },
    },
  });

  // Not in the effect below, which would run after the manifest request started.
  const attachAdapter = useCallback((adapter) => {
    if (adapter?.engine) setupCdnFallback(adapter.engine);
    setAdapter(adapter);
  }, []);

  useEffect(() => {
    // TODO: fall back to the progressive files where Shaka is not supported
    if (!adapter?.engine) return;
    return setupShakaMenus(adapter.engine, onMenus);
  }, [adapter, onMenus]);

  return (
    <ShakaVideo
      mediaRef={attachAdapter}
      source={source}
      playsInline
      crossOrigin="anonymous"
    >
      <SubtitleTracks subtitles={config.subtitles} />
    </ShakaVideo>
  );
}

function ProgressiveVideo({ config }) {
  return (
    <Video playsInline crossOrigin="anonymous" preload="metadata">
      {config.sources.map(({ src, type }) => (
        <source key={src} src={src} type={type} />
      ))}
      <SubtitleTracks subtitles={config.subtitles} />
    </Video>
  );
}

export function Player({ config: originalConfig }) {
  const [link] = useState(readLink);
  const [linkedConfig] = useState(() =>
    preferLanguage(originalConfig, link.language),
  );
  const config = useMirroredConfig(linkedConfig);
  const [menus, setMenus] = useState({});
  const appearance = useAppearance();
  const { dash, sources, languages, thumbnails, timeline } = originalConfig;
  const defaultLanguage = dash ? languages[0] : sources[0]?.language;
  // It would cover the linked frame
  const poster = link.time === null ? originalConfig.poster : null;
  return (
    <AppearanceContext value={{ ...appearance, hasTimelens: !!timeline }}>
      <MenusContext value={menus}>
        <VideoPlayer poster={poster ?? undefined}>
          <VideoSkin
            data-ui-scale={appearance.scale}
            {...timelineProps(appearance.timelens && timeline)}
          >
            {config?.dash && <DashVideo config={config} onMenus={setMenus} />}
            {config && !config.dash && <ProgressiveVideo config={config} />}
          </VideoSkin>
          {thumbnails && <Timelens src={thumbnails} />}
          {config && <ViewCounter config={config} />}
          {config && (
            <DeepLinks
              link={link}
              config={config}
              defaultLanguage={defaultLanguage}
            />
          )}
        </VideoPlayer>
      </MenusContext>
    </AppearanceContext>
  );
}
