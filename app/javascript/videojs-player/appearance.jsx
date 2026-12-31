import { createContext, useContext, useState } from "react";
import { Menu } from "@videojs/react";
import { CheckIcon, ControlsIcon } from "@videojs/react/icons";
import { MenuChevron } from "@/components/videojs/ui/menu-chevron";
import { RadioItem } from "@/components/videojs/ui/radio-item";
import "./appearance.css";

// Sizes are in appearance.css
const SCALES = [
  { value: "compact", label: "Compact" },
  { value: "normal", label: "Normal" },
  { value: "large", label: "Large" },
];

// State that is remembered in the browser. Ignores stored values that are not
// (or no longer) allowed.
function useStored(key, initial, allowed) {
  const storageKey = `videojs-player-${key}`;
  const [value, setValue] = useState(() => {
    const stored = localStorage.getItem(storageKey);
    return allowed.includes(stored) ? stored : initial;
  });
  const store = (value) => {
    localStorage.setItem(storageKey, value);
    setValue(value);
  };
  return [value, store];
}

// The viewer's appearance settings, and the setters for them
export function useAppearance() {
  const [scale, setScale] = useStored(
    "ui-scale",
    "normal",
    SCALES.map((s) => s.value),
  );
  const [timelens, setTimelens] = useStored("timelens", "on", ["on", "off"]);
  return {
    scale,
    setScale,
    timelens: timelens === "on",
    setTimelens: (enabled) => setTimelens(enabled ? "on" : "off"),
  };
}

// The result of useAppearance, plus hasTimelens: whether the talk has one
export const AppearanceContext = createContext(null);

// Submenu of the settings menu with all appearance settings on one page
export function AppearanceMenu() {
  const appearance = useContext(AppearanceContext);
  if (!appearance) return null;
  const { scale, setScale, timelens, setTimelens, hasTimelens } = appearance;

  return (
    <Menu.Root>
      <Menu.Trigger className="media-menu-trigger-item">
        <ControlsIcon className="media-menu-trigger-item-icon" />
        <span>Appearance</span>
        <span className="media-menu-hint">
          <MenuChevron />
        </span>
      </Menu.Trigger>
      <Menu.Content className="media-menu-content">
        <Menu.Item className="media-menu-back-item">
          <MenuChevron back />
          <span>Appearance</span>
        </Menu.Item>
        <Menu.Separator className="media-menu-separator" />
        {hasTimelens && (
          <>
            <Menu.CheckboxItem
              className="media-menu-checkbox-item"
              checked={timelens}
              onCheckedChange={setTimelens}
            >
              <span>Timelens</span>
              <Menu.ItemIndicator
                forceMount
                className="media-menu-checkbox-item-indicator"
              >
                <CheckIcon className="media-menu-checkbox-item-icon" />
              </Menu.ItemIndicator>
            </Menu.CheckboxItem>
            <Menu.Separator className="media-menu-separator" />
          </>
        )}
        <div className="appearance-menu-label" aria-hidden="true">
          UI scale
        </div>
        <Menu.RadioGroup
          className="media-menu-radio-group"
          aria-label="UI scale"
          value={scale}
          onValueChange={setScale}
        >
          {SCALES.map((s) => (
            <RadioItem key={s.value} value={s.value}>
              <span>{s.label}</span>
            </RadioItem>
          ))}
        </Menu.RadioGroup>
      </Menu.Content>
    </Menu.Root>
  );
}
