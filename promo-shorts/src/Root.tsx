import {Composition} from 'remotion';
import {Ep01, DURATION, FPS} from './Ep01';
import {HookScene} from './3d/HookScene';
import {HOOK_FPS, HOOK_FRAMES} from './3d/script';
import {Episode} from './3d/Episode';
import {EP_FPS, EP_SECONDS} from './3d/ep01';
import {Short} from './3d/Short';
import {StyleFrame} from './v2/StyleFrame';
import {Long} from './3d/Long';
import {DioramaScene} from './diorama/Scene';
import {FPS as D_FPS, SECONDS as D_SECONDS} from './diorama/scene';
import {LONG_WARP} from './3d/long';
import {SHORT_FPS, SHORTS, type ShortId} from './3d/shorts';
import {FPS as H_FPS, HamaScene, SECONDS as H_SECONDS} from './eg/Scene';
import {AcScene, FPS as A_FPS, SECONDS as A_SECONDS} from './sa/Scene';
import {JawazScene, SECONDS as J_SECONDS} from './jawaz/Scene';
import {GaddahScene, SECONDS as G_SECONDS} from './gaddah/Scene';

export const Root = () => (
  <>
    <Composition id="sa-ac" component={AcScene} defaultProps={{preview: false}} durationInFrames={Math.ceil(A_SECONDS * A_FPS)} fps={A_FPS} width={1080} height={1920} />
    <Composition id="sa-ac-preview" component={AcScene} defaultProps={{preview: true}} durationInFrames={Math.ceil(A_SECONDS * 15)} fps={15} width={1080} height={1920} />
    <Composition id="sa-jawaz" component={JawazScene} defaultProps={{preview: false}} durationInFrames={Math.ceil(J_SECONDS * 30)} fps={30} width={1080} height={1920} />
    <Composition id="sa-jawaz-preview" component={JawazScene} defaultProps={{preview: true}} durationInFrames={Math.ceil(J_SECONDS * 15)} fps={15} width={1080} height={1920} />
    <Composition id="sa-gaddah" component={GaddahScene} defaultProps={{preview: false}} durationInFrames={Math.ceil(G_SECONDS * 30)} fps={30} width={1080} height={1920} />
    <Composition id="sa-gaddah-preview" component={GaddahScene} defaultProps={{preview: true}} durationInFrames={Math.ceil(G_SECONDS * 15)} fps={15} width={1080} height={1920} />
    <Composition id="eg-hama" component={HamaScene} defaultProps={{preview: false}} durationInFrames={Math.ceil(H_SECONDS * H_FPS)} fps={H_FPS} width={1080} height={1920} />
    <Composition id="eg-hama-preview" component={HamaScene} defaultProps={{preview: true}} durationInFrames={Math.ceil(H_SECONDS * 15)} fps={15} width={1080} height={1920} />
    <Composition id="diorama-day" component={DioramaScene} durationInFrames={Math.ceil(D_SECONDS * D_FPS)} fps={D_FPS} width={1080} height={1920} />
    {(['cast', 'room'] as const).map((view) => (
      <Composition key={view} id={`style-${view}`} component={StyleFrame} defaultProps={{view}} durationInFrames={1} fps={30} width={view === 'cast' ? 1920 : 1080} height={view === 'cast' ? 1200 : 1920} />
    ))}
    <Composition id="long-day" component={Long} durationInFrames={Math.ceil(LONG_WARP.seconds * SHORT_FPS)} fps={SHORT_FPS} width={1080} height={1920} />
    {(Object.keys(SHORTS) as ShortId[]).map((id) => (
      <Composition
        key={id}
        id={`short-${id}`}
        component={Short}
        defaultProps={{id}}
        durationInFrames={Math.round(SHORTS[id].seconds * SHORT_FPS)}
        fps={SHORT_FPS}
        width={1080}
        height={1920}
      />
    ))}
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
        key={`ep3d-${dialect}`}
        id={`ep01-3d-${dialect}`}
        component={Episode}
        defaultProps={{dialect}}
        durationInFrames={EP_SECONDS * EP_FPS}
        fps={EP_FPS}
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
