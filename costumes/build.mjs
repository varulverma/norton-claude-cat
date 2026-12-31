// node costumes/build.mjs         draws the costumes in ../norton.html again, the ones whose recipe, coat or poses changed. The page does the same when you press Save to the app.
// node costumes/build.mjs check   looks at every costume in every pose: is anything cut off, are his eyes there, and does all of him stay inside the picture while he comes out?
import { readFileSync, writeFileSync } from 'node:fs'; import { fileURLToPath } from 'node:url';
const file = fileURLToPath(new URL('../norton.html', import.meta.url)), raw = readFileSync(file, 'utf8'), page = raw.replace(/\r\n/g, '\n'), rule = '// ' + '-'.repeat(64) + ' ';
const between = (a, b) => { const i = page.indexOf(a), j = page.indexOf(b, i); if (i < 0 || j < 0) throw Error('not found: ' + a); return page.slice(i, j) };
const json = between('<script type="application/json" id="norton-data">', '</script>').replace(/^.*\n/, '');

// just enough of a browser for his page to draw him here
export class Canvas { style={}; #w=300;#h=150; d=null; get width(){return this.#w} set width(v){this.#w=Math.round(v);this.d=null} get height(){return this.#h} set height(v){this.#h=Math.round(v);this.d=null}
 px(){return this.d??=new Uint32Array(this.#w*this.#h)}
 getContext(){return this.ctx??=new Ctx(this)}
 toDataURL(){return 'data:,'} }
class Ctx { constructor(c){this.c=c;this.t=[0,0,1];this.s=[]} set fillStyle(v){this.f=(255<<24|parseInt(v.slice(5,7),16)<<16|parseInt(v.slice(3,5),16)<<8|parseInt(v.slice(1,3),16))>>>0}
 save(){this.s.push([...this.t])} restore(){this.t=this.s.pop()} translate(x,y){this.t[0]+=x*this.t[2];this.t[1]+=y} scale(x){this.t[2]*=x}
 clearRect(x,y,w,h){this.rect(x,y,w,h,0)} fillRect(x,y,w,h){this.rect(x+this.t[0],y+this.t[1],w,h,this.f)}
 rect(x,y,w,h,v){const c=this.c,p=c.px();for(let j=Math.max(0,y);j<Math.min(c.height,y+h);j++)p.fill(v,j*c.width+Math.max(0,Math.min(c.width,x)),j*c.width+Math.max(0,Math.min(c.width,x+w)))}
 putImageData(im,x,y){const c=this.c,p=c.px(),q=new Uint32Array(im.data.buffer);for(let j=0;j<im.height;j++)p.set(q.subarray(j*im.width,(j+1)*im.width),(y+j)*c.width+x)}
 getImageData(x,y,w,h){const im=new ImageData(w,h),q=new Uint32Array(im.data.buffer),p=this.c.px();for(let j=0;j<h;j++)q.set(p.subarray((y+j)*this.c.width+x,(y+j)*this.c.width+x+w),j*w);return im}
 drawImage(s,x,y){const c=this.c,p=c.px(),q=s.px(),[tx,ty,k]=this.t;for(let j=0;j<s.height;j++){const Y=ty+y+j;if(Y<0||Y>=c.height)continue;for(let i=0;i<s.width;i++){const v=q[j*s.width+i];if(!v)continue;const X=k>0?tx+x+i:tx-(x+i)-1;if(X>=0&&X<c.width)p[Y*c.width+X]=v}}} }
globalThis.ImageData=class{constructor(w,h){this.width=w;this.height=h;this.data=new Uint8ClampedArray(w*h*4)}};
globalThis.FileReader=class{async readAsDataURL(b){this.result='data:x;base64,'+Buffer.from(await b.arrayBuffer()).toString('base64');this.onload()}};

const N = new Function('document', between(rule + 'the rig', rule + 'checks.') + '\nreturn { D, render, dressed, bakeWears, WEAR_RE, film, CLIP }')({ getElementById: () => ({ textContent: json }), createElement: () => new Canvas() }), { D, render, dressed } = N;
if (process.argv[2] === 'check') {
  let bad = 0; for (const [id, suit] of Object.entries(D.costume)) for (const [p, P] of Object.entries(D.pose)) { const data = dressed(D, suit); let cut = 0, blind = 0; const n = P.frames;
    for (let f = 0; f < n; f++) { const g = render(p, f / (P.once ? Math.max(1, n - 1) : n), P.eyes || 'open', P.mouth || 'shut', null, data); if (g[0].some(Boolean) || g.at(-1).some(Boolean) || g.some(r => r[0] || r.at(-1))) cut++; if (!P.eyes && !g.some(r => r.includes(D.look.iris))) blind++ }
    if (cut || blind) { bad++; console.log(`${suit.name}, ${P.name}: ${cut ? `cut off in ${cut} ` : ''}${blind ? `no eyes in ${blind} ` : ''}of ${n}`) } }
  for (const [id, suit] of [['none', null], ...Object.entries(D.costume)]) { const { w, h, fps } = N.CLIP, cv = new Canvas(); cv.width = w; cv.height = h; const F = N.film(cv.getContext('2d'), suit ? dressed(D, suit) : D, new Map()); let cut = 0;      // his entrance: nothing in it may touch the edge of the picture, which is the edge of the screen
    for (let i = 0; i < F.len * fps; i++) { F.draw(i / fps); const p = cv.px(); let on = 0; for (let x = 0; x < w; x++) on |= p[x] | p[(h - 1) * w + x]; for (let y = 0; y < h; y++) on |= p[y * w] | p[y * w + w - 1]; if (on) cut++ }
    if (cut) { bad++; console.log(`${suit ? suit.name : 'No costume'}, his entrance: touches the edge in ${cut} pictures`) } }
  console.log(bad ? `${bad} to look at` : `${Object.keys(D.costume).length} costumes, ${Object.keys(D.pose).length} poses and every entrance: all fine`); process.exitCode = bad ? 1 : 0;
} else { const wears = await N.bakeWears(D, page, console.log), end = page.indexOf('</script>', page.indexOf('id="norton-data"')) + 10, clean = page.slice(0, end) + page.slice(end).replace(N.WEAR_RE, ''), next = clean.slice(0, end) + wears + clean.slice(end); if (next === page) console.log('Nothing has changed.'); else { writeFileSync(file, raw.includes('\r\n') ? next.replace(/\n/g, '\r\n') : next); console.log('norton.html has its costumes.') } }
