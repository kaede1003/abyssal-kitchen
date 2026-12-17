// Pixel-art stone ground, periodic in both axes. Node 18+.
// Each Voronoi rock has its own chisel direction, vein, cleft and palette.
import fs from "node:fs"
import zlib from "node:zlib"

function word(num) {
  const b=Buffer.alloc(4)
  b.writeUInt32BE(num>>>0)
  return b
}
function chunk(key,bytes) {
  const payload=Buffer.concat([Buffer.from(key),bytes])
  let crc=0xffffffff
  for(const v of payload) {
    crc^=v
    for(let j=0;j<8;j++)crc=(crc>>>1)^((crc&1)?0xedb88320:0)
  }
  return Buffer.concat([word(bytes.length),payload,word(~crc)])
}

const W=1280,H=960,X=21,Y=29
const COLORS=[
  [0x241c38,0x312b45,0x3e3956,0x484568,0x575473,0x6c6a83,0x89859b,0xa89eaf],
  [0x231e3a,0x302c50,0x393a59,0x454a68,0x505875,0x636a89,0x788ca8,0x92a6bd],
  [0x261c3b,0x332b4a,0x403a58,0x504563,0x625373,0x776483,0x907f92,0xb3a6a2],
]
const mod=(v,n)=>v-n*Math.floor(v/n)
function mix(x,y,s) {
  let h=Math.imul(x+2997,1908849677)^Math.imul(y+87,2822231093)^s
  h=Math.imul(h^(h>>>16),2246822507)
  h=Math.imul(h^(h>>>13),3266489909)
  return ((h^(h>>>16))>>>0)/4294967296
}
function band(u,v,n,m,seed) {
  const a=n*u,b=m*v,x=Math.floor(a),y=Math.floor(b)
  const xx=mod(x+1,n), yy=mod(y+1,m), p=a-x,q=b-y
  return (mix(x,y,seed)*(1-p)+mix(xx,y,seed)*p)*(1-q)+
    (mix(x,yy,seed)*(1-p)+mix(xx,yy,seed)*p)*q-.5
}

const pts=[]
for(let y=0;y<Y;y++)for(let x=0;x<X;x++) {
  const rand=n=>mix(x,y,n)
  pts.push({
    x:.04+.92*rand(4),y:.04+.92*rand(41),
    palette:Math.floor(3*rand(61)),val:rand(15),face:rand(39)*.42+.05,
    size:rand(578)*.14,grain:rand(27),split:rand(131)>.63,
    slope:rand(133)*.69-.36,chip:rand(158)*.78-.39
  })
}

function pixel(x,y) {
  const u=x/W,v=y/H
  const large=band(u,v,7,6,50)
  const medium=band(u,v,26,18,87)
  const breakage=band(u,v,87,79,11)
  const grit=band(u,v,285,260,456)
  const shale=band(u,v,53,145,201)
  const stress=band(u,v,6,13,127)
  const px=u*X+.56*stress+.22*medium+.055*breakage+.018*grit
  const py=v*Y+.95*large+.23*medium+.11*shale+.034*grit+.11*Math.sin(u*25.13274123)
  const a=Math.floor(px),b=Math.floor(py)
  let best=10,second=10,ox=0,oy=0,ux=0,uy=0,r
  for(let k=-1;k<=1;k++)for(let l=-1;l<=1;l++) {
    const m=a+l,n=b+k,s=pts[mod(n,Y)*X+mod(m,X)]
    const dx=px-m-s.x,dy=py-n-s.y
    const d=dx*dx+dy*dy-s.size
    if(d<best){
      second=best;ux=ox;uy=oy
      best=d;ox=dx;oy=dy;r=s
    } else if(d<second) {second=d;ux=dx;uy=dy}
  }
  const nx=ux-ox,ny=uy-oy
  const dist=(second-best)/Math.max(.008,2*Math.sqrt((nx*X/W)**2+(ny*Y/H)**2))
  const light=(nx*.35+ny)>.16
  const bright=(nx*.36+ny)>.63
  const loss=large*.9+.56*stress+.46*(r.val-.5)
  const yFace=oy+ox*r.face+shale*.17+breakage*.22
  const base=loss<-.23?2:loss>.27?4:3
  let shade=base
  if(yFace<-.12)shade+=1
  if(yFace<-.34&&r.val>.3)shade+=1
  if(yFace>.31||ox>.44+oy*.22)shade-=1
  if(shale+grit*.24>.29&&yFace<.12)shade+=1
  if(r.split) {
    const cut=oy-ox*r.slope-r.chip
    const depth=ox+shale*.38
    if(cut>0&&cut<.23&&depth>.07)shade-=1
    if(cut>-.04&&cut<.021&&depth>.17)shade-=2
  }
  if(!light&&dist<7+breakage*6)shade-=1
  if(dist<1.26+shale*.43)shade=0
  else if(dist<3.4+shale*1.9) {
    if(light)shade=bright&&grit>.03?6:Math.min(5,base+2)
    else shade=1
  } else if(dist<5.3+shale*3.5&&bright)shade=Math.max(4,shade)
  if(grit+shale>.61&&dist>3)shade--
  return COLORS[r.palette][Math.max(0,Math.min(7,shade))]
}

const scan=Buffer.alloc(H*(W*3+1))
let at=0
for(let y=0;y<H;y++){
  at++
  for(let x=0;x<W;x++){
    const raw=pixel(x,y)
    scan[at++]=raw>>>16
    scan[at++]=(raw>>>8)&255
    scan[at++]=raw&255
  }
}
const png=Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),
  chunk("IHDR",Buffer.concat([word(W),word(H),Buffer.from([8,2,0,0,0])])),
  chunk("IDAT",zlib.deflateSync(scan,{level:9})),chunk("IEND",Buffer.alloc(0))])
fs.writeFileSync(new URL("../game/art/strata/matrix.png",import.meta.url),png)
console.log("Stone ·",W,"×",H,"·",pts.length,"formations")
