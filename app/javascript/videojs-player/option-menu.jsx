import { createContext, useContext } from "react";
import { Menu } from "@videojs/react";
import { MenuChevron } from "@/components/videojs/ui/menu-chevron";
import { RadioItem } from "@/components/videojs/ui/radio-item";

// Parameters for the menus by name: { options: [{ value, label }], value, onSelect }
// Audio options also have a language, which is used for links.
export const MenusContext = createContext({});

// Single-choice submenu of the settings menu. It only renders what it is given
// and does not know where the options come from. With a single option it is
// disabled, but still shows what is selected.
export function OptionMenu({ name, label, icon: Icon }) {
  const menu = useContext(MenusContext)[name];
  if (!menu) return null;
  const { options, value, onSelect } = menu;

  return (
    <Menu.Root>
      <Menu.Trigger
        className="media-menu-trigger-item"
        disabled={options.length < 2}
      >
        <Icon className="media-menu-trigger-item-icon" />
        <span>{label}</span>
        <span className="media-menu-hint">
          <span className="media-menu-hint-label">
            {options.find((o) => o.value === value)?.label}
          </span>
          <MenuChevron />
        </span>
      </Menu.Trigger>
      <Menu.Content className="media-menu-content">
        <Menu.Item className="media-menu-back-item">
          <MenuChevron back />
          <span>{label}</span>
        </Menu.Item>
        <Menu.Separator className="media-menu-separator" />
        <Menu.RadioGroup
          className="media-menu-radio-group"
          aria-label={label}
          value={value}
          onValueChange={onSelect}
        >
          {options.map((o) => (
            <RadioItem key={o.value} value={o.value}>
              <span>{o.label}</span>
            </RadioItem>
          ))}
        </Menu.RadioGroup>
      </Menu.Content>
    </Menu.Root>
  );
}
