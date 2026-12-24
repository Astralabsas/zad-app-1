import React from 'react';
import {registerRoot,Composition} from 'remotion';
import {episode} from '../episode';
import * as N from './film';
import VO from './vo.json';
import EDIT from './edit.json';
const SFX=[['pop','hook','كيسين',0,.6],['stamp','hook','ما',0,.7],['whoosh','hook','واليوم',0,.5,-.08],['boom','hook','وشايلة',0,.7,-.04],['stamp','hook','الثالث',0,1],['switch','hook','طيب',0,.8,-.05],['boom','hook','مين',0,.8],
 ['whoosh','sting',0,0,.5],['stamp','sting',.2,0,1],['boom','sting',.22,0,.7],['logo','sting',.3,0,.8],
 ['paper','who','تحقيق',0,.6],['whoosh','who','الكيس',0,.5],['coin','who','عرض',0,.5],['shutter','who','عرض',0,.4,.15],['whoosh','who','والثاني',0,.5],['pop','who','البيت',0,.5],['shutter','who','الرز',0,.4,.15],['whoosh','who','والثالث',0,.5],['boom','who','ولقتها',0,.5],['stamp','who','فاضية',0,.9],
 ['chime','twist','صح',0,.5],['stamp','twist','صح',0,.8],['switch','twist','بس',0,.6],['boom','twist','محد',0,.7],
 ['pop','more','ثلاث',0,.6],['pop','more','وطحينة',0,.6],['whoosh','more','والخبز',0,.6],['pop','more','كل',0,.6],['pop','more','كل',0,.6,.45],['pop','more','كل',0,.6,.9],['stamp','more','ومحد',0,1],
 ['whoosh','waste','المملكة',0,.5],['boom','waste','خمسمية',0,.9],['stamp','waste','كل',0,.9],
 ['switch','father','كان',1,.7],['boom','father','عندنا',0,.9],['switch','reveal',0,0,.6],['logo','reveal','زادو',0,.9],['boom','reveal','زادو',0,.5],
 ['pop','features','وحدة',0,.6],['whoosh','features','فهد',0,.4],['pop','features','رز',0,.7],['whoosh','features','وطلع',0,.6],['pop','features','اثنين',0,.6],['stamp','features','مو',0,.8],['whoosh','features','وأبو',0,.5],['pop','features','الخبز',0,.7],['chime','features','المخزن',0,.4],['pop','features','عندنا',0,.6],['pop','features','ويرد',0,.7],
 ['whoosh','family','البيت',0,.5],['pop','family','الأب',0,.5],['pop','family','والأم',0,.5],['pop','family','والعيال',0,.5],['shutter','family','الجدة',0,1,.15],
 ['whoosh','cta','الجدة',0,.6],['stamp','cta','للحارة',0,.8],['chime','cta','زاد',0,.8],['pop','cta','حمله',0,.5],['stamp','cta','واكتب',0,.6],
 ['logo','outro','بيت',0,.9,-.1],['stamp','outro','والحلقة',0,.7],['coin','outro','تسعة',0,.7],['stamp','outro','وين',0,.9]];
const E=episode({VO,EDIT,voice:'v_ep2',Sting:N.Sting,SFX,turn:['reveal','زادو'],
 scenes:{hook:N.Hook,who:N.Who,twist:N.Twist,more:N.More,waste:N.Waste,father:N.Father,reveal:N.Reveal,features:N.Features,family:N.Family,cta:N.Cta,outro:N.Outro},
 TEARS:[['who','#f4ecd6'],['more','#0f3f4d'],['cta','#dcc9a3']],noBug:(by)=>[by.cta.from+EDIT.cuts.cta.find(x=>x.id==='z23').s,by.outro.from],
 capTop:(l,u)=>l.id==='family'&&u<l.at('وحتى')-.05,capHide:(l,u)=>l.id==='family'&&u>l.at('الجدة')+.15});
registerRoot(()=><Composition id="ep2" component={E.Video} width={1080} height={1920} fps={30} durationInFrames={E.TOTAL}/>);
