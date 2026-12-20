// Bake the mobile illustrations into orthographic action cels. The game
// only needs the resulting PNGs and placement table, never a .NET runtime.
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Globalization;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Collections.Generic;
using static System.MathF;
using V = System.Numerics.Vector3;
using UV = System.Numerics.Vector2;

public sealed class ActionBake {
    static float Sat(float a) => Math.Clamp(a,0,1);
    static float Ramp(float a,float b,float x) { float u=Sat((x-a)/(b-a));return u*u*(3-2*u); }
    static V Tilt(V p,float x,float y,float z) {
        float v=p.Y*Cos(x)-p.Z*Sin(x);
        float w=p.Y*Sin(x)+p.Z*Cos(x);
        float u=p.X*Cos(y)+w*Sin(y);
        return new V(u*Cos(z)-v*Sin(z),v*Cos(z)+u*Sin(z),w*Cos(y)-p.X*Sin(y));
    }
    static V About(V pt,V axis,float a) {
        axis=V.Normalize(axis);
        return pt*Cos(a)+V.Cross(axis,pt)*Sin(a)+axis*V.Dot(pt,axis)*(1-Cos(a));
    }

    // A closed pair of relief surfaces meeting at each visible contour.
    // Thin tips, holes between antlers and the blades of the propeller do
    // not acquire the full depth of the central mass.
    int w,h,id,ox,oy,px,py,frames,cols,tw,th;
    float scale,tx,ty;
    string name;
    int[] ink;
    float[] relief;
    const int SS=2;
    const int Step=2;
    struct Node {
        public V pos;
        public UV uv;
        public float light;
        public Node(V p,UV t,float l){pos=p;uv=t;light=l;}
    }
    static int[] Pixels(Bitmap im) {
        var rect=new Rectangle(0,0,im.Width,im.Height);
        var data=im.LockBits(rect,ImageLockMode.ReadOnly,PixelFormat.Format32bppArgb);
        var pixels=new int[im.Width*im.Height];
        Marshal.Copy(data.Scan0,pixels,0,pixels.Length);
        im.UnlockBits(data);
        return pixels;
    }
    static void Save(string path,int[] pixels,int width,int height) {
        using var bitmap=new Bitmap(width,height,PixelFormat.Format32bppArgb);
        var data=bitmap.LockBits(new Rectangle(0,0,width,height),ImageLockMode.WriteOnly,PixelFormat.Format32bppArgb);
        Marshal.Copy(pixels,0,data.Scan0,pixels.Length);
        bitmap.UnlockBits(data);
        bitmap.Save(path,ImageFormat.Png);
    }
    void Sculpt() {
        relief=new float[ink.Length];
        for(int k=0;k<ink.Length;k++)
            relief[k]=(ink[k]>>>24)<50 || k%w==0 || k%w==w-1 || k<w || k>=w*(h-1) ? 0 : 999;
        for(int sign=1;sign>=-1;sign-=2)
        for(int j=w+1;j<ink.Length-w-1;j++){
            int k=sign==1? j : ink.Length-1-j;
            relief[k]=Min(relief[k],Min(1+Min(relief[k-sign],relief[k-w*sign]),
                1.4142f+Min(relief[k-w*sign-1],relief[k-w*sign+1])));
        }
        float radius=id switch {1=>51,4=>86,5=>36,6=>12,7=>76,8=>23,9=>21,10=>7,11 or 111=>23,12=>9,13=>19,15=>64,16=>34,_=>12};
        for(int k=0;k<relief.Length;k++){
            float u=Sat(1-relief[k]/radius);
            relief[k]=radius*Sqrt(1-u*u);
        }
        for(int pass=0;pass<3;pass++){
            var old=(float[])relief.Clone();
            for(int j=w+1;j<old.Length-w-1;j++)
                relief[j]=(old[j]*4+old[j-1]+old[j+1]+old[j-w]+old[j+w])*.125f;
        }
    }

    // Local articulation in painter coordinates. The mounting joint stays
    // in the simulation plane. U=0 matches the neutral drawing.
    V Pose(float x,float y,float z,float u) {
        V p=new V(x,y,z);
        var a=new V(px,py,0);
        V v=p-a;
        switch(id){
            case 1: // angler lamp, bulb nods later than the stalk
                var stem=new V(135,108,0);
                float bulb=Ramp(101,146,y)*Ramp(221,178,x);
                p=V.Lerp(p,stem+Tilt(p-stem,-.31f*u,.48f*u,.28f*u),bulb);
                return a+Tilt(p-a,.15f*u,-.53f*u,.23f*u);
            case 4: // roll the knuckles around the slant of the forearm
                var elbow=new V(344,464,0);
                var axis=new V(-59,223,0);
                float fore=Ramp(380,451,y);
                return V.Lerp(a+Tilt(v,.28f*u,-.24f*u,0),
                    elbow+About(p-elbow,axis,.79f*u),fore);
            case 5: // coil loops out of the plane around the tip of the spine
                var bend=new V(521,310,0);
                var tail=V.Lerp(v,bend-a+Tilt(p-bend,.54f*u,.33f*u,.32f*u),Ramp(274,425,y));
                return a+Tilt(tail,-.23f*u,.82f*u,.15f*u);
            case 6: // square rig with moving canvas and free leech
                v.Z+=u*42*Ramp(338,487,x)*Sin((y-21)*.017f);
                return a+Tilt(v,.12f*u,-.86f*u,.09f*u);
            case 7: // contraction on the rim of the bell, crown stays rounded
                float bell=Ramp(225,62,y);
                v.Z+=bell*48*Cos(v.X/215);
                var sideAxis=new V(Sign(v.X)*110,0,0);
                var tip=sideAxis+Tilt(v-sideAxis,0,Sign(v.X)*u*.75f,0);
                return a+Tilt(V.Lerp(v,tip,Ramp(95,235,Abs(v.X))),.38f*u,0,0);
            case 8: // pitch is driven by the neck; here turn the solid rack in yaw
                v.Z+=Ramp(140,480,x)*(28+21*Sin(x*.034f));
                return a+Tilt(v,-.12f*u,.73f*u,.022f*u);
            case 9: // broad paddle stroke, trailing fin on a second hinge
                var joint=new V(357,466,0);
                v=V.Lerp(v,joint-a+Tilt(p-joint,.38f*u,-.4f*u,.19f*u),Ramp(311,398,x));
                return a+About(v,new V(.44f,-.87f,0),.99f*u);
            case 10: // forewing and hindwing close at different angles
                float fan=name.Contains("fan")?.74f:1;
                float sign=px<310?-1:1;
                float span=Sat(Abs(v.X)/258f);
                v.Z+=27*Sin(PI*span)+18*Sin(v.Y*.024f)*span;
                return a+Tilt(v,.24f*u*fan,-sign*(1.29f*fan*u),sign*.21f*u);
            case 11:case 111:
                var baseTail=new V(463,py,0);
                float t=Ramp(408,558,x);
                v=V.Lerp(v,baseTail-a+Tilt(p-baseTail,.6f*u,.84f*u,-.44f*u),t);
                return a+Tilt(v,-.3f*u,-.56f*u,.11f*u);
            case 12: // the hanging lantern counter-swings on its pin
                var hook=new V(64,63,0);
                var row=About(v,new V(-.82f,.57f,0),.49f*u);
                var lamp=About(hook-a,new V(-.82f,.57f,0),.49f*u)
                    +Tilt(p-hook,.11f*u,.74f*u,.63f*u);
                return a+V.Lerp(row,lamp,Ramp(138,104,x)*Ramp(57,91,y));
            case 13: // rotate the spar and twist the outer primaries
                bool front=name.EndsWith("wing");
                float s=front?1:-1;
                var shoulder=new V(px,py,0);
                var elbow13=front?new V(404,193,0):new V(149,166,0);
                var distal=Ramp(.32f,.82f,v.Length()/360);
                var flight=V.Lerp(v,elbow13-shoulder+
                    Tilt(p-elbow13,.36f*u,-s*.37f*u,s*.19f*u),distal);
                return a+About(flight,new V(.38f,s*.81f,0),-.91f*u);
            case 15: // piston and riveted hammer, each made of rigid plates
                var pin=name.EndsWith("far")?new V(89,357,0):new V(519,352,0);
                var roll=About(p-pin,new V(name.EndsWith("far")?-35:-18,160,0),.72f*u);
                return a+Tilt(V.Lerp(v,pin-a+roll,Ramp(314,370,y)),.22f*u,0,0);
            case 16:
                return a+Tilt(v,.29f*u,.94f*u,0);
        }
        return p;
    }

    // The rotating screw uses an actual tapered helical surface instead
    // of a flattened painting. UVs preserve the brass palette of the skull.
    Node Screw(int j,int i,float u){
        float f=j/208f, phi=i*PI/36;
        float theta=phi+u*Tau;
        float pitch=f*6.45f-phi/Tau;
        float lip=Ramp(.29f,.44f,pitch-Floor(pitch))*(1-Ramp(.47f,.62f,pitch-Floor(pitch)));
        float r=(1+f*53)*(1+.27f*lip);
        var p=new V(3+f*204,228-f*23+r*Sin(theta),r*Cos(theta));
        p.X+=.135f*p.Z;
        float light=.78f+.22f*Cos(theta+.61f)+.33f*lip+.11f*Sin(phi*4);
        var uv=new UV(4+201*f,228-f*23+(49*f)*Sin(phi)-oy);
        return new Node(p,uv,light);
    }

    Node Vertex(int j,int k,float u,bool back){
        int x=Math.Min(j*Step,w-1),y=Math.Min(k*Step,h-1);
        float z=relief[y*w+x]*(back?-.8f:.83f);
        var pt=Pose(x+ox,y+oy,z,u);
        return new Node(pt,new UV(x,y),1);
    }

    // Two-sided, z-buffered triangles. Alpha coverage is resolved before
    // box filtering so bright filigree retains a clean edge on a dark wall.
    void Tri(Node a,Node b,Node c,int[] frame,float[] zbuf,int width,int height,float u,bool back){
        float x1=b.pos.X-a.pos.X,x2=c.pos.X-a.pos.X;
        float y1=b.pos.Y-a.pos.Y,y2=c.pos.Y-a.pos.Y;
        float det=x1*y2-y1*x2;
        if(Abs(det)<.001f)return;
        int x0=Math.Max(0,(int)Floor(Min(a.pos.X,Min(b.pos.X,c.pos.X))));
        int y0=Math.Max(0,(int)Floor(Min(a.pos.Y,Min(b.pos.Y,c.pos.Y))));
        int xn=Math.Min(width-1,(int)Max(a.pos.X,Max(b.pos.X,c.pos.X)));
        int yn=Math.Min(height-1,(int)Max(a.pos.Y,Max(b.pos.Y,c.pos.Y)));
        float inv=1/det;
        V normal=V.Normalize(V.Cross(b.pos-a.pos,c.pos-a.pos));
        if(normal.Z<0)normal=-normal;
        float shine=Sat(-normal.X*.38f-normal.Y*.55f+normal.Z*.74f);
        float light=1;
        if(id==14) light=.63f+.39f*shine+.41f*Pow(shine,13);
        else {
            float spec=id is 8 or 15 or 16 or 10 or 13?.34f:.12f;
            light+=Abs(u)*(.53f*(shine-.74f)+spec*Pow(shine,14));
            if(back)light*=.78f;
        }
        for(int y=y0;y<=yn;y++) for(int x=x0;x<=xn;x++){
            float dx=x+.5f-a.pos.X,dy=y+.5f-a.pos.Y;
            float i=(dx*y2-dy*x2)*inv, j=(dy*x1-dx*y1)*inv, k=1-i-j;
            if(i<-.0001f || j<-.0001f || k<-.0001f)continue;
            int at=y*width+x;
            float z=a.pos.Z*k+b.pos.Z*i+c.pos.Z*j;
            if(z<=zbuf[at])continue;
            UV uv=a.uv*k+b.uv*i+c.uv*j;
            int pixel=ink[Math.Clamp((int)Round(uv.Y),0,h-1)*w+Math.Clamp((int)Round(uv.X),0,w-1)];
            if(id==14 && (pixel>>>24)<30)pixel=unchecked((int)0xff93431d);
            int alpha=pixel>>>24;
            if(alpha==0)continue;
            float gain=light*(k*a.light+i*b.light+j*c.light);
            int red=Math.Min(255,(int)(((pixel>>16)&255)*gain));
            int green=Math.Min(255,(int)(((pixel>>8)&255)*gain));
            int blue=Math.Min(255,(int)((pixel&255)*gain));
            zbuf[at]=z;
            frame[at]=alpha<<24|red<<16|green<<8|blue;
        }
    }

    void Render(int index,int[] output){
        int width=tw*SS,height=th*SS;
        int[] pixels=new int[width*height];
        float[] depths=new float[pixels.Length];
        Array.Fill(depths,float.MinValue);
        float u=Angle(index);
        int nx=id==14?209:((w-2)/Step+2), ny=id==14?73:((h-2)/Step+2);
        for(int pass=0;pass<(id==14?1:2);pass++){
            var row=new Node[nx];
            for(int k=0;k<ny;k++){
                Node a=default,b=default;
                for(int j=0;j<nx;j++){
                    Node cur=id==14?Screw(j,k,u):Vertex(j,k,u,pass==1);
                    cur.pos=(cur.pos-new V(px,py,0))*scale*SS+new V(tx*SS,ty*SS,0);
                    Node up=row[j];
                    if(k>0 && j>0){
                        Tri(a,up,cur,pixels,depths,width,height,u,pass==1);
                        Tri(a,cur,b,pixels,depths,width,height,u,pass==1);
                    }
                    a=up;b=cur;row[j]=cur;
                }
            }
        }
        int offset=(index%cols)*tw+(index/cols)*tw*th*cols;
        for(int y=0;y<th;y++)for(int x=0;x<tw;x++){
            int r=0,g=0,b=0,alpha=0;
            for(int j=0;j<SS;j++)for(int i=0;i<SS;i++){
                int pixel=pixels[(y*SS+j)*width+x*SS+i],a=pixel>>>24;
                alpha+=a;r+=a*(pixel>>16&255);g+=a*(pixel>>8&255);b+=a*(pixel&255);
            }
            if(alpha==0)continue;
            if(x==0||y==0||x==tw-1||y==th-1)throw new Exception(name+" margin overflow");
            output[offset+y*tw*cols+x]=(alpha/(SS*SS))<<24 | r/alpha<<16 | g/alpha<<8 | b/alpha;
        }
    }
    float Angle(int j)=>id==14?j/(float)frames:2f*j/(frames-1)-1;
    string BakeOne(string spec,string src,string dst){
        string[] fields=spec.Split('\t');
        name=fields[0];id=int.Parse(name.Substring(1,3));
        ox=int.Parse(fields[1]);oy=int.Parse(fields[2]);
        px=int.Parse(fields[3]);py=int.Parse(fields[4]);
        scale=Math.Clamp(float.Parse(fields[5],CultureInfo.InvariantCulture)*3.1f,.48f,.95f);
        using var img=new Bitmap(Path.Combine(src,name+".png"));
        w=img.Width;h=img.Height;
        ink=Pixels(img);Sculpt();
        frames=id switch{ 14=>16,8 or 4 or 15 or 13 or 10=>33,_=>25 };
        cols=frames==16?4:frames==33?6:5;
        if(id is 12 or 16)cols=8;
        V lo=new V(float.MaxValue),hi=new V(float.MinValue);
        for(int j=0;j<frames;j++){
            for(int y=0;y<h;y+=3)for(int x=0;x<w;x+=3){
                if((ink[y*w+x]>>>24)==0)continue;
                foreach(float side in new[]{-.80f,.83f}){
                    var p=Pose(x+ox,y+oy,side*relief[y*w+x],Angle(j))-new V(px,py,0);
                    lo=V.Min(lo,p);hi=V.Max(hi,p);
                }
            }
        }
        if(id==14){lo=new V(-217,-90,0);hi=new V(17,75,0);scale=.84f;}
        tx=Ceiling(12-lo.X*scale);ty=Ceiling(12-lo.Y*scale);
        tw=(int)Ceiling((tx+12+hi.X*scale)/4)*4;
        th=(int)Ceiling((ty+12+hi.Y*scale)/4)*4;
        int rows=(frames+cols-1)/cols;
        int[] sheet=new int[tw*cols*th*rows];
        Parallel.For(0,frames,new ParallelOptions{MaxDegreeOfParallelism=8},i=>Render(i,sheet));
        Save(Path.Combine(dst,name+".png"),sheet,tw*cols,th*rows);
        Console.WriteLine($"{name} {frames} x {tw}x{th}");
        return FormattableString.Invariant($"\t\"{name}\":[{frames},{cols},{tw},{th},{tx},{ty},{scale:F8}],");
    }

    // Material sockets travel with the projected mesh (e.g. a lantern
    // on a swinging oar). Record them in source pixels around each pivot.
    string Anchor() {
        (int x,int y) = name switch {
            "B001_crown" => (109,199), "B007_canopy" => (309,151),
            "B010_wing_l" => (39,81), "B010_wing_r" => (597,81),
            "B011_flow" => (567,166), "B012_oar" => (63,144),
            "B013_wing" => (492,95), "B015_arm" => (470,507),
            "B016_swing" => (303,610), _ => (-1,0)
        };
        if(x<0)return null;
        float z=relief[(y-oy)*w+x-ox]*.83f;
        var values=new List<string>();
        for(int j=0;j<frames;j++){
            V d=Pose(x,y,z,Angle(j))-new V(px,py,0);
            values.Add(FormattableString.Invariant($"{d.X:F2},{d.Y:F2}"));
        }
        return "\t\""+name+"\":["+String.Join(",",values)+"],";
    }

    public static void Bake(string src,string target,string table){
        Directory.CreateDirectory(target);
        var rows=new List<string>{"extends RefCounted","# Generated by tools/guardian_frames. Frame count, columns, resolution, pixel socket, sampling scale.","const DATA:={"};
        var sockets=new List<string>();
        foreach(var line in File.ReadLines(Path.Combine(src,"rig.tsv"))){
            var baker=new ActionBake();
            rows.Add(baker.BakeOne(line,src,target));
            string anchor=baker.Anchor();
            if(anchor!=null)sockets.Add(anchor);
        }
        rows.Add("}");
        rows.Add("const SOCKETS:={");
        rows.AddRange(sockets);
        rows.Add("}");
        File.WriteAllLines(table,rows);
    }
}
