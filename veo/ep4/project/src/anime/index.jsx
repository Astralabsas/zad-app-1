import React from 'react';
import {registerRoot, Composition} from 'remotion';
import {Film, FPS, LEN} from './film';

registerRoot(() => <Composition id="anime" component={Film} durationInFrames={LEN * FPS} fps={FPS} width={1080} height={1920} />);
