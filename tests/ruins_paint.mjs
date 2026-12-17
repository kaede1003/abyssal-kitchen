// 遗迹分层像素部件。Node.js 18+，node tests/ruins_paint.mjs
// 仅用整数像素、手绘轮廓、离散调色板和 PNG 无损压缩。独立绘制所有图形。
import fs from 'node:fs'
import zlib from 'node:zlib'
import assert from 'node:assert/strict'
const dir=new URL('../game/field/pieces/',import.meta.url)

const out=(name,data)=>fs.writeFileSync(new URL(name,dir),data)
function num(x){const b=Buffer.alloc(4);b.writeUInt32BE(x>>>0);return b}
function chunk(k,bytes) {
  const payload=Buffer.concat([Buffer.from(k),bytes])
  let crc=0xffffffff
  for(const v of payload) {
    crc^=v
    for(let j=0;j<8;j++)crc=(crc>>>1)^((crc&1)?0xedb88320:0)
  }
  return Buffer.concat([num(bytes.length),payload,num(~crc)])
}
function png(w,h,pixels) {
  const b=Buffer.alloc((w*4+1)*h)
  let k=0
  for(let y=0;y<h;y++){
    k++
    for(let x=0;x<w;x++) {
      const p=pixels[x+y*w]
      if(p!==0) {b[k]=p>>16;b[k+1]=p>>8;b[k+2]=p;b[k+3]=255}
      k+=4
    }
  }
  return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),
    chunk('IHDR',Buffer.concat([num(w),num(h),Buffer.from([8,6,0,0,0])])),
    chunk('IDAT',zlib.deflateSync(b,{level:9})),chunk('IEND',Buffer.alloc(0))])
}

const ramp=s=>s.split(' ').map(x=>parseInt(x,16))
const ink=0x100e23, night=0x191630, white=0xfffcec, sparkWhite=0xfaffff
const steel=ramp('1d1d39 292c50 414c70 596e8e 7d98aa a5c1c9 cce3de f3fff0')
const iron=ramp('12152a 1d2341 2b3559 3d5274 546e91 7196b3 a2c0cd e2faf6')
const blue=ramp('191738 212561 243c84 2c60bc 398fdf 67caff a6ecff e5ffff')
const sea=ramp('141b3a 12314b 104c66 126c86 199bad 3bd5d6 9bf4e1 ebfff6')
const aqua=ramp('142446 15516c 0c7798 11afc3 29e7ea 74ffef c4fff3 f4fffc')
const green=ramp('132333 17403d 155e51 168965 41ba71 78e785 c3f19d f7ffbc')
const moss=ramp('17253a 233e3c 3e5e41 598639 84b741 b4da54 ddf588 fbffbd')
const lime=ramp('232439 485033 768e34 9ec53d c3ec53 e8ff76 fcffae fffff4')
const gold=ramp('42203a 763334 a34d24 d67b21 fca92a ffd35a ffee93 fffbdc')
const bronze=ramp('32192d 572130 873327 b24d26 d97534 f5964c ffc378 fff1b0')
const rust=ramp('2d1735 552239 7b3546 a94e4b c4694e db8c66 ffbd80 ffe9b4')
const red=ramp('38152f 6d1733 a4273b d33633 f34d38 ff7950 ffad68 fff1b2')
const hot=ramp('581337 9c1936 d1321b f35119 ff8a28 ffc741 ffee83 ffffdc')
const mag=ramp('341638 5d1e45 922160 c33078 ea5289 ff85a0 ffb5bc fff6da')
const violet=ramp('20173a 34215c 4a3185 7250b7 976be0 c48dfa f7c1fc fff1ff')
const orchid=ramp('291638 501f5e 803587 a844ad cf6fd5 f39de6 ffcdf3 fff9f6')
const ice=ramp('1b2348 344578 4c78ac 6fa0d0 86c9ed a6e8ff d9fafb f6fffe')
const ivory=ramp('2d213a 50435e 85758b b8a1a3 ddbea4 f1d7ac ffeabf fffde3')
const pearl=ramp('26203f 494563 6d708f 9da2b7 c8c9d0 e2e1da f6f3dc ffffee')
const sand=ramp('352034 653543 97503f c3774e df9560 edb567 ffd688 fff2c1')
const wood=ramp('28162e 492036 6a2c34 90412e b65b32 dd8347 f4b065 ffe8a0')
const smoke=ramp('1e1833 332a46 53415b 7a5b70 a17f8c cfa390 f1c591 ffe9bb')
const {cos,sin,atan2,sqrt,PI,hypot,abs,max,min,floor,round,ceil}=Math, tau=PI*2
const cap=(v,low=0,high=1)=>min(max(v,low),high)
const W=182,O=24
let pixels, mat, flip, job
function begin() {
  pixels=new Uint32Array(W*W)
  mat=[1,0,0,1,0,0]
  flip=0
}
const t=(x,y)=>[mat[0]*x+mat[2]*y+mat[4],mat[1]*x+mat[3]*y+mat[5]]
function at(x,y,a,fn,s=1,v=s) {
  const old=mat, [A,B,C,D]=old, p=t(x,y), c=cos(a), d=sin(a)
  mat=[(A*c+C*d)*s,(B*c+D*d)*s,(C*c-A*d)*v,(D*c-B*d)*v,...p]
  fn()
  mat=old
}
function both(fn,x=64) {
  const prev=flip
  fn(-1)
  flip^=1
  at(2*x,0,0,()=>fn(1),-1,1)
  flip=prev
}
function dot(x,y,c) {
  const ix=round(x)+O,iy=round(y)+O
  if(ix>=0&&ix<W&&iy>=0&&iy<W)pixels[iy*W+ix]=c
}
function D(x,y,c){dot(...t(x,y),c)}
const bin=[0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5]
function tone(p,u,v,x,y,style='round') {
  const h=(bin[(x&3)+4*(y&3)]-7.5)*.023
  const r=cap(sqrt(u*u+v*v))
  const q=u*.48+v*.76
  let f=3.15-q*2.75-r*r*1.9+sqrt(max(0,1-r*r))*1.28
  if(style==='glass'){
    f=2.7+v*2.32-u*.74+2.2*(r>.84)
    if(u+v<-.55&&u+v>-1.1)f+=1.8
  }
  if(style==='metal')f=2.5+(-v*2-u*1.9)+max(0,1-abs(u+v*.3+.43)*5)*2.7
  if(style==='flat')f=3.35-q*3.4
  if(style==='drop')f=4.86-r*1.98+v*2.28-u*1.45
  if(style==='fire')f=6.35-r*r*4.66+v*1.6-u*.34
  if(style==='light')f+=1.05
  if(style==='shade')f-=1.22
  if(r>.94&&v>0.1&&u>0.45)f+=.86
  return p[cap(floor(f+h),1,6)]
}
function points(input) {
  if(Array.isArray(input)) {
    const pts=[]
    for(let i=0;i<input.length;i+=2)pts.push(t(input[i],input[i+1]))
    return pts
  }
  const a=input.match(/[-.\d]+|[QC]/g)
  const pts=[]
  let k=0, take=()=>t(+a[k++],+a[k++])
  while(k<a.length) {
    const type=a[k]
    if(type!=='Q'&&type!=='C'){pts.push(take());continue}
    k++
    const p=pts.at(-1),b=take(),c=take(),d=type==='Q'?null:take()
    const n=ceil(hypot(b[0]-p[0],b[1]-p[1])+hypot(c[0]-b[0],c[1]-b[1])+(d?hypot(d[0]-c[0],d[1]-c[1]):0))
    for(let i=1;i<=n;i++){
      const s=i/n,h=1-s
      pts.push([0,1].map(j=>d?h*h*h*p[j]+3*h*h*s*b[j]+3*h*s*s*c[j]+s*s*s*d[j]:h*h*p[j]+2*h*s*b[j]+s*s*c[j]))
    }
  }
  return pts
}
function stroke(pts,c,w=1,closed=false) {
  if(!c || w<=0)return
  const radius=(w-.55)*.5
  function mark(x,y){
    dot(x,y,c)
    if(w<1.55)return
    const r=max(radius,1)
    for(let i=-round(r);i<=round(r);i++)for(let j=-round(r);j<=round(r);j++)
      if(i*i+j*j<=r*r+.08)dot(x+i,y+j,c)
  }
  for(let j=closed?0:1;j<pts.length;j++){
    const [x,y]=pts[(j-1+pts.length)%pts.length],[dx,dy]=[pts[j][0]-x,pts[j][1]-y]
    const n=ceil(max(abs(dx),abs(dy)))||1
    for(let i=0;i<=n;i++)mark(x+dx*i/n,y+dy*i/n)
  }
}
const L=(p,c,w=1)=>stroke(points(p),c,w)
function fill(pts,c,border=0,style='round',w=1) {
  let xmin=W,xmax=-W,ymin=W,ymax=-W
  for(const [x,y] of pts) {
    xmin=min(xmin,x);xmax=max(xmax,x);ymin=min(ymin,y);ymax=max(ymax,y)
  }
  const cx=(xmax+xmin)*.5,cy=(ymax+ymin)*.5,rx=max(.5,(xmax-xmin)*.5),ry=max(.5,(ymax-ymin)*.5)
  for(let y=ceil(ymin);y<=floor(ymax);y++){
    const bou=[]
    for(let i=0,j=pts.length-1;i<pts.length;j=i++){
      const [x0,y0]=pts[i],[x1,y1]=pts[j]
      if((y0<=y&&y1>y)||(y0>y&&y1<=y))bou.push(x0+(x1-x0)*(y-y0)/(y1-y0))
    }
    bou.sort((a,b)=>a-b)
    for(let j=0;j+1<bou.length;j+=2)for(let x=ceil(bou[j]);x<=floor(bou[j+1]);x++){
      dot(x,y,Array.isArray(c)?tone(c,(x-cx)/rx,(y-cy)/ry,x,y,style):c)
    }
  }
  if(border) stroke(pts,border,w,true)
}
const P=(path,c,edge=0,w=1)=>fill(points(path),c,edge,'flat',w)
const S=(path,p,kind='round',edge=p[0],w=1)=>fill(points(path),p,edge,kind,w)
function oval(x,y,a,b) {
  const pts=[],n=ceil(max(a,b)*3+10)
  for(let i=0;i<n;i++){const u=i*tau/n;pts.push(t(x+a*cos(u),y+b*sin(u)))}
  return pts
}
const E=(x,y,a,b,c,edge=0,w=1)=>fill(oval(x,y,a,b),c,edge,'round',w)
const B=(x,y,a,b,p,kind='round',edge=p[0],w=1)=>fill(oval(x,y,a,b),p,edge,kind,w)
const A=(x,y,a,b,start,end,c,w=1)=>{
  const n=ceil(max(a,b)*abs(end-start))+6,q=[]
  for(let i=0;i<=n;i++) {const u=start+(end-start)*i/n; q.push(t(x+a*cos(u),y+b*sin(u)))}
  stroke(q,c,w)
}
function R(x,y,w,h,c,edge=0,pad=0,style='flat') {
  const x1=x+w-1,y1=y+h-1,f=min(pad,(w-1)/2,(h-1)/2)
  const polygon=[x+f,y,x1-f,y,x1,y+f,x1,y1-f,x1-f,y1,x+f,y1,x,y1-f,x,y+f]
  fill(points(polygon),c,edge,style)
  if(!edge&&!Array.isArray(c))stroke(points(polygon),c,1,true)
}
function tube(path,p,w=5,glow=false) {
  L(path,ink,w+2);L(path,p[1],w);L(path,p[3],w-2)
  at(0,-1,0,()=>L(path,p[glow?6:5]))
}
function cross(x,y,c=white,r=2) {
  L([x-r,y,x+r,y],c)
  L([x,y-r-1,x,y+r+1],c)
  if(r>=3)R(x-1,y-1,3,3,c)
  D(x,y,white)
}
function shine(x,y,p,r=1) {
  E(x,y,r+1,r,p[6]);L([x-r,y,x,y-r],sparkWhite);D(x+2,y+2,p[7])
}
function bead(x,y,r,p,g='glass',edge=p[0]) {
  B(x,y,r,r,p,g,edge)
  if(r>2)shine(x-r*.36,y-r*.42,p,r>7?2:1)
  else D(x-1,y-1,p[7])
}
function bolt(x,y,p=gold,r=2){
  B(x,y,r,r,p,'metal',ink)
  D(x-1,y-1,p[6]); D(x,y,p[3]);D(x+1,y+1,p[1])
}
function jewel(x,y,w,h,p,a=0) {
  at(x,y,a,()=>{
    P([0,-h,w,0,0,h,-w,0],p[2],ink)
    P([0,-h+1,-w+1,0,0,0],p[5])
    P([0,h-1,w-1,0,0,0],p[4])
    P([0,-h+1,w-1,0,0,-1],p[3])
    L([-w+1,0,0,-h+1],p[6]);L([0,h-1,w-1,0],p[5]);D(0,-h+1,p[7])
  })
}
function jewelEye(x,y,w,h,p=gold,slit=false) {
  E(x,y,w+1,h+1,ink)
  B(x,y,w,h,p,'glass',p[1])
  A(x,y,w-1,h-1,.25,2.7,p[6])
  E(x,y-1,slit?max(1,w*.21):w*.62,h*.75,ink)
  shine(x-w*.47,y-h*.44,p,max(1,floor(w/4)))
  D(x+2,y+max(1,h*.14),p[7])
}
function leaf(x,y,a,h,w,p=green) {
  at(x,y,a,()=>{
    const q=[0,0,-.57*w,-.14*h,-w,-.5*h,-w*.62,-.78*h,0,-h,w*.75,-h*.64,w,-h*.35,w*.57,-.12*h]
    S(q,p,'flat')
    P([0,-1,-.12*w,-.58*h,0,-h+1,w*.63,-.56*h,w*.78,-.33*h],p[3])
    L([-w+1,-h*.46,-w*.63,-h*.72,-1,-h+2],p[5])
    L([0,-2,0,-h+2],p[6])
    if(w>=5){L([0,-.32*h,-.65*w,-.53*h],p[5]);L([1,-.49*h,.56*w,-.64*h],p[4])}
  })
}
function flower(x,y,r,p=mag) {
  for(let i=0;i<5;i++)at(x,y,i*tau/5,()=>B(0,-r*.59,r*.4,r*.55,p,'light',p[1]))
  bead(x,y,r*.37,gold,'fire')
}
function tip(x,y,angle,h,w,p) {
  at(x,y,angle,()=>{
    P([0,-h,-w,-h*.26,-w*.6,0,w*.6,0,w,-h*.26],p[2],ink)
    P([0,-h+1,-w+1,-h*.26,0,-h*.13],p[4])
    P([0,-h+1,0,-h*.18,w*.44,-h*.3],p[3])
    L([-w+1,-.3*h,0,-h+1],p[6]);D(0,-h+1,p[7])
  })
}
function drop(x,y,r,p=aqua,a=0) {
  at(x,y,a,()=>{
    S(`0 ${-r*2} Q ${r*.4} ${-r} ${r} 0 Q ${r} ${r*1.4} 0 ${r} Q ${-r*1.25} ${r} ${-r} 0`,p,'drop')
    D(-1,-1,p[7])
  })
}
function crystal(x,y,a,h,w,p=ice) {
  at(x,y,a,()=>{
    P([0,-h,-w,-h*.68,-w,-h*.13,0,0,w,-h*.12,w,-h*.64],p[2],ink)
    P([-w+1,-h*.65,0,-h+1,w-1,-h*.65,0,-h*.53],p[5])
    P([-w+1,-h*.63,0,-h*.5,0,-2,-w+1,-h*.15],p[4])
    L([-w+1,-h*.65,0,-h+1],p[7]); L([0,-h*.5,0,-2],p[6])
    L([w-1,-h*.63,w-1,-h*.18],p[3])
    if(w>4)L([-w+1,-h*.26,-1,-h*.43],p[5])
  })
}
function curveLine(a,b,c,p,w){
  L(`${a.join(' ')} Q ${b.join(' ')} ${c.join(' ')}`,p,w)
}

// 64 像素器物。光源在左上，边缘与图鉴人物使用相同的色阶。
function sides(fn){both(fn,32)}
function slab(x,y,w,h,p,cut=2){
  R(x,y,w,h,p,ink,cut,'metal')
  L([x+1,y+h-3,x+1,y+cut,x+cut,y+1,x+w-1-cut,y+1],p[5])
  L([x+cut,y+h-2,x+w-cut-1,y+h-2,x+w-2,y+h-cut-2],p[2])
}
function pedestal(x,y,w,p=bronze) {
  E(x,y+2,w,5,p[1],ink)
  E(x,y,w,5,p[3],ink)
  A(x,y,w-1,4,.35,2.78,p[5])
  E(x,y-1,w-4,2,p[1])
  L([x-w+4,y+2,x-w+8,y+3],p[6])
}
function chain(path,p=gold) {
  L(path,ink,3);L(path,p[4])
  for(let i=0;i<path.length;i+=2)D(path[i],path[i+1],p[6])
}
function ring(x,y,w,h,p,thick=4){
  const a=max(1,w-thick*.5),b=max(1,h-thick*.5)
  A(x,y,a,b,0,tau,ink,thick+2)
  A(x,y,a,b,0,tau,p[1],thick)
  A(x,y,a,b,0,tau,p[4],thick-2)
  A(x,y,a+1,b+1,3.15,4.9,p[6])
  A(x,y,a,b,.55,1.35,p[5])
}
function cog(x,y,rad,n,p=bronze){
  const u=[]
  for(let i=0;i<n;i++)for(const t of [0,.26,.3,.74,.78]){
    const a=(i+t)*tau/n, r=rad-(t===.3||t===.74?0:3)
    u.push(x+r*cos(a),y+r*sin(a))
  }
  S(u,p,'metal',ink)
  B(x,y,rad-5,rad-5,p,'round',p[0])
  A(x,y,rad-6,rad-6,2.89,4.99,p[6])
}
function link(x,y,r=4,p=gold){ring(x,y,r,r,p,3)}
function blaze(x,y,r,p=hot) {
  at(x,y,0,()=>{
    S('0 0 C -12 0 -13 -11 -7 -17 L -6 -12 Q 3 -20 -1 -29 Q 8 -23 7 -13 L 10 -17 C 14 -9 10 -1 0 0',p,'fire',p[1])
    P('0 -2 Q -9 -2 -5 -11 L -2 -8 3 -18 Q 10 -2 0 -2',p[6])
    P('0 -3 Q -4 -3 0 -10 Q 4 -4 0 -3',white)
    D(-7,-21,p[5]);D(7,-24,p[6])
  },r/11)
}
function crescent(x,y,r,p=gold,a=0){
  at(x,y,a,()=>{
    S('5 -14 Q -12 -18 -15 -4 Q -20 12 -2 16 Q 10 18 16 4 Q 8 11 -1 7 Q -14 1 5 -14',p,'metal',ink)
    L('0 -13 Q -14 -10 -14 0',p[6]);L('0 9 Q 7 12 12 8',p[5])
  },r/16)
}
function clockDial(x,y,r,p=ice){
  B(x,y,r,r,p,'light',ink)
  ring(x,y,r,r,gold,3)
  for(let i=0;i<12;i++){
    const a=i*PI/6
    L([x+cos(a)*(r-4),y+sin(a)*(r-4),x+cos(a)*(r-(i%3?4:6)),y+sin(a)*(r-(i%3?4:6))],iron[0])
  }
  L([x-r*.37,y-r*.34,x,y,x+r*.43,y-r*.52],ink,2)
  bolt(x,y,red,2)
}


// 各文明从基础材质到造型独立，发光控制色跨文明一致。
const jade=ramp('162138 233748 305961 437574 5e9582 82bea0 bbe1b1 f0efb9')
const bone=ramp('211933 342743 55425b 776677 a08a86 d0b18f f3d9a6 fff2ca')
const basalt=ramp('13182b 1c2341 283657 364e69 48697d 6994a3 90b4b2 d3dfbf')
const enamel=ramp('231929 542035 7e3630 b84b26 d9672b f39b48 ffc673 ffe9a8')
const burgundy=ramp('26162c 3f1731 721c32 9c2c39 c94438 db623e f3854e ffc55a')
const relic=ramp('141629 272443 393867 53578b 757bb0 9fafd4 d5dbea e2f4ff')
let c,k,matl,trim,sigil,lens,main
function world(i,level){
  c=i;k=level
  matl=[iron,jade,wood,relic][c]
  trim=[bronze,ivory,burgundy,bone][c]
  sigil=[gold,green,gold,ice][c]
  lens=[aqua,lime,hot,aqua][c]
  main=[bronze,jade,red,basalt][c]
}
const cx=()=>k===0?gold:k===1?aqua:iron
function pair(fn){both(fn,19.5)}
function rosette(x,y,r,p=gold){
  for(let j=0;j<8;j++)at(x,y,j*PI/4,()=>jewel(0,-r*.72,r*.19,r*.39,p))
  B(x,y,r*.48,r*.48,p,'metal',ink)
  jewel(x,y,r*.28,r*.38,p===aqua?gold:aqua)
}
function mask(x,y,r,animal=false){
  at(x,y,0,()=>{
    S('-10 -9 L -6 -13 0 -10 6 -13 10 -9 9 2 4 6 3 11 -3 11 -4 6 -9 2',animal?ivory:bone,'light',ink)
    for(let d of [-1,1])at(0,0,0,()=>{
      if(animal){
        tip(-7,-6,-.3,11,4,ivory)
        P('-9 -6 L -2 -2 -4 0 -10 -3',red[4])
        L([-8,0,-4,2,-2,0],wood[0],2)
        L([-7,2,-4,5],red[4])
      }else{
        E(-5,-1,4,4,ink);E(-5,0,2,2,aqua[4]);D(-5,-1,ice[7])
        L([-9,-4,-4,-5,-1,-3],bone[6])
        L([-4,6,-3,8],bone[2])
      }
    },d,1)
    P([-2,4,0,1,2,4],ink)
    if(animal){jewel(0,-7,2,4,red);E(0,7,2,1,ink)}
    else for(let i of [-2,0,2])L([i,8,i,11],bone[1])
  },r/10)
}
function woodgrain(x,y,w,h,p,seed){
  for(let j=0;j<8;j++){
    const px=x+(j*13+seed*7)%w,py=y+(j*7+seed*3)%h
    R(px,py,Math.max(1,Math.min(2+j%4,w-(px-x))),1,p[(j%3)+1])
  }
}
function scar(){
  L([12,0,19,8,14,14,23,23,18,27,24,34,20,39],ink,2)
  L([11,0,17,7,12,14,20,23],trim[4])
  L([15,16,10,16,6,22,0,21],ink)
  L([23,25,31,22,33,16,39,15],ink)
  D(13,21,trim[6]);D(9,20,trim[4]);D(29,28,matl[5])
}
function chunks(wooden=false) {
  for(let j=0;j<5;j++){
    let x=3+j*7,y=36+(j%2),h=3+(j*11+c)%6,p=j%2?matl:trim
    if(wooden)at(x,y,.56-j*.3,()=>R(-3,-2,10,4,p,ink,1))
    else{
      S([x-3,y+1,x-1,y-h+2,x+2,y-h,x+5,y,x+3,y+2],p,'flat',ink)
      L([x-1,y-h+2,x+2,y-h+1],p[5])
    }
  }
}
function crack(x=18,y=8){
  L([x,y,x+4,y+5,x-2,y+11,x+2,y+15,x-1,y+23],ink,2)
  L([x-1,y+1,x+2,y+4,x-4,y+11],ivory[6])
  L([x-2,y+11,x-8,y+9,x-12,y+12],ink)
}
function wall(){
  if(k===2)return chunks()
  R(0,0,40,40,ink)
  if(c===0){
    slab(0,0,40,40,iron,3);slab(4,4,32,32,bronze,4)
    R(7,7,26,26,iron,ink,4)
    for(let j=0;j<4;j++)R(11,11+5*j,18,4,iron[0],iron[1],1)
    for(let x of [4,35])for(let y of [4,35])bolt(x,y,steel)
  }else if(c===1){
    for(const [x,y,w,h]of [[0,0,23,13],[23,0,17,13],[0,13,40,13],[0,26,12,14],[12,26,28,14]]){
      R(x,y,w,h,jade,jade[0],1,'flat')
      L([x+2,y+1,x+w-3,y+1],jade[5]);woodgrain(x+2,y+3,w-4,h-5,jade,x+y)
    }
    P('12 17 L 17 14 24 14 28 20 24 26 15 26 12 21',jade[1],jade[3])
    jewel(20,20,4,5,jade)
  }else if(c===2) {
    for(let i=0;i<5;i++){
      R(8*i,0,8,40,wood,wood[0],1,'metal')
      L([3+8*i,6,5+8*i,21,4+8*i,29],wood[2])
    }
    R(0,13,40,14,burgundy,ink)
    for(let i=0;i<4;i++)jewel(4+i*10,20,4,6,gold)
    R(0,14,40,1,ivory[5]);R(0,25,40,1,ivory[5])
  }else{
    slab(0,0,40,40,relic)
    R(4,3,32,33,basalt,ink,7,'shade')
    pair(()=>{S('3 35 Q 17 32 20 6 L 16 6 Q 12 28 3 29',bone,'metal',ink)})
    mask(20,20,9)
  }
  if(k===1)scar()
}
function column(){
  if(k===2)return chunks()
  if(c===0){
    R(5,0,30,40,iron,ink,0,'metal')
    for(let x of [8,19,27])R(x,0,5,40,bronze,ink,0,'metal')
    R(2,6,36,9,steel,ink,2,'metal')
    R(3,28,34,6,iron,ink,1)
    for(let x of [7,20,32])bolt(x,10,gold)
  }else if(c===1){
    R(4,0,32,40,jade,jade[1],0,'metal')
    for(let x of [9,16,23,30]){L([x,0,x,39],jade[1]);L([x+1,0,x+1,39],jade[4])}
    R(1,25,38,11,jade,jade[0],2)
    R(4,26,32,2,ivory[5]);R(4,32,32,1,jade[5])
    for(let x of [5,15,25])L([x,30,x+4,33,x+8,30],jade[1],2)
    leaf(7,16,-.41,10,4,green);leaf(9,18,.81,9,3,moss)
  }else if(c===2){
    R(5,0,30,40,wood,wood[0],0,'metal')
    for(let x of [8,16,25,30])L([x,2,x+2,13,x-1,20,x,39],wood[2])
    for(let j of [1,32])for(let i=0;i<3;i++)L([4,j+2*i,35,j+2*i+1],gold[3+i%2],2)
    mask(20,20,9,true)
  }else{
    R(6,0,28,40,basalt,ink)
    for(let x of [8,23])S([x,0,x+8,0,x+6,20,x+8,39,x,39,x+2,20],bone,'metal',ink)
    slab(2,13,36,11,relic)
    jewel(20,19,4,7,ice)
    for(let x of [5,29])bolt(x,18,ivory)
  }
  if(k===1)scar()
}
function floorPiece(){
  if(k===2)return chunks()
  R(0,0,40,40,matl[1])
  R(0,0,40,9,matl,ink,1)
  R(0,0,40,2,c===2?gold[5]:matl[6])
  R(0,3,39,2,matl[4])
  R(0,10,40,4,trim[3]);R(0,10,40,1,trim[5])
  R(0,14,39,3,ink)
  R(1,17,38,22,matl,ink,1,'shade')
  woodgrain(3,20,34,15,matl,11+c)
  if(c===0) {
    R(6,21,29,12,iron[0],iron[3],2)
    for(let i=0;i<4;i++)L([10+i*6,23,7+i*6,30],iron[3],2)
    for(let x of [5,33])bolt(x,10,gold)
  }else if(c===1) {
    L([0,26,7,26,7,32,17,32,17,23,11,23,11,26,13,26],jade[4],2)
    L([20,28,25,28,25,22,34,22,34,32,29,32,29,30],jade[4],2)
    L([8,6,14,6,18,9],jade[2])
  }else if(c===2) {
    R(1,17,38,19,burgundy,wood[1])
    for(let x of [4,12,20,28,36]){
      L([x-3,19,x,24,x+3,19],gold[4])
      L([x-3,34,x,29,x+3,34],ivory[5])
    }
    R(1,26,38,1,red[5])
  }else{
    for(let x of [6,14,22,30])at(x,26,.21,()=>B(0,0,3,8,bone,'shade',ink))
    R(0,17,40,2,relic[4]);R(0,34,40,3,relic[1])
    jewel(20,10,3,4,ice)
  }
  if(k===1)scar()
}
function beam(){
  const p=c===0?bronze:matl
  if(k!==2){
    // Truss and peg occupy the whole breakable beam hitbox.
    R(0,6,40,33,matl[1],matl[0],1)
    R(0,17,40,18,matl[2],matl[0],1)
    L([0,17,16,34,23,34,40,17],matl[0],5)
    L([0,17,16,34,23,34,40,17],matl[3],3)
    R(0,34,40,4,matl[2],matl[0])
    R(0,34,40,1,matl[4])
    if(c===0){R(17,16,6,18,bronze,matl[0]);bolt(20,24,gold,2)}
    if(c===1){L([8,19,18,28,21,28,31,19],jade[3]);R(0,35,12,1,jade[4]);leaf(31,19,.6,9,3,moss)}
    if(c===2){L([5,16,17,28,23,28,35,16],burgundy[3],2);R(17,19,6,7,burgundy[4]);D(20,23,gold[5])}
    if(c===3){R(17,16,6,18,relic,ink);jewel(20,22,3,5,relic)}
  }
  R(0,0,40,16,p,ink,0,'metal')
  R(0,1,40,2,p[6]);R(0,5,40,2,p[2]);R(0,13,40,1,p[4])
  if(c===0){
    for(let x of [5,33])bolt(x,8,steel)
    for(let x of [12,18,24])L([x,7,x+3,11],iron[0],2)
  }else if(c===1){
    for(let x of [5,19,33])L([x-4,8,x,12,x+4,8],jade[5])
    leaf(2,13,2.8,10,4,moss)
  }else if(c===2){
    for(let j=0;j<3;j++)L([6+j*4,0,j*4,15],ivory[4],2)
    R(18,8,21,2,wood[2])
  }else{
    L([0,8,40,8],bone[5],2)
    jewel(20,9,5,7,ice)
  }
  if(k===1){P([31,0,40,0,40,17,28,17,34,10,26,8,36,6],0);L([30,15,36,10,28,8],p[4])}
  if(k===2){P([10,0,40,0,40,20,5,20,13,11,5,9,13,5],0)}
}
function pot(){
  if(k===2)return chunks()
  if(c===1)return unseal()
  const p=[bronze,sea,red,violet][c]
  if(c===0) {
    B(20,25,12,14,p,'metal',ink)
    for(let x of [10,28])R(x,14,3,20,iron,ink)
    R(8,19,25,5,gold,bronze[1],1)
    R(10,30,21,5,iron,ink,1)
  }else if(c===1) {
    S('14 12 Q 14 16 8 20 Q 3 24 10 33 L 15 38 25 38 32 30 Q 36 20 25 14 L 25 11',jade,'metal',ink)
    L('8 22 Q 20 27 31 22',ivory[6],2)
    L('8 27 Q 20 32 31 27',gold[5])
    jewel(20,25,4,6,sea)
  }else if(c===2) {
    B(20,26,15,12,bronze,'light',ink)
    for(let x of [9,30])ring(x,16,4,6,wood,3)
    R(7,21,26,9,burgundy,ink)
    for(let x of [10,16,22,28])jewel(x,25,3,4,ivory)
  }else{
    S('13 9 Q 14 15 10 17 Q 3 22 10 31 L 14 38 26 38 30 31 Q 37 20 25 15 L 26 9',violet,'shade',ink)
    mask(20,24,7)
    A(20,30,10,4,0,PI,ice[4])
  }
  R(13,34,15,6,p,ink,2)
  const y=[8,10,12,8][c]
  R(12,y,17,8,p,ink,1)
  E(20,y,10,3,p[4],ink);E(20,y,7,1,ink)
  L([12,y+1,17,y+2],ivory[6])
  if(k===1)crack(17,12)
}
function crate(){
  if(k===2)return chunks(true)
  const p=[wood,wood,wood,basalt][c]
  slab(3,5,34,35,p,2)
  for(let j=0;j<4;j++)R(6+7*j,9,7,26,p,p[1],0,'flat')
  L([7,9,32,35],ink,7);L([7,9,32,35],trim[3],5);L([7,8,32,34],trim[5])
  if(c!==2){L([7,35,32,9],ink,7);L([7,35,32,9],trim[3],5);L([7,34,32,8],trim[5])}
  for(let x of [4,29])for(let y of [6,32]){R(x,y,7,6,trim,ink,1);bolt(x+3,y+3,steel,1)}
  if(c===0)bolt(20,22,bronze,4)
  if(c===1)jewel(20,22,5,7,green)
  if(c===2){R(3,19,34,7,burgundy,ink);for(let x of [8,16,24,32])jewel(x,22,3,3,ivory)}
  if(c===3)mask(20,22,7)
  if(k===1)crack(16,7)
}
function chest(){
  if(c===1)return casket()
  const p=[red,sea,burgundy,violet][c],metal=c===3?ivory:gold
  const h=k===2?2:k===1?7:11
  slab(3,h,34,16,p,5)
  R(5,h+3,29,4,p[5]);R(3,h+12,34,3,metal[4])
  for(let x of [7,27])slab(x,h,5,15,metal,1)
  slab(2,23,36,16,p,3)
  for(let x of [6,29])R(x,24,5,14,metal,ink,1)
  R(3,34,34,4,metal,metal[1],1)
  if(k>0){
    R(5,h+5,29,9,p[0],metal[2],2)
    S([3,23,6,h+13,34,h+13,37,23],iron,'shade',ink)
    R(4,20,32,4,night,ink)
    if(k===1){R(5,19,30,5,gold[6]);L([8,20,31,20],white)}
  }
  R(2,24,36,3,metal,ink)
  if(k!==2){
    if(c===0)cog(19,23,8,6,gold)
    if(c===1)rosette(20,23,7,gold)
    if(c===2)mask(20,22,6,true)
    if(c===3)mask(20,22,6)
    if(c<2)jewel(20,24,4,6,k?aqua:gold)
    R(18,23,3,5,ink,0)
    D(19,23,white)
  }else{
    R(15,25,10,6,metal,ink,1)
    R(18,26,4,2,ink)
  }
  for(let x of [4,33])bolt(x,37,metal,1)
}

function lever(){
  if(c===1)return latch()
  slab(4,31,32,9,matl,2)
  R(8,32,24,3,trim[5])
  const p=k===0?red:green
  if(k<2){
    const x=k===0?9:30
    tube([19,29,x,10],c===2?wood:steel,7)
    B(x,9,6,6,p,'light',ink)
    if(c===0)bolt(x,9,gold,3)
    if(c===1)jewel(x,9,4,6,cx())
    if(c===2){L([x-4,7,x+4,7],gold[5]);L([x-4,10,x+4,10],ivory[4])}
    if(c===3)mask(x,9,4)
    D(x-3,6,white)
  }
  B(19,29,9,9,trim,'metal',ink)
  B(19,29,6,6,iron,'metal',ink)
  bead(19,29,4,cx(),'fire')
  if(k===2)crack(18,22)
}
function plate(){
  slab(0,33,40,7,matl,1)
  const y=k===1?31:26
  for(let x of [5,30])R(x,28,6,8,steel,ink)
  if(k===2){R(5,31,18,5,iron,ink);return}
  R(2,y,36,6,trim,ink,2)
  R(4,y+1,32,2,cx()[5])
  for(let x of [7,15,23,31])L([x,35,x-2,38],cx()[4],2)
}
function door(){
  if(k!==2){
    R(0,0,40,40,matl[1],ink)
    if(c===0){
      for(const y of [0,11,22,33]){slab(1,y,38,10,iron,1);R(2,y+2,33,1,steel[4])}
    }else if(c===1){
      for(let x of [4,9,25,30])R(x,0,5,40,jade,jade[1],0,'metal')
    }else if(c===2){
      for(let x of [1,9,17,25,33])R(x,0,7,40,wood,ink,1)
      R(0,12,40,16,red,ink,1)
    }else{
      for(let x of [7,17,27])R(x,0,6,40,bone,ink,2,'metal')
    }
    R(18,0,4,40,ink)
    R(19,0,2,40,k?aqua[4]:red[2])
    B(20,20,11,11,trim,'metal',ink)
    if(c===0)cog(20,20,10,8,bronze)
    if(c===1)rosette(20,20,9,gold)
    if(c===2)mask(20,20,7,true)
    if(c===3)mask(20,20,8)
    if(c<2)jewel(20,20,5,8,cx())
  }
  for(let x of [0,35]){
    R(x,0,5,40,matl,ink,0,'metal')
    R(x+1,7,3,6,k?aqua[4]:red[4])
    R(x+1,29,3,6,k?aqua[4]:red[4])
  }
}
function pipe(){
  R(0,12,40,16,trim,ink,0,'metal')
  R(0,15,40,10,ink);R(0,17,40,6,k===1?aqua[4]:sea[1])
  for(const x of [3,31])slab(x,10,6,20,trim)
  if(k===2){
    P([15,11,25,10,19,17,24,28,14,29,10,23,15,22],0)
    drop(17,31,3,aqua)
    return
  }
  B(20,20,11,11,matl,'metal',ink)
  if(c===0)cog(20,20,10,8,bronze)
  if(c===1)rosette(20,20,9,ivory)
  if(c===2)ring(20,20,10,10,red)
  if(c===3)mask(20,20,9)
  if(k===1)L([12,20,28,20],aqua[5],3)
  else L([20,12,20,28],gold[5],3)
  bolt(20,20,k===1?ice:gold,3)
}
function rotor(){
  B(20,20,18,18,matl,'shade',ink)
  if(k===2){scar();return}
  if(c===0)cog(20,20,18,10,bronze)
  if(c===1)rosette(20,20,16,jade)
  if(c===2)for(let j=0;j<8;j++)leaf(20,20,PI*j/4,17,4,j%2?gold:red)
  if(c===3)for(let j=0;j<8;j++)at(20,20,j*PI/4,()=>{R(-2,-17,5,11,bone,ink,1);E(0,-15,4,3,bone[5],ink)})
  ring(20,20,12,12,matl,3)
  B(20,20,8,8,iron,'metal',ink);jewel(20,20,5,7,cx())
}
function wire(){
  L([0,20,39,20],ink,9)
  L([0,20,39,20],matl[3],7)
  L([0,20,39,20],cx()[4],3)
  if(k===2){R(15,10,10,18,0);return}
  R(13,13,14,14,trim,ink,2)
  jewel(20,20,5,7,cx())
}
function tablet(){
  slab(6,3,28,34,matl,5)
  R(10,7,20,24,matl[1],trim[4],3)
  if(c===0)cog(20,17,9,8,bronze)
  if(c===1)rosette(20,18,8,ivory)
  if(c===2)mask(20,17,7,true)
  if(c===3)mask(20,16,8)
  for(let j=0;j<3;j++)R(12+6*j,27,4,2,cx()[4])
  slab(3,34,34,6,matl)
  if(k===2)scar()
}

function astrolabe(){
  // Machine relief: riveted planetary bands and exposed staggered cogs.
  for(const [x,y,r] of [[24,87,19],[28,34,17],[102,88,20],[95,30,21]]) {
    cog(x,y,r,10,bronze);B(x,y,9,9,iron,'metal',ink);bolt(x,y,gold,4)
  }
  ring(64,64,50,50,gold,8)
  B(64,64,44,44,iron,'shade',bronze[0])
  E(64,64,39,39,night,bronze[5],2)
  for(let i=0;i<24;i++) {
    at(64,64,i*PI/12,()=>L([0,-42,0,-38+(i%3===0?4:0)],i%3===0?gold[6]:bronze[4],2))
  }
  for(const a of [.57,-.4,1.57])at(64,64,a,()=>ring(0,0,51,17,bronze,3))
  for(let j=0;j<8;j++)at(64,64,j*PI/4,()=>{
    tip(0,-17,0,j%2?17:27,5,gold)
    if(j%2===0)jewel(0,-46,6,9,gold)
  })
  B(64,64,23,23,bronze,'metal',ink)
  B(64,64,19,19,sea,'glass',ink)
  for(let j=0;j<8;j++)at(64,64,j*PI/4,()=>tip(0,-3,0,j%2?9:19,5,aqua))
  jewel(64,64,9,12,aqua);cross(64,64,white,4)
  for(const [x,y,s,p] of [[26,49,7,blue],[83,90,6,mag],[86,45,8,red],[39,85,5,ice]]){
    B(x,y,s,s,p,'metal',gold[5]);A(x,y,s,s*.45,0,PI,gold[6]);shine(x-2,y-3,p)
  }
  L([15,71,20,99,35,112,64,118,95,110,110,94],bronze[2],3)
}
function pillar(){
  R(6,0,36,128,matl,ink,0,'metal')
  if(c===0){
    for(const x of [5,16,33]){R(x,0,9,128,bronze,ink,0,'metal');R(x+2,0,1,127,bronze[4])}
    for(let y of [10,47,87]){slab(3,y,42,10,iron);for(const x of [8,36])bolt(x,y+5,bronze)}
    R(20,10,10,97,iron[1],iron[3])
    for(let i=0;i<8;i++)R(23,15+i*11,4,6,sea[3])
    cog(24,42,13,8,bronze);bolt(24,42,aqua,4)
  }
  if (c===1) {
    for(let i=0;i<6;i++){
      R(7+i*6,8,6,108,jade,jade[1],1,'metal')
      L([7+i*6,12,7+i*6,101],jade[4])
    }
    for(let y of [16,56,93]){
      slab(1,y,46,15,jade)
      L([3,y+10,11,y+10,11,y+4,17,y+4,17,y+10,27,y+10,27,y+4,34,y+4,34,y+10,44,y+10],ivory[5],2)
    }
    vine(7,29,11,.3);flower(12,45,4,red)
  } else if (c===2) {
    for(let i=0;i<5;i++) {
      L([9+i*6,6,12+i*6,52,8+i*6,89,10+i*6,116],wood[2])
    }
    for(let y of [30,67,90]){
      slab(4,y,40,12,red,2)
      for(let j=0;j<4;j++)jewel(10+j*9,y+6,4,5,gold)
      L([4,y+1,41,y+1],ivory[6])
    }
    mask(24,53,10,true)
    for(let j of [5,8,12])L([3,8+j,43,16+j],bronze[5],3)
  } else if(c===3) {
    for(let j=0;j<3;j++){
      const x=13+11*j
      S([x-5,105,x-2,29,x-6,8,x+5,8,x+3,49,x+6,105],bone,'metal',bone[1])
      L([x-2,20,x,58,x-1,99],bone[5])
    }
    for(let y of [15,65,97]){slab(2,y,44,11,relic);jewel(24,y+5,5,8,ice)}
    mask(24,44,14)
  }
  slab(2,0,44,11,trim)
  slab(1,114,46,13,trim)
}
function banner(){
  if(c===1){
    vine(31,3,14,1.1);vine(47,7,10,-2)
    tube('25 0 L 24 66',jade,5)
    jewel(24,58,10,18,ivory);jewel(24,57,7,13,aqua)
    for(let j of [14,38,66])flower(36,j,5,mag)
    drop(24,84,4,aqua)
    drop(46,73,3,ice)
  }else if(c===2){
    tube('0 7 L 32 18 63 7',gold,3)
    shawl(33,15,.96,red)
    for(let x of [10,54])feather(x,19,PI,36,7,ivory)
    jewel(33,79,6,14,gold)
  }else if(c===3) {
    tube([31,0,31,21],bone,3)
    tube('9 15 L 31 12 55 15',ivory,3)
    S('13 17 L 51 17 51 86 45 76 39 99 30 85 21 92 21 74 14 82',violet,'shade',ink)
    L([18,24,18,66,30,79,46,64,46,23],relic[5])
    crescent(31,32,9,ivory,-.5)
    L([23,46,31,53,42,45,33,53,32,72,30,53],ice[5])
    jewel(32,54,6,8,ice)
  }
  if(c===0) {
    for(let x of [13,51])for(let j=0;j<6;j++)at(x,3+j*7,j%2*.32,()=>ring(0,0,3,5,steel,3))
    tube('13 42 Q 32 53 51 42',bronze,3)
    tube([32,0,32,62],iron,5)
    cog(32,63,22,11,bronze)
    B(32,63,12,12,iron,'metal',ink)
    jewel(32,63,7,11,aqua)
    tube([32,80,32,104],gold,5)
    jewel(32,98,6,11,gold)
  }
}
function arch(){
  const p=c===0?iron:matl
  S('0 95 L 0 0 111 0 111 8 Q 32 13 17 95',p,'metal',ink)
  L('11 88 Q 28 9 108 6',trim[1],7)
  L('11 88 Q 28 9 108 6',trim[4],4)
  L('11 88 Q 28 9 108 6',trim[6])
  for(let j=0;j<8;j++){
    const a=(j+.6)*PI/16
    const x=103-cos(a)*93,y=95-sin(a)*94
    bolt(x,y,trim,3)
  }
  if(c===0){
    cog(23,21,17,10,bronze)
    bolt(23,21,aqua,5)
    for(let y of [45,53,61])R(5,y,11,4,ink)
  }else if(c===1){
    rosette(22,23,19,jade)
    vine(19,36,7,1.3)
    for(let j=0;j<7;j++)leaf(24+5*j,25-j*3,.6+j*.2,13,5,j%2?moss:green)
    flower(47,15,7,mag)
  }else if(c===2){
    for(let j=0;j<3;j++)L([3,12+j*5,36-j*6,3],ivory[4],3)
    L('5 86 Q 22 11 104 6',burgundy[3],5)
    L('6 86 Q 25 11 104 8',gold[6])
    for(let i=0;i<6;i++){
      const a=(i+1)*PI/14
      const x=104-96*cos(a),y=91-85*sin(a)
      feather(x,y,PI-.47,20+i%2*7,5,i%2?ivory:burgundy)
    }
    mask(21,27,13,true)
  }else{
    for(let i=0;i<4;i++){
      at(0,0,0,()=>{
        S('2 29 Q 55 -18 107 58 Q 48 4 4 38',bone,'metal',ink)
        L('4 32 Q 46 -5 101 51',ivory[4],2)
      },1-i*.146,1)
    }
    mask(14,19,11)
  }
}
function masonry(){
  R(0,0,96,96,matl[0])
  for(let row=0;row<6;row++)for(let j=-1;j<4;j++){
    let x=j*32+(row%2)*16,y=row*16
    R(x,y,32,16,matl[1+(row*7+j*5+13)%3],matl[0],1)
    L([x+2,y+1,x+28,y+1],matl[3])
    woodgrain(x+2,y+2,28,11,matl,j+row)
  }
  if(c===0){
    tube('0 50 L 31 50 48 66 77 66 90 50 96 50',bronze,5)
    tube('0 55 L 28 55 44 71 79 71 92 55 96 55',iron,3)
    for(let x of [10,63])R(x,x===10?45:61,7,15,steel,ink,1)
    R(23,10,45,27,iron[1],iron[0],3)
    for(let j=0;j<4;j++)R(29,14+j*5,32,3,basalt[0],iron[2],1)
  }else if(c===1){
    for(let x of [5,68]){
      L([x,50,x+19,50,x+20,58,x+5,58,x+5,54,x+12,54],jade[3],2)
      leaf(x+5,85,-.44,11,4,moss)
    }
  }else if(c===2){
    for(let i=0;i<6;i++) {
      R(16*i,0,2,96,wood[1])
      L([i*16+4,5,i*16+8,22,i*16+4,69,i*16+8,87],wood[1])
    }
    for(let j of [16,64]){
      R(0,j,96,7,burgundy,ink)
      for(let x=0;x<96;x+=16)L([x,j+1,x+8,j+5,x+16,j+1],wood[4])
    }
    for(let x of [8,32,56,80]){
      R(x-1,0,2,96,wood[1])
      for(let y of [17,64])R(x-2,y,4,7,bronze[4])
    }
    L('3 32 L 24 43 43 31 39 34 23 54 10 42',wood[3],2)
    L('46 39 L 71 53 95 42 86 51 68 60 55 48',wood[1],2)
  }else{
    R(18,5,61,89,basalt[0],relic[1],22)
    R(24,11,49,83,iron[0],relic[2],19)
    R(29,16,39,77,night,relic[3],17)
    S('29 82 L 30 46 Q 46 18 65 42 L 66 84',relic,'shade',ink)
    mask(48,49,9)
    for(let j=0;j<3;j++)L([34,59+j*6,64,64+j*5],bone[2],3)
    R(22,81,50,13,basalt,ink,3)
  }
}
function foot(){
  slab(0,20,96,12,matl)
  slab(4,10,88,12,trim)
  slab(10,2,76,12,matl)
  for(let i=0;i<6;i++)R(16+i*12,5,6,5,matl[1])
  R(10,14,75,2,trim[5]);R(4,22,88,2,matl[5])
}
function totem(){
  if(c===1){
    vine(37,0,7,.43)
    S('2 46 Q 10 75 22 69 Q 38 74 46 46',jade,'metal',ink)
    B(24,46,21,6,jade,'light',ink)
    E(24,45,18,4,aqua[3],jade[0])
    blaze(24,45,11,aqua)
    L('5 53 Q 23 61 43 53',ivory[5],2)
    jewel(24,60,5,8,gold)
    return
  }
  if(c===2){
    tube([23,0,23,22],wood,5)
    link(23,21,6,bronze)
    B(23,42,17,18,red,'fire',ink)
    R(10,24,27,7,gold,ink,2)
    R(9,54,29,7,gold,ink,2)
    for(let j=0;j<6;j++)L([10+j*5,28,8+j*6,43,10+j*5,56],bronze[2])
    L([9,40,37,40],gold[6],2)
    for(let j=0;j<3;j++)feather(16+j*7,60,3.02+j*.14,12+j%2*7,3,j===1?red:gold)
    return
  }
  if(c===3){
    S('4 40 L 15 45 23 50 29 45 41 40 32 57 24 72 13 57',bone,'metal',ink)
    blaze(23,46,14,aqua)
    L([7,42,23,52,39,42],relic[6],2)
    jewel(23,57,6,12,blue)
    return
  }
  tube([23,0,23,28],trim,5)
  link(23,24,5,bronze)
  slab(11,33,25,29,bronze)
  R(15,35,17,24,gold,gold[1],2,'fire')
  R(18,40,11,12,gold[6],gold[3],2);R(20,42,4,8,white)
  for(let x of [16,29])R(x,34,2,25,bronze[2])
  slab(9,29,29,8,bronze)
  jewel(23,67,6,9,gold)
}


// 石雕文明。厚重面具、对称耳轮、收合眼帘和向下的水迹。
function stoneHead(){
  B(64,61,51,48,basalt,'metal',ink)
  for(let j=0;j<18;j++)at(64,61,j*PI/9,()=>{
    R(-4,-56,9,19,j%3?jade:ivory,ink,2,'metal')
    if(! (j%3))jewel(0,-48,3,5,gold)
  })
  both(()=>{
    S('12 50 Q 6 14 36 27 L 42 86 25 101 14 91 20 70',jade,'metal',ink)
    ring(20,86,12,17,gold,5)
    B(23,68,15,16,jade,'light',ink)
    rosette(23,68,11,ivory)
    S('15 35 L 20 24 39 23 31 42 14 56',jade,'flat',ink)
    L([16,43,26,38,28,29,35,27],ivory[5],2)
  })
  S('26 36 L 35 18 90 18 103 39 98 81 90 97 74 112 55 112 39 101 29 80',jade,'light',ink)
  P('64 32 L 96 34 95 75 84 71 71 79 68 90 85 89 76 104 63 110',jade[3])
  P('31 67 L 45 74 50 72 57 79 51 90 42 91 36 83',jade[4])
  both(()=>{
    P('28 42 L 44 40 60 49 59 59 47 54 30 56',jade[2],jade[1])
    L('30 42 Q 52 43 59 51',jade[6],3)
    S('31 59 Q 43 44 57 59 Q 42 68 31 59',jade,'light',jade[1])
    L('32 58 Q 41 65 55 58',jade[0],3)
    L('36 62 Q 43 67 54 61',ivory[5])
    L([36,67,41,70,50,67],jade[2])
    L([43,69,47,74,47,78],jade[2])
    D(43,72,jade[5])
    L([49,91,55,98,60,99],jade[2])
    L([33,49,38,47],jade[3])
  })
  S('60 52 L 65 48 69 64 75 76 68 80 58 79 53 76 59 67',jade,'metal',jade[1])
  L([61,55,61,70,56,75],jade[6],2)
  L([55,76,60,78,64,77,71,78],jade[1])
  P('46 88 Q 54 81 64 84 Q 72 81 81 88 L 70 95 56 95',jade[2],jade[1])
  L('48 87 Q 64 90 80 87',jade[0],2)
  L('54 90 Q 64 93 75 90',jade[5])
  L('54 102 Q 65 107 73 102',jade[4],2)
  S('21 27 L 33 10 49 13 53 8 76 8 79 13 98 10 108 28 91 38 63 33 33 39',basalt,'metal',ink)
  both(()=>{
    L([27,28,34,19,55,20],jade[5],3)
    L([28,32,46,29,46,24,38,24,38,27],gold[5],2)
    L([36,34,57,30],ivory[4],2)
  })
  jewel(64,24,15,22,ivory)
  jewel(64,24,11,17,gold)
  jewel(64,24,7,12,aqua)
  cross(62,20,white,2)
  for(const [x,y] of [[42,81],[78,53],[85,80],[91,59],[54,35],[44,99]]){
    D(x,y,jade[1]);D(x+1,y+1,jade[5]);L([x-2,y+2,x-4,y+2],jade[3])
  }
  L([75,10,80,19,82,26,78,33,83,39],jade[1])
  L([76,11,81,18,83,26],jade[5])
  vine(18,31,6,.42);vine(105,29,8,-.7)
  for(let j=0;j<6;j++)leaf(28+j*2,20,-.9+j*.32,10+j%3*2,5,j%2?moss:green)
  flower(37,14,5,mag)
  for(let j=0;j<4;j++)leaf(88+j*3,109,.71+j*.25,15-j,6,moss)
  for(const x of [24,92])drop(x,109,4,aqua)
}
function vine(x,y,n,z){
  for(let i=0;i<n;i++){
    const px=x+Math.round(4*sin(i*.95+z)),py=y+i*6
    L([px,py,x+round(4*sin((i+1)*.95+z)),py+6],green[0],3)
    L([px,py,x+round(4*sin((i+1)*.95+z)),py+6],moss[3])
    leaf(px,py,(i%2===0?1:-1)*(2.1+(i%3)*.2),7+i%4,3+i%2,i%3?green:moss)
  }
}
function shawl(x,y,scale,hue=red){
  at(x,y,0,()=>{
    S('-21 0 L 22 0 20 49 15 44 13 57 7 54 0 69 -7 55 -15 59 -18 41 -21 47',hue,'flat',wood[0])
    for(let x of [-18,-14,14,18])L([x,4,x*.84,42],gold[4])
    for(let j=0;j<3;j++){
      const y=19+j*10
      L([-15,y,0,y+12,15,y+1],j%2?hue[2]:gold[5],3)
    }
    jewel(0,24,12,16,hue);jewel(0,24,8,12,gold);jewel(0,24,4,7,hue)
    jewel(0,49,4,8,ivory)
    R(-21,1,42,7,gold,ink,2)
    for(let x=-18;x<18;x+=6)R(x,2,3,8,hue,hue[1])
  },scale)
}
function feather(x,y,a,h,w,p) {
  at(x,y,a,()=>{
    S([0,0,-w,-h*.48,-w*.65,-h*.79,0,-h,w*.74,-h*.76,w,-h*.39,w*.25,-h*.24,w*.54,-h*.24],p,'flat',ink)
    P([0,-2,0,-h+2,w-1,-h*.55,w-1,-h*.34,w*.42,-h*.3],p[3])
    L([0,0,0,-h*.87],ivory[5])
    L([0,-h*.5,-w*.88,-h*.67],p[6])
    L([1,-h*.29,w*.82,-h*.41],p[4])
    if(h>25)L([-w*.7,-h*.62,0,-h*.48,w*.7,-h*.59],gold[5],2)
  })
}
// 遗忘部落。木纹狐狸、绳结、扇羽与陶珠。
function villageMask(){
  for(let i=0;i<24;i++){
    const a=i*PI/12, p=[red,ivory,sea,bronze,red,ivory][i%6]
    feather(64,60,a,56+4*cos(i*PI),8,p)
  }
  B(64,60,46,47,wood,'metal',ink)
  ring(64,60,44,44,gold,5)
  for(let i=0;i<24;i++) {
    const a=i*PI/12
    bead(64+41*cos(a),60+42*sin(a),3,i%3===0?gold:sea)
  }
  both(()=>{
    S('26 11 Q 41 12 56 37 L 45 56 29 51 25 25',ivory,'light',ink)
    P('29 16 Q 36 16 49 37 L 33 42',red[3],wood[0])
    P([31,19,39,34,34,35],red[6])
  })
  S('33 40 L 50 28 61 32 74 28 95 40 95 60 86 77 75 85 71 101 57 102 51 86 38 79 31 61',ivory,'light',wood[0])
  both(()=>{
    P('35 44 L 53 36 43 45 55 50 60 60 47 53 35 50',red[3])
    P('34 53 Q 52 55 58 66 Q 42 67 34 53',wood[0],ink)
    L('38 55 Q 45 64 54 63',gold[5],2)
    D(42,57,white)
    P([33,56,43,68,52,68,43,73,36,68],red[3])
    L([42,75,52,71,55,74],red[4],2)
    L([52,76,57,81,58,88],ivory[3])
    R(21,69,5,28,gold,ink,2)
    bead(23,84,5,aqua);feather(23,85,2.97,27,6,red)
    feather(17,80,-2.82,20,4,ivory)
  })
  P([58,76,64,65,69,76,72,88,64,93,56,88],ivory[6])
  B(64,90,8,5,wood,'shade',ink)
  L([59,97,64,95,69,97],red[1])
  jewel(64,43,8,18,red);jewel(64,43,4,9,aqua)
  for(let i=0;i<13;i++)bead(37+i*4.5,98+7*sin(i*PI/12),3.5,i%3?gold:sea)
  jewel(64,111,6,11,gold)
  jewel(64,111,3,8,red)
}
// 不死埋骨地。王骨、金饰眼罩、潮湿蓝火。
function keeper(){
  for(let j=0;j<12;j++)at(64,63,j*PI/6,()=>{
    S('-6 -42 L -5 -53 0 -59 6 -53 6 -42',relic,'metal',ink)
  })
  ring(64,62,54,54,relic,8)
  B(64,62,48,46,basalt,'shade',ink)
  both(()=>{
    for(let i=0;i<4;i++) {
      feather(39,60+i*8,-1.26-i*.4,38-i*2,6,bone)
      L([35,61+i*7,16,53+i*11],relic[3])
    }
    tube('18 39 Q 4 54 10 76',bone,6);tip(11,76,2.76,22,4,bone)
    E(29,69,10,16,bone[3],ink)
  })
  slab(41,62,46,46,basalt,8)
  S('38 86 L 44 70 84 70 90 86 86 102 75 110 53 110 41 102',bone,'shade',ink)
  P([44,83,84,83,81,100,48,100],ink)
  for(let j=0;j<6;j++)B(49+j*6,99,3,7,bone,'light',ink)
  S('26 55 Q 26 25 44 23 L 64 18 84 23 Q 103 28 101 60 L 96 69 101 78 91 84 84 80 81 88 48 88 43 81 35 84 27 77 32 66',bone,'metal',ink)
  P([63,34,94,35,98,54,90,64,77,71,68,57],bone[3])
  both(()=>{
    S('28 48 Q 34 35 57 53 Q 63 65 53 72 L 43 74 36 68 31 61',basalt,'shade',bone[1])
    P('32 50 Q 43 47 57 56 L 51 69 41 70 33 60',ink)
    L('32 45 Q 43 40 57 51',bone[6],3)
    L('35 75 Q 45 80 50 73',bone[5],2)
    blaze(46,66,7,aqua)
    D(47,52,white)
    P([40,77,47,75,42,80],bone[1])
  })
  P([64,64,56,80,62,77,66,79,73,80],ink)
  for(let j=0;j<6;j++)R(47+j*6,82,6,10+(j===2||j===3?2:0),bone,bone[1],2,'metal')
  S('23 30 L 21 12 37 24 46 9 57 21 64 3 73 22 83 9 92 23 109 12 105 31 64 41',relic,'metal',ink)
  L([23,17,32,26,44,16,53,26,63,9,75,25,83,16,94,26,105,18],gold[5],2)
  L('24 31 Q 64 42 104 31',ivory[6],2)
  jewel(64,25,10,20,gold);jewel(64,25,6,15,aqua)
  L([87,36,84,42,88,46,83,49,84,55],bone[2])
  L([71,103,75,106,74,109],bone[1])
  cross(61,21,white,2)
}


// 破壁边框与室内悬挂物。只绘局部挂件，位置和运动由原生组件控制。
function hanging(){
  if(c===0){
    tube('2 0 L 2 24 Q 2 40 19 40 L 32 40 32 92',bronze,8)
    tube('12 0 L 12 14 Q 13 28 27 28 L 36 28 36 65',iron,6)
    for(let j=0;j<3;j++){R(24,49+j*13,19,6,bronze,ink,1);bolt(33,52+j*13,steel)}
    cog(25,82,14,9,bronze)
    bolt(25,82,aqua,6)
    tube('8 0 L 8 105',iron,3)
    for(let i=0;i<10;i++)R(5,12+i*9,6,4,bronze,ink,2)
    jewel(8,108,5,10,gold)
  }else if(c===1){
    vine(12,0,18,-.7);vine(24,0,12,.64);vine(39,0,9,-.23)
    flower(23,12,6,red);flower(14,43,7,orchid)
    for(let j=0;j<6;j++)leaf(14+3*j,12,-.6+j*.45,16,6,moss)
    drop(12,116,3,aqua)
  }else if(c===2){
    for(let j=0;j<4;j++)tube([4+j*11,0,4+j*11,16+j*15],wood,3)
    for(let j=0;j<4;j++)feather(4+j*11,14+j*15,3.2,29+j*4,6,j%2?ivory:red)
    for(let j=0;j<8;j++)bead(7+4*j,13+j*6,3,j%2?aqua:gold)
    jewel(36,101,4,9,gold)
  }else{
    for(let i=0;i<3;i++){
      let n=12-3*i
      for(let j=0;j<n;j++)at(8+i*15,4+j*7,j%2?.3:-.3,()=>link(0,0,4,relic))
      if(!i){mask(9,90,7);jewel(9,103,4,9,aqua)}
      else jewel(8+i*15,n*7+5,4,10,i===1?ice:violet)
    }
  }
}


// 自然的断层、楔状崩口和水晶原脉。背光片、咬边与地基互相独立。
const schist=[
ramp('1d202c 2d323f 404552 505763 626974 7f8591 999fad abb9cb'),
ramp('1e212b 292f3c 383e4b 484e59 606775 7b8392 989cb0 aab9cb'),
ramp('1d1f2c 292e3a 373d47 494d57 5b616c 6c7889 8697a1 a3b6bd')]
function seam(x,y,a,h) {
  at(x,y,a,()=>{
    L('1 0 L 2 -8 -3 -17 -1 -22 -2 -32 0 -40',iron[0],2)
    L('0 0 L 1 -7 -4 -16 -3 -20',schist[1][4])
    L([-3,-17,-7,-20,-9,-28],schist[0][1])
    D(-6,-18,schist[0][3]);D(1,-13,schist[2][5])
  },h/40)
}
function boulder(x,y,w,h,p,seed,glint=false) {
  // 岩块的亮面不按网格重复，裂隙服从同一倾斜方向。
  at(x,y,0,()=>{
    const u=seed*5%9,v=seed*23%10,z=seed*7%6
    const poly=[0,17+z,8,6+z,21,5+z,27+u,0,65+v,1,69+v,4,84,4,89,14,99,21,97,37,91,45+z,79,47+z,74,55,21+u,56,11,49+z,0,45]
    P(poly,p[2],p[0])
    P([1,18+z,9,7+z,21,6+z,28+u,1,65+v,2,68+v,5,82,5,86,15,58,14+z,49,10+z,28,12+z,17,17+z],p[4])
    P([2,19+z,17,18+z,28,13+z,49,11+z,58,15+z,86,16,77,22,64,27,53,25,46,27,22,26,9,34,1,32],p[3])
    P([87,15,98,22,95,37,90,44,77,46,66,53,60,43,72,38,77,22],p[1])
    P([1,36,15,32,24,35,33,31,51,29,27,40,35,41,10,45,2,45],p[1])
    P([10,46,40,42,54,40,59,43,67,53,28,55,15,51],p[1])
    L([6,20+z,18,20+z,30,14+z,45,14+z],p[4])
    L([26,6+z,32+u,2,46,2],p[5])
    L([14,51,38,49,51,43],p[2]);L([57,23,71,21,73,19],p[4])
    L([45+u,1,42,8,48+z,17,43+v,22,47+v,33],p[1])
    L([49+z,18,56+z,18,60+z,21],p[1])
    for(let j=0;j<16;j++){
      const a=13+((j+seed)*19)%67,b=6+((j+1)*13+seed*5)%32
      L([a,b,a+2+j%6,b-(j%3)],j%3===0?p[3]:p[2])
    }
    if(glint) {
      L([14,14+z,23,11+z,33,6,38,6],p[6])
      L([56,2,63+v,2,69+v,6,79,7],p[5])
      D(54,2,p[7])
    }
  },w/100,h/56)
}

function ridge(index) {
  let a=index*9247+46017
  const rng=n=>{a=(a*48271)%2147483647;return floor(n*a/2147483647)}
  // Diffuse rock feet, wedge-shaped overhangs and masonry recesses are all
  // bounded on every side. No crop, including when a neighbour disappears.
  if(index<4){
    const shapes=[
      [[9,48,53,36],[37,22,64,54],[61,49,72,48],[14,69,70,42],[94,80,60,20]],
      [[8,78,64,24],[36,65,64,42],[79,42,57,45],[111,70,40,24],[89,79,41,31]],
      [[20,43,73,55],[43,7,55,55],[74,27,66,49],[9,69,47,24],[73,65,56,41],[56,69,42,47]],
      [[1,78,71,29],[31,45,68,37],[66,64,56,39],[114,77,41,32]]
    ][index]
    for(const [x,y,w,h] of shapes)boulder(x,y,w,h,schist[rng(3)],rng(96),true)
    for(let j=0;j<4;j++){
      const x=20+rng(108), y=78+rng(28)
      boulder(x,y,10+rng(18),6+rng(10),schist[rng(3)],rng(40),j%3===0)
    }
    return
  }
  if(index<8){
    const p=schist[index%3]
    for(let j=0;j<6;j++){
      const x=27+j*17+rng(4)
      const h=55+rng(j===1||j===4?66:38)
      const z=12+rng(14)
      S([x-5,41,x+z,37,x+z*.86,h-12,x+z*.6,h-6,x+z*.45,h,x+z*.25,h-7,x-4,55],p,'shade',p[0])
      L([x+z*.48,h-6,x+z*.6,h-16,x+z*.73,44],p[3])
    }
    boulder(9,24,55,44,p,rng(88))
    boulder(36,7,73,60,p,rng(88))
    boulder(87,28,64,37,p,rng(88))
    boulder(21,38,50,34,p,rng(88))
    boulder(60,29,52,45,p,rng(88))
    return
  }
  const p=schist[(index+1)%3]
  for(let j=0;j<8;j++){
    const h=28+rng(25), w=45+rng(18)
    const x=j*11+5+rng(7), y=30+floor(j*5)+rng(15)
    boulder(x,y,w,h,p,rng(128),j%4===0)
  }
  for(let j=0;j<5;j++)boulder(rng(48)+9,64+rng(42),14+rng(16),8+rng(14),p,rng(96),j===2)
}

// Separate cut-stone details. No backdrop image is baked into these pieces.
// A natural, sloping crown, the face, shoulders, gate and footings are
// independent layers. Moss and roots can overlap neighbouring strata.
const gneiss=ramp('111c2d 172839 203844 2d4e58 406466 557e78 759c82 94b79c')
const chlorite=ramp('132336 19343f 254852 3c6564 527f74 739981 94b491 b0c8a0')
const fern=ramp('122a31 173d3b 28604a 467653 649658 8fb15e adc672 cbe995')
const patina=ramp('211d2b 3d3033 654436 986044 bf8544 deb465 f5d980 fff3b5')
const glaze=ramp('122036 153344 145360 257578 409c8b 74b69e a8d6ae dde7c1')
const china=ramp('1d2832 384850 566368 84826c b3a17a cdb989 e9d99b f8efbf')
function randgen(seed){
   let value=16319+seed*283
   return n=>{value=(value*48271)%2147483647; return floor(n*value/2147483647)}
}
function patch(x,y,w,h,index=1,bright=false){
  const rng=randgen(index)
  const list=[]
  for(let j=0;j<w;j+=3){
    const v=round(-sin((j+1)/w*PI)*h)+rng(3)
    const k=2+rng(6)
    list.push([x+j,y+v,k])
    E(x+j,y+v+3,4+rng(4),k,fern[0])
  }
  for(const [x1,y1,k] of list){
    const d=rng(3)
    P([x1-4,y1,x1,y1-3,x1+4,y1,x1+3,y1+3,x1,y1+2+k,x1-3,y1+4],fern[1+d])
    L([x1-2,y1,x1+1,y1-2,x1+4,y1-2],fern[d+3])
    for(let i=0;i<k+2;i++){
      const a=x1-4+rng(9),b=y1+rng(5)-2
      L([a,b,a+rng(3),b],fern[2+rng(4)])
    }
    if(rng(2)){
      L([x1+1,y1,x1,y1-3,x1-3,y1-4],fern[4])
      D(x1-3,y1-4,fern[5])
    }
    if(bright&&rng(3)==1){D(x1,y1-2,aqua[5]);D(x1+1,y1-1,sea[5])}
  }
}
function roots(x,y,h,index=1){
  const rng=randgen(index)
  let v=0,u=0
  while(v<h-4){
    let u1=u+rng(5)-2,v1=min(h,v+rng(5)+3)
    L([x+u,y+v,x+u1,y+v1],fern[0],2)
    L([x+u,y+v,x+u1,y+v1],fern[2])
    if(rng(4)){
      let side=rng(2)?1:-1
      const X=x+u1,Y=y+v1
      P([X,Y-2,X+side*5,Y-2,X+side*4,Y+2,X+side*2,Y+5,X,Y+1],fern[1+rng(3)],fern[0])
      L([X,Y,X+side*4,Y-1],fern[rng(2)+4])
      D(X+side*2,Y+1,fern[3])
    }
    v=v1;u=u1
  }
}
function fan(x,y,h,n){
  for(let i=0;i<n;i++){
    const a=-1.17+i*2.34/(n-1)
    const k=h-(i%3)*3
    at(x,y,a,()=>{
      P([0,0,-3,-k*.65,-1,-k,2,-k*.7,1,-3],fern[(i%3)+2],fern[0])
      L([-1,-k+2,-1,-k*.64,0,-3],fern[4+i%2])
    })
  }
}
function escarpment(){
  // Tilted pressure joints cross the crown behind the hair and continue
  // partway down each shoulder. Left side broken, right side intact.
  P('6 99 L 11 85 5 83 10 69 16 65 16 42 24 35 24 24 43 18 51 8 78 2 89 6 91 11 108 14 119 25 120 33 130 41 136 67 130 77 139 88 132 110 114 118 92 114 64 120 23 112',gneiss[1],gneiss[0])
  P('7 90 L 17 57 25 54 35 26 53 9 79 3 90 7 62 19 47 38 38 68 41 87 25 110 11 108',gneiss[3])
  P('27 30 L 42 22 53 10 81 4 62 16 43 27 32 38 18 67 15 66',gneiss[4])
  P('107 20 L 119 29 117 38 130 46 135 65 128 75 117 64 112 43 89 26',gneiss[2])
  P('123 42 L 131 48 133 67 128 71 129 59 120 48',gneiss[4])
  P('108 46 L 113 51 122 54 131 81 138 87 127 99 125 93 108 90',gneiss[3])
  P('118 78 L 126 75 123 65 135 83 138 88 131 86 124 79',gneiss[4])
  P('11 86 L 25 75 29 54 22 59 18 72 7 81',gneiss[2])
  L('13 83 L 22 74 28 56 36 54 45 30 62 21 70 14',gneiss[1])
  L('88 13 L 93 24 106 31 106 43 122 51 126 63',gneiss[1],2)
  L('126 64 L 119 67 124 78 110 95',gneiss[1])
  L('29 43 L 39 32 54 24 63 18',gneiss[5])
  const rng=randgen(942)
  for(let j=0;j<92;j++){
    let x=17+rng(109),y=31+rng(68)
    L([x,y,x+1+rng(3),y-rng(2)],gneiss[1+rng(3)])
  }
  B(72,66,48,51,gneiss,'shade',gneiss[1])
  patch(19,44,28,6,4);patch(42,23,38,7,18);patch(77,19,23,6,12);patch(107,38,13,4,5)
  roots(20,44,33,1);roots(109,29,40,5);roots(119,40,17,41)
  fan(81,17,16,7);fan(29,38,14,5)
}
function ancestor(){
  // Carved asymmetric planes, closed luminous eyes and a worn aquamarine
  // forehead stone. Dirt fills the lower creases. The edge stays chipped.
  const p=chlorite
  P('10 30 L 18 17 34 10 37 3 54 1 62 8 82 9 94 24 91 41 94 55 85 64 82 77 65 91 57 96 43 97 24 83 19 68 12 62 6 45',gneiss[2],gneiss[0],2)
  both(()=>{
    P('4 42 L 10 34 22 41 24 64 16 75 11 73 10 65 5 59',p[3],p[1])
    L([7,47,9,39,16,42,14,52,18,61,14,68],p[5],2)
    L([10,43,14,46,12,50,13,57,17,63],p[1],2)
    P([3,28,10,19,26,14,27,35,18,45,4,42],p[2],p[1])
    L([6,31,22,23,22,34,15,38,13,34,17,30],p[4],2)
    L([11,60,9,67,16,75,20,73],patina[3])
  },50)
  P('16 31 L 26 19 74 19 84 31 83 52 81 55 82 61 74 76 61 89 56 91 44 91 36 86 22 74 20 61 17 58',p[3],p[1],2)
  P('18 32 L 42 18 53 20 51 43 47 55 41 60 41 67 34 77 26 72 21 56',p[4])
  P('50 20 L 78 22 82 32 80 47 71 43 61 50 53 48 50 43',p[3])
  P('74 68 L 81 53 84 33 80 28 73 31 75 50 66 59 56 62 64 69 63 76 54 86 45 87 41 85 45 90 56 90 62 87',p[2])
  P('24 54 L 36 55 45 49 39 59 33 67 27 62',p[5])
  P('42 19 L 53 18 51 42 46 47 43 37 26 32',p[5])
  both(()=>{
    P('20 40 L 27 36 39 39 47 45 43 49 37 53 26 52 20 50',p[2],p[1])
    P('21 34 L 30 32 44 38 47 43 34 38 20 39',p[3],p[2])
    L([20,36,26,34,32,34,42,38],p[6],2)
    P('22 44 Q 32 36 44 46 Q 37 51 24 47',p[4],p[1])
    L('24 46 Q 32 51 43 46',p[1],2)
    L('25 49 Q 33 54 42 49',p[5])
    L([29,58,32,60,37,58],p[3]);L([33,62,34,68,40,73],p[2])
    L([25,49,28,51,33,52,38,51],p[4])
    L([21,27,28,25,43,29],p[6])
    L([36,80,43,85],p[2])
  },50)
  P('46 42 L 51 39 55 50 56 56 61 60 56 63 52 62 48 64 39 61 44 56',p[3],p[2])
  P('46 43 L 51 41 51 55 55 59 51 60 46 58 42 61',p[5])
  L([48,43,47,54,44,57],p[6],2);L([42,61,47,62,50,64,55,62,60,61],p[1])
  P('34 68 Q 40 66 45 67 L 50 68 54 66 64 68 58 74 42 75',p[3],p[2])
  L('35 68 Q 49 72 64 68',p[1],2);L([41,72,48,73,56,72],p[5])
  L([44,78,50,79,57,78],p[2]);L([43,81,50,83,54,82],p[4])
  P('12 26 L 18 13 36 5 63 4 77 8 84 11 91 27 65 22 50 29 36 22 22 23',gneiss[3],gneiss[1],2)
  both(()=>{
    P([16,23,22,15,32,12,40,13,45,22,36,18],p[4],gneiss[1])
    L([19,19,26,14,38,13],p[5]);L([22,25,35,22,42,25],patina[4],2)
  },50)
  P([39,11,48,1,54,2,63,13,50,29],p[2],p[1])
  jewel(50,14,7,12,patina);jewel(50,14,4,8,glaze)
  L([49,11,49,16],aqua[4]);D(49,10,aqua[6])
  L([18,27,24,29,25,34,31,37,31,42],p[2]);L([26,34,34,31,35,29],p[3])
  L([79,57,70,61,68,69,65,72,67,77],p[1]);L([73,61,69,65,70,68],p[4])
  for(const [x,y] of [[24,63],[31,58],[53,86],[65,62],[26,27],[70,38],[26,33],[37,63]]){
    D(x,y,p[2]);D(x+1,y+1,p[5]);D(x-1,y,p[3])
  }
  patch(10,24,24,8,12);patch(70,20,18,3,61,true)
  roots(11,27,27,23);roots(82,19,33,8);fan(23,16,11,5)
}


function archstones(){
  const p=gneiss
  // Hollow arch through the torso. Only the reveal is dark.
  P('6 88 L 11 77 9 69 16 58 14 47 24 26 38 18 42 6 69 1 98 14 105 24 121 33 126 49 123 63 135 78 132 91 95 90 75 82 44 91',p[2],p[0])
  P('33 89 L 34 62 40 34 68 15 91 28 106 50 107 87 95 91 92 60 72 36 48 61 46 90',p[1],p[0])
  P('47 90 L 47 56 51 41 58 34 71 29 86 36 94 46 97 56 97 90',0x0c1a26)
  both(()=>{
    P('11 76 L 18 54 17 46 25 29 38 21 53 23 37 42 35 62 32 76 20 86',p[3],p[2])
    P('7 85 L 19 70 29 64 35 57 30 71 31 81 17 89',p[4],p[1])
    P('26 29 L 37 23 44 13 58 11 69 23 54 27 42 34 34 45 18 51 21 38',chlorite[3],p[1])
    L([23,35,35,28,42,22,51,22,57,24],chlorite[5],2)
    L([24,45,34,42,42,33,51,29],chlorite[2],2)
    L([24,72,29,63,27,60,33,47],p[2]);L([23,71,29,64,28,60],p[4])
    P([37,78,38,48,42,45,47,47,46,83,40,83],p[3],p[1])
    L([40,78,41,51,44,50],p[4])
    P('39 49 L 43 37 57 26 70 26 66 33 56 39 49 49',chlorite[3],p[1])
    L([41,46,45,39,55,31,60,31],chlorite[5])
    L([47,48,56,37,64,34],p[2])
  },72)
  patch(15,55,17,5,1,true);patch(100,41,22,5,70)
  roots(17,57,21,9);roots(114,42,28,29)
}
function lip(n){
  const rng=randgen(303+n*857)
  const p=gneiss
  // 3 contiguous courses of worn cobbles. No straight patterned lower edge.
  let x=-5,y=14
  for(let j=0;j<8;j++){
    const w=12+rng(17),h=7+rng(8)
    y=13+rng(4)
    const z=x+w
    P([x,y+1,x+3,y-1,z-2,y-1,z,y+1,z-2,y+h-3,z-7,y+h,x+2,y+h-1],p[1],p[0])
    P([x+1,y+1,x+5,y,z-2,y,z-3,y+4,z-10,y+7,x+3,y+5],p[3])
    L([x+2,y+1,z-5,y+1,z-2,y+2],p[4])
    L([x+4,y+6,x+7,y+5,x+12,y+5],p[2])
    if(j%3===1)L([x+5,y+1,x+8,y+3,x+7,y+6],p[1])
    x=z-1
  }
  for(let i=0;i<38;i++){
    let ax=rng(117),ay=21+rng(8),v=rng(3)
    L([ax,ay,ax+rng(4),ay-1],p[v+1])
    if(v===1)D(ax,ay-1,p[4])
  }
  if(n==1){
    patch(4,15,22,4,2);patch(23,17,12,4,81)
    patch(80,17,35,6,44);patch(96,18,13,2,0,true)
    roots(18,19,15,63);roots(102,18,11,102)
    fan(110,14,8,4)
    for(const x of [35,37,45,55,67,74,76,85]){
      let y=16+rng(6);L([x,y,x+2,y-1],fern[3]);D(x+1,y-1,fern[5])
    }
  }else if(n==0){
    L([2,14,42,14,45,17,64,17,68,13,117,13],patina[2],2)
    for(let x of [14,18,71,74,106])bolt(x,15,patina,2)
  }else if(n==2){
    for(let x of [8,37,87,93])L([x,13,x+3,18,x+10,18],wood[3],2)
    patch(18,18,18,3,13);patch(78,16,14,3,31)
  }else{
    for(let x of [3,36,87])L([x,14,x+6,16,x+8,15,x+15,15],bone[3],2)
    for(let x of [20,21,102])D(x,14,ice[4])
  }
}
function gatePanel(c,open){
  const p=[iron,chlorite,wood,basalt][c]
  const ink=p[0], edge=[patina,glaze,wood,relic][c]
  if(!open){
    P([2,120,2,23,6,10,14,2,23,1,35,10,38,19,38,120],ink)
    if(c===0){
      R(5,10,29,109,iron,ink,2,'metal')
      for(const x of [8,14,23,29])R(x,10,3,108,steel[2],ink)
      for(let j=0;j<5;j++){
        const y=17+j*22
        R(4,y,32,5,bronze[2],ink)
        L([5,y+1,33,y+1],patina[4])
        for(let x of [8,31])bolt(x,y+2,patina,1)
      }
    }else if(c===1){
      P('4 118 L 4 26 7 12 17 5 23 5 32 14 35 26 35 118',gneiss[2],ink)
      P('6 112 L 7 28 11 18 17 13 21 13 29 20 31 28 32 114',chlorite[2],gneiss[1])
      L([9,91,10,31,14,23,19,20,26,26,29,86],p[3])
      L([18,9,18,39,14,48,18,60,17,74,16,88,19,101,18,113],p[1],2)
      L([19,9,19,39,15,48,19,60,18,74,17,88,20,101,19,113],p[3])
      L([7,39,15,46,18,45,22,50,31,43],p[1])
      L([6,84,10,77,15,79,20,74,27,77,32,72],p[1])
      L([9,28,13,32,13,39,20,45,25,39,25,30,30,26],p[4])
      L([8,94,13,86,20,80,27,86,30,95],p[4])
      L([9,73,15,69,12,66,9,60,12,52,8,47],p[4])
      L([30,73,23,69,26,65,30,60,26,52,31,47],p[4])
      P([11,59,19,43,28,58,19,76],p[1],p[3])
      L([16,73,22,73],p[3]);L([8,107,18,112,31,105],p[3])
      roots(8,17,17,27)
    }else if(c===2){
      for(let x of [6,13,20,27])R(x,10,7,110,wood,ink,1)
      for(let y of [13,94]){
        R(4,y,34,13,burgundy,ink)
        for(let j=0;j<5;j++)L([5+j*6,y+8,8+j*6,y+3,11+j*6,y+8],patina[4])
      }
      L([6,31,20,50,34,31],wood[1],4);L([6,90,20,73,34,90],wood[1],4)
    }else{
      R(5,13,30,105,relic[1],ink)
      for(let x of [10,19,28])P([x-1,12,x+3,24,x+2,93,x,110,x-2,97],bone[3],bone[1])
      for(let y of [16,98])R(3,y,34,6,relic,ink,2)
    }
    if(c!==1)R(17,42,6,38,edge[2],ink)
    if(c===0)cog(20,59,10,8,patina)
    if(c===2)mask(20,59,10,true)
    if(c===3)mask(20,59,9)
    if(c<2){
      jewel(20,59,6,11,patina)
      jewel(20,59,3,8,glaze)
      L([20,55,19,63],aqua[5])
    }
  }
  for(const side of [-1,1]){
    const x=side<0?0:35
    R(x,11,5,109,p[1],ink,1)
    L([x+2,15,x+2,117],p[3])
    for(let y of [14,30,91,110]){
      R(x,y,5,5,p[3],ink,1)
      if(open)R(x+1,y+1,3,1,aqua[4])
    }
  }
  P('0 27 L 1 13 9 4 18 1 25 1 36 10 39 22 36 27 33 17 26 11 21 9 14 10 6 17 3 27',p[3],ink)
  L([4,14,12,6,19,4,24,4,32,10,37,17],p[5])
  if(open)jewel(20,7,3,6,aqua)
}
function unseal(){
  const p=glaze
  P([6,37,4,24,6,20,11,16,12,11,26,11,27,15,33,22,32,29,25,37],p[2],gneiss[0])
  P([6,21,13,17,25,16,32,21,28,23,13,24],p[4])
  L([8,21,13,18,20,18],p[6])
  L([5,24,16,27,27,26,32,23],china[4],2)
  L([9,28,14,30,19,27,23,30,31,27],china[3])
  L([8,32,13,35,25,35,30,32],p[3])
  E(20,12,10,3,p[3],p[0]);E(20,12,7,2,p[0]);L([10,13,14,14,18,14],p[5])
  R(12,35,16,4,p[3],p[0],1)
  L([26,16,23,21,25,24,21,28],p[1])
  if(k===1)crack(17,14)
}
function casket(){
  const p=glaze
  const y=k===2?6:11
  P([3,22,4,y+4,9,y,29,y,35,y+5,36,22],p[3],gneiss[0])
  P([28,y+1,34,y+5,35,21,30,22],p[2])
  L([6,y+3,10,y+1,28,y+1],p[5],2)
  if(k===2){
    R(7,y+4,25,10,p[1],p[0],3)
    P([4,23,8,17,31,17,35,23],p[0],patina[2])
  }else{
    L([6,17,34,17],p[2])
    for(let x of [10,27])R(x,y,4,11,patina,patina[1],1)
    if(k===1)L([5,21,34,21],aqua[6],2)
  }
  R(3,22,34,17,p[2],p[0],2)
  R(5,24,28,9,p[3],p[1],1)
  R(4,22,32,3,patina,patina[1]);L([5,22,29,22],patina[5])
  R(6,34,28,4,patina[2],patina[0],1)
  for(let x of [6,28]){
    R(x,23,5,13,patina,patina[1],1)
    L([x+1,24,x+1,29],patina[5])
  }
  if(k!==2){
    R(15,21,9,10,patina,patina[1],2)
    R(17,24,5,4,patina[1],patina[0],1)
    D(19,25,gold[6])
  }else R(16,23,8,3,patina[3],patina[0])
}
function latch(){
  const x=k===0?10:30
  const p=patina
  P([5,37,6,30,14,27,28,28,35,33,35,38,28,39,7,39],gneiss[3],gneiss[1])
  L([7,32,12,30,31,30],gneiss[5])
  if(k!==2){
    tube([19,29,x,11],p,6)
    B(x,10,6,6,k?glaze:patina,'round',gneiss[0])
    E(x,10,4,4,k?aqua[4]:gold[4])
    L([x-2,9,x,7,x+2,8],k?aqua[6]:gold[6],2)
  }
  B(19,29,9,9,p,'shade',p[0]);B(19,29,6,6,p,'metal',p[1]);B(19,29,3,3,glaze,'shade',gneiss[1])
  L([18,28,20,28],p[5])
}


function cliffRoot(){
  // Tilted shelves tie the small figure to the stone directly above.
  const p=gneiss
  P('14 31 L 18 23 36 21 40 7 57 3 82 5 100 1 122 6 128 15 116 27 112 35 126 46 123 71 98 57 86 61 70 54 36 70 34 46 26 36',p[2],p[0])
  P('20 26 L 42 18 46 8 71 4 54 12 45 27 27 32',p[3])
  P('57 5 L 82 8 76 14 67 29 51 33 56 19',p[1])
  P('79 29 L 89 10 114 4 106 21 93 25 84 39',p[3])
  P('96 42 L 107 23 124 16 111 36 113 51',p[1])
  L([78,36,94,20,105,17,113,6],p[4])
  L([45,34,52,21,62,15,64,6],p[1])
  L([50,33,56,22,63,17],p[4])
  L([110,41,115,42,123,56],p[4])
  patch(20,25,27,3,46)
  patch(87,23,26,8,57,true)
  roots(95,20,39,22);roots(108,23,26,38)
  roots(27,27,39,44);roots(34,24,20,53)
  fan(103,19,13,5)
  const rng=randgen(908)
  for(let i=0;i<12;i++){
    let x=rng(99)+23,y=rng(20)+9
    L([x,y,x+3,y-1],p[1+rng(4)])
  }
}
function foothold(right){
  const p=gneiss
  // A fan of fractured stone shapes. The rounded fingers emerge from the
  // same dark slate as the adjoining rock rather than a separate plinth.
  P('1 76 L 14 58 28 56 34 43 44 42 49 22 63 21 66 9 79 2 91 11 93 36 78 50 68 69 49 72 27 85 8 84',p[1],p[0])
  P('12 65 L 24 59 33 47 44 45 52 28 59 25 66 22 68 13 76 9 74 21 59 34 51 50 43 52 30 64',p[3])
  P('5 77 L 14 64 23 63 33 54 49 49 55 36 64 30 58 45 46 58 38 61 29 72 26 82',p[2])
  L([12,74,22,66,33,59,43,58],p[1],2)
  P([74,10,89,6,92,14,90,30,80,41,70,45,56,62,42,65,52,57,65,36],p[3],p[1])
  P([69,56,79,43,92,37,86,52,74,65,60,70],p[2])
  L([64,35,74,32,81,22,91,19],p[4])
  L([48,62,55,55,58,49,65,44,71,38],p[1])
  L([53,52,49,62,45,65,42,78],p[1])
  for(let i=0;i<3;i++){
    const x=34+i*11,y=68-i*4
    P([x-4,y+7,x-3,y-1,x+4,y-6,x+13,y-6,x+13,y+4,x+5,y+7],p[3],p[1])
    L([x-3,y+4,x+1,y,x+10,y-3],p[4])
    L([x+3,y+4,x+8,y+4],p[2])
  }
  L([58,31,70,26,76,17,85,15],p[5])
  L([42,47,50,36,59,33,63,25,66,24],p[4])
  L([55,49,68,42,77,26],p[2])
  patch(12,63,25,6,right?82:5)
  patch(46,40,17,3,right?4:57,true)
  patch(27,69,22,3,right?31:42)
  fan(26,60,12,5)
  if(!right){
    roots(41,52,28,3);roots(53,40,16,6)
  }else{
    roots(19,61,13,7);roots(43,60,18,18)
    fan(57,36,10,6)
  }
}
function shoulder(side){
  const p=gneiss
  P([4,51,6,27,12,19,13,8,21,1,38,12,41,39,38,58,25,66,6,65],p[2],p[1])
  P('6 51 L 14 28 17 26 26 17 32 13 34 24 28 28 25 46 18 55',p[3])
  L([12,51,20,45,28,32,30,23],p[4])
  L([25,55,34,39,33,36,39,29],p[1])
  P([5,39,9,26,24,24,20,29,15,37,6,43],p[4],p[1])
  L([7,39,14,35,18,29,24,27],p[5])
  L([14,57,21,54,25,49,29,49,38,46],p[4])
  L([14,58,21,55,25,50,29,50,38,47],p[1])
  patch(13,28,15,4,side?9:14)
  if(!side){roots(9,29,31,8);roots(20,28,17,1)}
  else {roots(12,25,23,17);roots(7,30,18,36)}
}

function hangingRoots(v){
  const rng=randgen(281+v*129)
  for(let i=0;i<4;i++) {
    const x=7+i*7
    const h=18+rng(36)
    const sx=6+rng(7)
    P([x-sx/2,5,x+sx/2,2,x+1,h-3,x-2,h,x-4,h-8],gneiss[1],gneiss[0])
    L([x,5,x-1,h-12,x-3,h-3],gneiss[3])
    L([x,5,x+1,h-17],gneiss[2])
  }
  patch(7,13,20,5,2+v)
  roots(7,12,42+v*10,7+v)
  roots(27,14,46-v*18,17+v)
  roots(17,17,48-v*8,74+v)
  D(12,24,fern[5]);D(24,20,fern[4])
}

const build=(w,h)=>({w,h,data:new Uint32Array(w*h)})
function block(atlas,x,y,w,h,fn){
  begin()
  fn()
  let used=0
  for(let j=0;j<h;j++)for(let i=0;i<w;i++){
    const val=pixels[(j+O)*W+i+O]
    if(val) used++
    atlas.data[(y+j)*atlas.w+x+i]=val
  }
  return used
}
const list=[wall,column,pot,crate,chest,lever,plate,door,pipe,rotor,wire,tablet,floorPiece,beam]
const tiles=build(40*list.length,4*3*40)
const relief=build(544,512)
for(let culture=0;culture<4;culture++){
  for(let state=0;state<3;state++){
    world(culture,state)
    list.forEach((fn,j)=>assert(block(tiles,j*40,(culture*3+state)*40,40,40,fn)>0))
  }
  world(culture,0)
  const emblem=[astrolabe,stoneHead,villageMask,keeper][culture]
  for(const [x,y,w,h,fn] of [[0,0,128,128,emblem],[128,0,48,128,pillar],[176,0,64,112,banner],[240,0,112,96,arch],[352,0,96,96,masonry],[352,96,96,32,foot],[448,0,48,80,totem],[496,0,48,128,hanging]]){
    block(relief,x,y+culture*128,w,h,fn)
  }
}
out('tiles.png',png(tiles.w,tiles.h,tiles.data))
out('relief.png',png(relief.w,relief.h,relief.data))

const rock=build(640,384)
for(let j=0;j<12;j++)block(rock,(j%4)*160,floor(j/4)*128,160,128,()=>ridge(j))
out('seams.png',png(rock.w,rock.h,rock.data))


const panels=build(512,416)
for(let [x,y,w,h,fn] of [[0,0,144,122,escarpment],[144,0,104,104,ancestor],[248,0,144,92,archstones]]){
  assert(block(panels,x,y,w,h,fn)>0)
}
for(let i=0;i<4;i++){
  world(i,0)
  for(let n=0;n<2;n++)assert(block(panels,i*80+n*40,128,40,120,()=>gatePanel(i,n))>0)
  assert(block(panels,i*120,256,120,40,()=>lip(i))>0)
}
for(let [x,y,w,h,fn] of [[0,304,148,78,cliffRoot],[148,304,96,88,()=>foothold(false)],[244,304,96,88,()=>foothold(true)],[340,304,44,72,()=>shoulder(false)],[384,304,44,72,()=>shoulder(true)],[432,304,40,80,()=>hangingRoots(0)],[472,304,40,80,()=>hangingRoots(1)]]){
  assert(block(panels,x,y,w,h,fn)>0)
}
out('inlays.png',png(panels.w,panels.h,panels.data))
