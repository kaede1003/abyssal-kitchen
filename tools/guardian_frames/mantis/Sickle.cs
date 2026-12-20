using System;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Drawing;
using System.Drawing.Imaging;
using System.Collections.Generic;
using V=System.Numerics.Vector3;
using UV=System.Numerics.Vector2;
using static System.MathF;
// Build the six raptorial segments in separate joint spaces. Original
// pigments are UV projected onto a raised chitin spine, cut bevels, the
// serrated cutting edge, fluted forearm armour and gold bearing caps.
public static class Sickle {
 const int W=368,H=236;
 record struct Tri(V A,V B,V C,UV D,UV E,UV F,float gain,int mat);
 static List<Tri> mesh = new();
 static int[] src;
 static UV[] joints={new(167,136),new(433,119),new(165,289),new(359,277),new(227,247),new(300,250)};
 static UV[] ends={new(25,409),new(518,408),new(167,136),new(433,119),new(165,289),new(359,277)};
 static UV[] anchors={new(32,42),new(32,42),new(25,185),new(25,185),new(260,165),new(260,165)};
 static UV axis,perp,zero;
 static int hand;
 static void Bind(int i){
    hand=i;zero=joints[i];axis=UV.Normalize(ends[i]-zero);
    perp=new UV(-axis.Y,axis.X)*(i%2==0?1:-1);
 }
 static UV pigment(float x,float y)=>zero+x*axis+y*perp;
 static int mask(UV uv){
    int x=(int)uv.X,y=(int)uv.Y;
    if(x<0||x>=558||y<0||y>=719)return 0;
    return (int)((uint)src[y*558+x]>>24);
 }
 static void Read(){
    using var image=new Bitmap("game/art/keepers/B003.png");
    var buf=image.LockBits(new Rectangle(0,0,image.Width,image.Height),ImageLockMode.ReadOnly,PixelFormat.Format32bppArgb);
    src=new int[image.Width*image.Height];Marshal.Copy(buf.Scan0,src,0,src.Length);
    image.UnlockBits(buf);
 }
 public static void Profile(){
    Read();
    for(int i=0;i<6;i++){
        Bind(i);Console.WriteLine("segment "+i);
        for(int x=-20;x<UV.Distance(joints[i],ends[i])+17;x+=i<2?6:10){
          var bars=new List<string>();int lo=-999;
          for(int y=-45;y<95;y++){
            bool filled=mask(pigment(x,y))>128;
            if(filled&&lo==-999)lo=y;
            if(!filled&&lo!=-999){if(y-lo>2)bars.Add(lo+":"+(y-1));lo=-999;}
          }
          Console.Write(x+"("+string.Join(",",bars)+") ");
        }
        Console.WriteLine("");
    }
 }
 static UV uv(V p)=>pigment(p.X,p.Y);
 static void Triad(V a,V b,V c,float gain=1,int mat=0){
    mesh.Add(new(a,b,c,uv(a),uv(b),uv(c),gain,mat));
 }
 static void Quad(V a,V b,V c,V d,float g=1,int mat=0) {
    Triad(a,b,c,g,mat);Triad(a,c,d,g,mat);
 }
 static void Chitin(float[,] profile,bool grip=false){
    // Transverse sections: reinforced cutting bevel, centre ridge,
    // enamel face, raised gold vein, and outer shell wall.
    float[] shift={0,.046f,.14f,.24f,.52f,.79f,.83f,.91f,.972f,1};
    float[] relief={.05f,.21f,.45f,.81f,1,.89f,.94f,.77f,.43f,.12f};
    float[] shine={.65f,1.03f,1,1,1,1.12f,1,1.11f,.64f};
    int[] metal={1,2,0,0,0,2,0,2,1};
    int n=profile.GetLength(0);
    for(int s=1;s>=-1;s-=2){
        V at(int k,int i){
            float h=profile[k,3];
            float dx=grip?0:-h*.23f*relief[i];
            return new V(profile[k,0]+dx,profile[k,1]+(profile[k,2]-profile[k,1])*shift[i],h*relief[i]*s);
        }
        for(int k=1;k<n;k++)for(int j=1;j<shift.Length;j++){
            Quad(at(k-1,j-1),at(k,j-1),at(k,j),at(k-1,j),shine[j-1],metal[j-1]);
        }
    }
    for(int i=1;i<n;i++)for(int side=1;side<=2;side++){
        V end(int j,int s)=>new V(profile[j,0],profile[j,side],profile[j,3]*s*(side==1?.05f:.12f));
        Quad(end(i-1,1),end(i,1),end(i,-1),end(i-1,-1),1,3);
    }
 }
 static void Tine(float x,float h,float width,float fall,float z=0){
    V root=new(x,h,z),cusp=new(x+width,h+1,z),tip=new(x+width*1.14f,h-fall,z*.7f);
    V lower=new(x+width*.38f,h-fall*.25f,z);
    for(int s=1;s>=-1;s-=2){
        V ridge=new(x+width*.62f,h-2,z+4.8f*s);
        Triad(root,cusp,ridge,.9f,1);Triad(root,lower,ridge,1,0);
        Triad(lower,tip,ridge,.90f,2);Triad(tip,cusp,ridge,.88f,0);
    }
 }
 // Faceted ferrule and domed central rivet. Unlike the blade's edge,
 // their silhouette stays circular when the hand turns on its axis.
 static void Joint(float x,float y,float w,float h,bool hinge=true){
    int count=16;
    for(int side=1;side>=-1;side-=2){
        V sphere(float a,float r,float z)=>new(x+Cos(a)*w*r,y+Sin(a)*h*r,z*side*w);
        float[] radius={1,.91f,.82f,.67f,.61f,.43f,.22f,0};
        float[] depth={0,.48f,.66f,.74f,.71f,.85f,.98f,1};
        int[] mat=hinge?new[]{1,3,2,2,1,3,4}:new[]{1,0,2,1,1,4,4};
        for(int j=0;j<count;j++)for(int i=1;i<radius.Length;i++){
            float a=j*2*PI/count,b=(j+1)*2*PI/count;
            Quad(sphere(a,radius[i-1],depth[i-1]),sphere(a,radius[i],depth[i]),sphere(b,radius[i],depth[i]),sphere(b,radius[i-1],depth[i-1]),1,mat[i-1]);
        }
    }
 }
 static void Model(int index){
    Bind(index);mesh.Clear();
    if(index==0){
        Chitin(new float[,]{
          {-7,-9,7,3},{1,-8,23,9},{12,0,35,12},{22,5,47,13},{30,8,51,14},
          {49,16,57,15},{68,22,64,15},{81,26,67,14},{103,31,71,13},{128,34,72,13},
          {145,36,71,12},{175,38,67,11},{202,36,62,11},{225,34,53,10},{249,25,43,9},
          {269,18,32,8},{283,10,22,6},{300,-1,8,3},{308,0,0,.1f}});
        Tine(19,9,19,11);Tine(42,19,17,11);Tine(57,23,15,10);Tine(80,29,17,14);
        Tine(98,33,16,14);Tine(119,36,21,17);Tine(147,39,19,16);
        Tine(174,40,19,16);Tine(199,38,19,14);Tine(224,35,17,12);
        Joint(1,1,16,17);
    }else if(index==1){
        Chitin(new float[,]{
          {-8,-8,7,6},{1,-8,14,11},{19,-4,27,14},{31,0,36,14},{46,6,41,14},{65,8,44,16},
          {81,12,47,15},{101,12,50,14},{123,11,51,14},{143,15,52,13},
          {162,17,51,12},{184,19,49,11},{202,21,46,11},{225,19,41,10},
          {251,17,34,9},{268,12,28,8},{280,8,22,7},{292,4,13,5},{301,0,0,.1f}});
        Tine(38,7,12,9);Tine(60,12,15,11);Tine(86,14,15,11);Tine(101,14,16,16);
        Tine(129,17,18,18);Tine(157,20,20,18);Tine(183,21,18,17);Tine(204,22,15,14);Tine(227,21,16,12);Tine(248,19,15,10);
        Joint(0,0,16,16);
    }else if(index==2){
        Chitin(new float[,]{
          {-5,-5,7,6},{5,-13,15,10},{23,-18,11,13},{48,-21,7,13},{62,-20,5,14},{81,-19,5,13},
          {100,-14,9,12},{121,-8,15,12},{140,-4,18,11},{154,-7,14,9},{161,0,3,7}},true);
        Tine(4,-8,16,14);Tine(28,-14,18,14);Tine(51,-17,14,11);Tine(66,-16,14,12);
        Tine(81,-15,16,12);Tine(105,-8,13,10);Tine(121,-4,10,6);
        Joint(0,0,12,12,false);Joint(153,0,14,15);
    }else if(index==3){
        Chitin(new float[,]{
          {-4,-9,5,8},{11,-16,7,10},{20,-19,9,13},{40,-20,6,15},{61,-20,4,15},{91,-21,5,14},
          {116,-16,9,14},{134,-10,13,13},{156,-6,17,11},{174,-6,15,12},{184,-3,7,7}},true);
        Tine(11,-12,12,13);Tine(26,-16,15,15);Tine(45,-16,16,16);Tine(68,-16,14,14);
        Tine(76,-16,15,14);Tine(99,-15,11,11);Tine(120,-8,13,12);Tine(133,-5,10,9);
        Joint(0,0,13,13,false);Joint(174,0,15,15);
    }else{
        float n=index==4?75:65;
        Chitin(new float[,]{
          {-5,-4,6,6},{1,-8,9,10},{14,-10,8,10},{n*.48f,-9,6,9},{n*.74f,-10,8,8},{n-4,-13,11,10},{n+5,-8,7,9}},true);
        Joint(0,0,10,11);Joint(n,0,12,12,false);
    }
 }
 static float sat(float v)=>Max(0,Min(1,v));
 static V sample(int x,int y) {
    int v=src[y*558+x];
    if(((uint)v>>24)<140) {
        for(int r=1;r<9;r++) {
            foreach(int n in neighbors){
                int offset=y*558+x+n*r;
                if(offset>=0&&offset<src.Length&&((uint)src[offset]>>24)>175) return rgb(src[offset]);
            }
        }
        return new V(159,62,48);
    }
    return rgb(v);
 }
 static int[] neighbors = {1,-1,-558,558,557,-557,559,-559};
 static V rgb(int v){
    return new V((v>>16)&255,(v>>8)&255,v&255);
 }
 static V tex(float x,float y){
    x=Max(0,Min(556,x));y=Max(0,Min(717,y));int i=(int)x,j=(int)y;
    return V.Lerp(V.Lerp(sample(i,j),sample(i+1,j),x-i),V.Lerp(sample(i,j+1),sample(i+1,j+1),x-i),y-j);
 }
 static int sat8(float x)=>Math.Min(255,Math.Max(0,(int)(x+.5f)));
 static int rgba(V v,int a)=>(a<<24)|(sat8(v.X)<<16)|(sat8(v.Y)<<8)|sat8(v.Z);
 static void Render(float a,int ss,int[] ret){
    int w=W*ss,h=H*ss;
    float[] depth=new float[w*h];
    Array.Fill(depth,-9999);
    int[] sides=new int[w*h];
    V[] px=new V[w*h];
    float k=ss;
    float sin=Sin(a),cos=Cos(a);
    V rot(V p) {
        return new V(p.X,p.Y*cos-p.Z*sin,p.Y*sin+p.Z*cos);
    }
    V screen(V p)=>rot(p)*k+new V(anchors[hand]*k,0);
    int id=0;
    V main=V.Normalize(new V(-.51f,-.85f,.73f)),
      half=V.Normalize(main+V.UnitZ),
      rim=V.Normalize(new V(.86f,-.57f,.36f));
    foreach (var t in mesh){
        id++;
        V p=screen(t.A),u=screen(t.B)-p,v=screen(t.C)-p;
        float det=u.X*v.Y-v.X*u.Y;
        if(Abs(det)<.008f) continue;
        V unit=V.Normalize(V.Cross(u,v))*Sign(det);
        float sun=Max(0,V.Dot(unit,main)),fill=Max(0,V.Dot(unit,rim));
        float gloss=Pow(Max(0,V.Dot(unit,half)),23);
        float hot=Pow(Max(0,V.Dot(unit,rim)),11);
        float cut=(sun>.3f?.035f:0)+(sun>.75f?.06f:0);
        float fresnel=Pow(1-unit.Z,4);
        float shade=.75f+.28f*sun+.12f*fill+cut;
        V col=new V(1.02f,.999f,.99f)*shade*t.gain;
        V extra=new V(50,43,26)*gloss + new V(44,43,60)*hot + new V(35,22,15)*fresnel;
        if(t.mat==4) extra+=new V(81,38,21)*gloss;
        V low=V.Min(p,V.Min(p+u,p+v)),high=V.Max(p,V.Max(p+u,p+v));
        int x0=Math.Max(0,(int)low.X),x1=Math.Min(w-1,(int)high.X),y0=Math.Max(0,(int)low.Y),y1=Math.Min(h-1,(int)high.Y);
        UV b=t.E-t.D,c=t.F-t.D;
        float ux=v.Y/det,uy=-v.X/det,vx=-u.Y/det,vy=u.X/det;
        for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){
            float dx=x+.5f-p.X,dy=y+.5f-p.Y,l=ux*dx+uy*dy,m=vx*dx+vy*dy;
            if(l<-.0001f||m<-.0001f||l+m>1.0001f) continue;
            int z=y*w+x;
            float f=p.Z+u.Z*l+v.Z*m;
            if(f<depth[z]) continue;
            depth[z]=f;sides[z]=id;
            UV st=t.D+b*l+c*m;
            V baseColor=tex(st.X,st.Y);
            switch(t.mat) {
                case 1:baseColor=V.Lerp(new V(71,24,45),baseColor,.28f);break;
                case 2:baseColor=V.Lerp(new V(251,188,86),baseColor,.28f);break;
                case 3:baseColor=V.Lerp(new V(174,66,27),baseColor,.29f);break;
                case 4:baseColor=V.Lerp(new V(197,15,44),baseColor,.15f);break;
            }
            px[z]=baseColor*col+extra*(t.mat==2?1.65f:.80f);
        }
    }
    int[] nei={1,-1,w,-w};
    V ink=new V(27,16,42);
    for(int j=0;j<H;j++) for(int i=0;i<W;i++) {
        V col=default;
        int alpha=0;
        for(int y=j*ss;y<(j+1)*ss;y++) for(int x=i*ss;x<(i+1)*ss;x++){
            int z=y*w+x;
            if(sides[z]==0) continue;
            alpha++;
            V paint=px[z];
            if(y>1&&y<h-2&&x>1&&x<w-2){
                float cut=0;
                foreach(int n in nei) {
                    float d=depth[z]-depth[z+n];
                    float far=depth[z]-depth[z+2*n];
                    if(d>22*k)cut=Max(cut,.97f);
                    else if(far>36*k)cut=Max(cut,.75f);
                    else if(d>7*k || far>14*k)cut=Max(cut,.61f);
                    else if(sides[z]!=sides[z+n]&&d>4*k)cut=Max(cut,.39f);
                }
                paint=V.Lerp(paint,ink,cut);
            }
            col+=paint;
        }
        if(alpha>0){
            ret[j*W+i]=rgba(col/alpha,(255*alpha+ss*ss/2)/(ss*ss));
        }
    }
 }
 static void Save(string file,int[] data,int w,int h){
    using var bmp=new Bitmap(w,h,PixelFormat.Format32bppArgb);
    var rect=new Rectangle(0,0,w,h);
    var buf=bmp.LockBits(rect,ImageLockMode.WriteOnly,PixelFormat.Format32bppArgb);
    Marshal.Copy(data,0,buf.Scan0,data.Length);
    bmp.UnlockBits(buf);
    bmp.Save(file,ImageFormat.Png);
 }
 public static void Bake(int ss,string prefix){
    Read();
    int frames=31,cols=8,width=W*cols,height=H*8;
    int[] data=new int[width*height];
    for(int i=0;i<6;i++) {
        Model(i);
        Console.WriteLine("Segment "+i+" Triangles "+mesh.Count);
        Parallel.For(0,frames,new ParallelOptions {MaxDegreeOfParallelism=6},f=>{
            var frame=new int[W*H];Render((f-15)*PI/36f,ss,frame);
            int index=f+i%2*frames,x=(index%cols)*W,y=(index/cols)*H;
            for(int j=0;j<H;j++) for(int k=0;k<W;k++) {
                int pix=frame[j*W+k];if(pix!=0) data[(y+j)*width+x+k]=pix;
            }

        });
    }
    Save(prefix+".png",data,width,height);
 }
}
