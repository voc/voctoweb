const AUTO = "auto";

// Only used when the manifest has no label for a video source.
const ROLE_LABELS = { main: "Video", alternate: "Slides" };

// A Shaka variant track is one combination of video source, quality and audio.
const AXES = {
  quality: (t) => ({ value: String(t.height), label: `${t.height}p` }),
  source: (t) => {
    const role = t.videoRoles?.[0] ?? "";
    return {
      value: `${role}|${t.videoLabel ?? ""}`,
      label: t.videoLabel || ROLE_LABELS[role] || role || "Video",
    };
  },
  audio: (t) => ({
    value: `${t.language}|${t.label ?? ""}`,
    label: t.label || t.language,
    language: t.language,
  }),
};

function optionsFor(axis, tracks) {
  return [...new Map(tracks.map(AXES[axis]).map((o) => [o.value, o])).values()];
}

// Calls onMenus({ quality, source, audio }) with the parameters for each
// OptionMenu, initially and whenever the tracks or the selection change.
// Returns a function that stops it.
export function setupShakaMenus(engine, onMenus) {
  const isAuto = () => engine.getConfiguration().abr.enabled;

  const select = (axis, value) => {
    const tracks = engine.getVariantTracks();
    const active = tracks.find((t) => t.active);
    const auto = axis === "quality" ? value === AUTO : isAuto();

    const wanted = {};
    for (const name in AXES) wanted[name] = AXES[name](active).value;
    if (value !== AUTO) wanted[axis] = value;
    const track = tracks.find((t) =>
      Object.keys(AXES).every((name) => AXES[name](t).value === wanted[name]),
    );

    // selectVariantTrack() makes Shaka adapt only between tracks with the exact
    // same codec string, which differs between our resolutions. Shaka drops that
    // again only if preferredVideo changes, so the codec is part of it while a
    // quality is pinned and left out for auto.
    const video = {
      role: track.videoRoles?.[0] ?? "",
      label: track.videoLabel ?? "",
    };
    if (!auto) video.codec = track.videoCodec;
    engine.configure({
      abr: { enabled: auto },
      preferredVideo: [video],
      preferredAudio: [{ language: track.language, label: track.label ?? "" }],
    });
    if (!auto) engine.selectVariantTrack(track, true);
    update();
  };

  const update = () => {
    const tracks = engine.getVariantTracks();
    const active = tracks.find((t) => t.active);
    if (!active) return;

    const menus = {};
    for (const axis in AXES) {
      menus[axis] = {
        options: optionsFor(axis, tracks),
        value: AXES[axis](active).value,
        onSelect: (value) => select(axis, value),
      };
    }

    const { quality } = menus;
    quality.options.sort((a, b) => b.value - a.value);
    if (quality.options.length > 1) {
      const label = isAuto() ? `Auto (${active.height}p)` : "Auto";
      quality.options.unshift({ value: AUTO, label });
      if (isAuto()) quality.value = AUTO;
    }

    onMenus(menus);
  };

  const events = ["trackschanged", "variantchanged", "adaptation"];
  events.forEach((e) => engine.addEventListener(e, update));
  update();
  return () => events.forEach((e) => engine.removeEventListener(e, update));
}
