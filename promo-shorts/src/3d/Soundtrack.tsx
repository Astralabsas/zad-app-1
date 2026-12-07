import React from 'react';
import {Audio, Sequence, staticFile, useVideoConfig} from 'remotion';
import {ease} from './math';
import type {Line} from './script';

/** [اسم الملف في public، الزمن، علو الصوت] */
export type Cue = [string, number, number];

const MUSIC = 0.3;
const DUCKED = 0.09;

/** موسيقى بتوطى وقت الكلام، وفوقها المؤثرات */
export const Soundtrack = ({cues, lines}: {cues: Cue[]; lines: Line[]}) => {
  const {fps, durationInFrames} = useVideoConfig();
  const music = (frame: number) => {
    const t = frame / fps;
    const speaking = Math.max(0, ...lines.map((l) => ease(t, l.start - 0.25, l.start) * (1 - ease(t, l.end, l.end + 0.35))));
    const fadeOut = 1 - ease(t, durationInFrames / fps - 0.6, durationInFrames / fps);
    return (MUSIC - (MUSIC - DUCKED) * speaking) * fadeOut;
  };
  return (
    <>
      <Audio src={staticFile('audio/music.mp3')} volume={music} />
      {cues.map(([file, at, volume]) => (
        <Sequence key={`${file}-${at}`} from={Math.round(at * fps)}>
          <Audio src={staticFile(file)} volume={volume} />
        </Sequence>
      ))}
    </>
  );
};
