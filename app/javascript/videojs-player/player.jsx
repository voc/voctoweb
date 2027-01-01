import {
  useCallback,
  useEffect,
  useLayoutEffect,
  useMemo,
  useRef,
  useState,
} from "react";
import { useMedia } from "@videojs/react";
import { Video, VideoPlayer } from "@videojs/react/video";
import { ShakaVideo } from "@videojs/react/media/shaka-video";
import { VideoSkin } from "@/components/videojs/video/skin";
import { readLink } from "../link-hash.js";
import { setupMediaSession } from "../media-session.js";
import { AppearanceContext, useAppearance } from "./appearance.jsx";
import { setupCdnFallback } from "./cdn-fallback.js";
import { withSupportedDash } from "./dash-support.js";
import { DeepLinks, sameLanguage } from "./deep-links.js";
import { playableFiles, selectFiles } from "./file-menus.js";
import { forcedMirror, resolveOnMirror } from "./mirror.js";
import { MenusContext } from "./option-menu.jsx";
import { Postroll } from "./postroll.jsx";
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

function DashVideo({ config, language, onMenus }) {
  const [adapter, setAdapter] = useState(null);
  const [source] = useState({
    src: config.dash,
    engine: {
      shaka: {
        preferredVideo: [{ role: "main" }],
        preferredAudio: [language, config.language]
          .filter(Boolean)
          .map((language) => ({ language })),
      },
    },
  });

  // Not in the effect below, which would run after the manifest request started.
  const attachAdapter = useCallback((adapter) => {
    if (adapter?.engine) setupCdnFallback(adapter.engine);
    setAdapter(adapter);
  }, []);

  useEffect(() => {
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

// Browsers only look at new <source> elements when told to, and then start over.
function useReload(files) {
  const media = useMedia();
  const loaded = useRef(files[0].src);

  useLayoutEffect(() => {
    if (!media || loaded.current === files[0].src) return;
    loaded.current = files[0].src;
    const { currentTime, playbackRate, paused } = media;
    media.load();
    media.currentTime = currentTime;
    media.playbackRate = playbackRate;
    if (!paused) media.play().catch(() => {}); // e.g. switched again meanwhile
  }, [media, files]);
}

function ProgressiveVideo({ config, language, onMenus }) {
  const [wanted, setWanted] = useState(() => ({
    audio: config.sources.find((s) => sameLanguage(s.language, language))
      ?.language,
  }));
  const playable = useMemo(
    () => playableFiles(config.sources),
    [config.sources],
  );
  const { files, menus } = useMemo(
    () => selectFiles(playable, wanted),
    [playable, wanted],
  );
  useReload(files);

  useEffect(() => {
    const withHandlers = {};
    for (const axis in menus) {
      const onSelect = (value) => setWanted((w) => ({ ...w, [axis]: value }));
      withHandlers[axis] = { ...menus[axis], onSelect };
    }
    onMenus(withHandlers);
  }, [menus, onMenus]);

  return (
    <Video playsInline crossOrigin="anonymous" preload="metadata">
      {files.map(({ src, type }) => (
        <source key={src} src={src} type={type} />
      ))}
      <SubtitleTracks subtitles={config.subtitles} />
    </Video>
  );
}

export function Player({ config: serverConfig }) {
  const [originalConfig] = useState(() => withSupportedDash(serverConfig));
  const [link] = useState(readLink);
  const config = useMirroredConfig(originalConfig);
  useEffect(setupMediaSession, []);
  const [menus, setMenus] = useState({});
  const appearance = useAppearance();
  const { dash, sources, language, thumbnails, timeline } = originalConfig;
  const defaultLanguage = dash ? language : sources[0]?.language;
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
            {config?.dash && (
              <DashVideo
                config={config}
                language={link.language}
                onMenus={setMenus}
              />
            )}
            {config && !config.dash && (
              <ProgressiveVideo
                config={config}
                language={link.language}
                onMenus={setMenus}
              />
            )}
            <Postroll src={originalConfig.postroll} />
          </VideoSkin>
          {thumbnails && <Timelens src={thumbnails} />}
          {config && <ViewCounter config={config} />}
          {config && (
            <DeepLinks link={link} defaultLanguage={defaultLanguage} />
          )}
        </VideoPlayer>
      </MenusContext>
    </AppearanceContext>
  );
}
