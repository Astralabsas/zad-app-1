import {Composition} from 'remotion';
import {Ep01, DURATION, FPS} from './Ep01';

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
  </>
);
