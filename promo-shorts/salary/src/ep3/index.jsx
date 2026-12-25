import React from 'react';
import {AbsoluteFill} from 'remotion';
import {registerRoot,Composition} from 'remotion';
import {episode} from '../episode';
import * as N from './film';
import {Frame3,Bug3,Sweep,K} from './kit3';
import VO from './vo.json';
import EDIT from './edit.json';
const SFX=[['chime','hook',.35,0,.35],['deep','hook','تسعة',0,.7],['vanish','hook','تختفي',0,.8],['whoosh','hook','محد',0,.3],['pop','hook','ومحد',0,.35],['deep','hook','مين',0,.8],
 ['deep','sting',.1,0,.9],['logo','sting',.35,0,.8],
 ['switch','who','فتح',0,.6],['whoosh','who','يمكن',0,.3],['pop','who','مواقف',0,.4],['stamp','who','لا',0,.7],['whoosh','who','يمكن',1,.3],['pop','who','قهوة',0,.4],['stamp','who','برضو',0,.7],['stamp','who','مو',0,.7],
 ['deep','twist','ارجعوا',0,.7],['chime','twist','لأول',0,.35],
 ...Array.from({length:12},(_,n)=>['pop','more','شهر',0,.16,n*.27]),['deep','more','ورا',1,.6],['whoosh','more','ليلة',0,.3],['pop','more','ضغط',0,.4],['whoosh','more','جرّب',0,.3],['switch','more','مجانًا',0,.8],['deep','more','مجانًا',0,.4,.4],['stamp','more','ونسى',0,.6],
 ['deep','father','أبو',0,.6],['stamp','father','نفسه',0,.8],['boom','father','نفسه',0,.7],
 ['coin','waste','تسعة',0,.4],['pop','waste','أربعة',0,.4],['deep','waste','ستمية',0,.8],['vanish','waste','مباراة',0,.5],['whoosh','waste','في',0,.3],['chime','waste','اثنين',0,.4],['stamp','waste','نسوا',0,.4],
 ['switch','reveal',.05,0,.4],['logo','reveal','زادو',0,.9],
 ['whoosh','features',0,0,.35],['pop','features','الشهر',0,.5],['pop','features','أول',0,.5],['chime','features','وقبل',0,.6,.12],['logo','features','زادو',0,.35],
 ['deep','family','ما',1,.5],['chime','cta','لغى',0,.5],['pop','cta','صارت',0,.4],['logo','cta','زاد',0,.6],['pop','cta','حمّله',0,.4],['pop','cta','واكتب',0,.5],
 ['logo','outro','بيت',0,.8,-.1],['whoosh','outro','والحلقة',0,.3],['stamp','outro','قسطين',0,.6],['deep','outro','وراتب',0,.8]];
const E=episode({VO,EDIT,voice:'v_ep3',Sting:N.Sting,sting:2.2,SFX,turn:['reveal','زادو'],music:['m3_case','m3_warm',.2],Frame:Frame3,TopBug:Bug3,capOn:'#fff',capOff:'#f3dcae99',Trans:Sweep,
 scenes:{hook:N.Hook,who:N.Who,twist:N.Twist,more:N.More,waste:N.Waste,father:N.Father,reveal:N.Reveal,features:N.Features,family:N.Family,cta:N.Cta,outro:N.Outro},
 TEARS:[['who'],['more'],['waste'],['features'],['cta'],['outro']],noBug:(by)=>[by.cta.from+EDIT.cuts.cta.find(x=>x.id==='3j2').s,by.outro.from],
 capTop:()=>false,capHide:(l,u)=>(l.id==='hook'&&u>=l.at('طيب')-.05)||(l.id==='twist'&&u>=l.at('ارجعوا')-.05)||l.id==='father'||(l.id==='family'),overlay:<AbsoluteFill style={{background:'linear-gradient(#0000 66%,#05091500 71%,#050915b0 78%,#050915cc 88%,#050915)'}}/>});
registerRoot(()=><Composition id="ep3" component={E.Video} width={1080} height={1920} fps={30} durationInFrames={E.TOTAL}/>);
