Default video.js skin (10.10.0) from the shadcn registry, plain CSS variant:
https://shadcn.videojs.org/r/react/css/video.json

Changes from upstream:

- `ui/context-menu.tsx`: removed the feedback button, which 10.10.0 does not ship
- `video/menus/settings-menu.tsx`: uses our own `OptionMenu` for quality, source and audio,
  and adds our `AppearanceMenu`
- `ui/quality-menu.tsx`, `ui/audio-track-menu.tsx`: removed, replaced by `OptionMenu`
