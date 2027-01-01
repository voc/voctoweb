const COMMON_HEIGHTS = [
  2160, 1440, 1080, 720, 576, 540, 480, 360, 288, 240, 144,
];

// Some old recordings have unusual sizes, where "1022p" would look like a mistake.
function qualityLabel({ width, height }) {
  return COMMON_HEIGHTS.includes(height) ? `${height}p` : `${width}x${height}`;
}

function languageLabel({ language, original }) {
  const names = new Intl.DisplayNames(language, { type: "language" });
  const name = names.of(language);
  const label = name[0].toLocaleUpperCase(language) + name.slice(1);
  return original ? `${label} (Original)` : label;
}

// Every progressive file is one combination of video source, audio and quality,
// but not every combination exists: there are often slides or a low quality only
// with the original audio. So each menu offers what exists for the choices in
// the menus before it, in this order.
const AXES = {
  source: ({ slides }) =>
    slides
      ? { value: "slides", label: "Slides" }
      : { value: "video", label: "Video" },
  audio: (file) => ({
    value: file.language,
    label: languageLabel(file),
    language: file.language,
  }),
  quality: (file) => ({
    value: String(file.height),
    label: qualityLabel(file),
  }),
};

export function playableFiles(files) {
  const video = document.createElement("video");
  const playable = files.filter(({ type }) => video.canPlayType(type));
  // Let the browser report the error if there are none
  return playable.length ? playable : files;
}

// Picks the files for the wanted value per axis. Where there is no such file, or
// nothing is wanted, the first file decides. Returns the matching files, which
// only differ in their format, and the options and value for each OptionMenu.
export function selectFiles(files, wanted) {
  const menus = {};
  for (const [axis, describe] of Object.entries(AXES)) {
    const options = [
      ...new Map(files.map(describe).map((o) => [o.value, o])).values(),
    ];
    const { value } =
      options.find((o) => o.value === wanted[axis]) ?? options[0];
    menus[axis] = { options, value };
    files = files.filter((file) => describe(file).value === value);
  }
  menus.quality.options.sort((a, b) => b.value - a.value);
  return { files, menus };
}
