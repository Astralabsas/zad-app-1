import {Composition} from 'remotion';
import {Ep01, DURATION, FPS} from './Ep01';
import {HookScene} from './3d/HookScene';
import {HOOK_FPS, HOOK_FRAMES} from './3d/script';

export const Root = () => (
  <>
    {(['eg', 'sa'] as const).map((dialect) => (
      <Composition
        key={dialect}
        id={`ep01-${dialect}`}
        component={Ep01}
        defaultProps={{dialect}}
        durationInFrames={DURATION}
        fps={FPS}
        width={1080}
        height={1920}
      />
    ))}
    {(['eg', 'sa'] as const).map((dialect) => (
      <Composition
        key={`hook-${dialect}`}
        id={`hook3d-${dialect}`}
        component={HookScene}
        defaultProps={{dialect}}
        durationInFrames={HOOK_FRAMES}
        fps={HOOK_FPS}
        width={1080}
        height={1920}
      />
    ))}
  </>
);
