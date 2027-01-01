Default video.js skin (10.10.0) from the shadcn registry, plain CSS variant:
https://shadcn.videojs.org/r/react/css/video.json

Changes from upstream:

- `ui/context-menu.tsx`: removed the feedback button, which 10.10.0 does not ship
- `video/menus/settings-menu.tsx`: uses our own `OptionMenu` for quality, source and audio,
  and adds our `AppearanceMenu`
- `video/layout/controls.tsx`, `video/display/status-indicators.tsx`: the center play button
  and the play/pause flash get the class for our artwork, see `play-artwork.css`
- `video/skin.css`: removed the colors and sizes of `.video-controls-center-play`
- `ui/quality-menu.tsx`, `ui/audio-track-menu.tsx`: removed, replaced by `OptionMenu`
- `ui/error-dialog.tsx`: uses our `ErrorDescription`, which explains the error and also shows
  the original message
