/** @jsxImportSource react */

import { PipEnterIcon, SpeechIcon, SwitchesIcon } from '@videojs/react/icons';
import type { ComponentProps } from 'react';

import { CaptionsSubmenu } from '@/components/videojs/ui/captions-submenu';
import { PlaybackRateSubmenu } from '@/components/videojs/ui/playback-rate-submenu';
import { SettingsMenu } from '@/components/videojs/ui/settings-menu';

import { AppearanceMenu } from '../../../../../appearance.jsx';
import { OptionMenu } from '../../../../../option-menu.jsx';

export type VideoSettingsMenuProps = Omit<NonNullable<ComponentProps<typeof SettingsMenu>>, 'children'>;

export function VideoSettingsMenu(props: VideoSettingsMenuProps = {}) {
  return (
    <SettingsMenu {...props}>
      <OptionMenu name="quality" label="Quality" icon={SwitchesIcon} />
      <OptionMenu name="source" label="Source" icon={PipEnterIcon} />
      <OptionMenu name="audio" label="Audio" icon={SpeechIcon} />
      <PlaybackRateSubmenu />
      <CaptionsSubmenu />
      <AppearanceMenu />
    </SettingsMenu>
  );
}
