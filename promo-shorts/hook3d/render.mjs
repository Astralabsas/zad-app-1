import {createServer} from 'node:http';import {readFile,mkdir,writeFile} from 'node:fs/promises';import path from 'node:path';
const here=path.dirname(new URL(import.meta.url).pathname),lib=path.join(here,'../lemolib/node_modules');
const {chromium}=await import(path.join(lib,'playwright-core/index.mjs'));
const srv=createServer(async(q,r)=>{try{const u=decodeURIComponent(q.url.split('?')[0]);const f=u.startsWith('/lib/')?path.join(lib,path.normalize(u.slice(5))):path.join(here,path.normalize(u));
  r.setHeader('content-type',f.endsWith('.js')?'text/javascript':f.endsWith('.html')?'text/html':'application/octet-stream');r.end(await readFile(f))}catch{r.statusCode=404;r.end()}});
await new Promise(o=>srv.listen(0,'127.0.0.1',o));
const br=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const pg=await br.newPage({viewport:{width:1080,height:1920}});pg.on('pageerror',e=>console.error('PAGE',e.message));pg.on('console',m=>m.type()==='error'&&console.error(m.text()));
await pg.goto(`http://127.0.0.1:${srv.address().port}/index.html`);await pg.waitForFunction(()=>window.ready,null,{timeout:90000});
const mode=process.argv[2];await mkdir(path.join(here,'frames'),{recursive:true});
const shot=async(t,f)=>{await pg.evaluate(t=>window.frame(t),t);await pg.screenshot({path:f,type:'jpeg',quality:92})};
if(mode==='stills'){for(const [i,t] of [.5,1.6,3.2,5].entries())await shot(t,path.join(here,`s${i}.jpg`))}
else{for(let i=0;i<180;i++)await shot(i/30,path.join(here,'frames',String(i).padStart(4,'0')+'.jpg'))}
await br.close();srv.close();
