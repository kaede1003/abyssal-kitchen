using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Collections.Generic;
using static System.MathF;
using P=System.Numerics.Vector2;
using C=System.Drawing.Color;

// Offline pose painter. Model space uses two units per cave pixel. Only
// individual facial inlays sample the original bestiary. All outer shapes,
// load-bearing limbs, segmented plates and cloth are constructed per cel.
public sealed class Dens {
 const int W=224,H=192, CX=112;
 const float TAU=2*PI, D=180/PI, K=1.45f;
 static readonly int[] OY={140,96,87};
 const string Ink="160e2d",Metal="f5b954",Sun="ffedac",Light="fffce2",Air="8ff9ff";
 static readonly Dictionary<string,C> colors = new();
 readonly Graphics g;
 readonly Bitmap atlas;
 readonly bool feral;
 readonly int direction;
 readonly int f;
 float u;
 Dens(Graphics graphics,Bitmap bestiary,int kind,int frame,int x,int y){
    g=graphics;atlas=bestiary;
    direction=frame>=192?-1:1;
    feral=direction<0?frame>=216:frame>=96;
    f=direction<0?38+(frame-192)%24:frame%96;
    var original=g.Save();
    g.SetClip(new Rectangle(x,y,W,H));g.TranslateTransform(x+CX,y+OY[kind]);g.ScaleTransform(K,K);
    if(kind==0)Ram();else if(kind==1)Bell();else Moth();
    g.Restore(original);
 }
 static C Col(string s) {
    if(!colors.TryGetValue(s,out C c)){
        c=C.FromArgb(255,C.FromArgb(Convert.ToInt32(s,16)));colors[s]=c;
    }
    return c;
 }
 static float Ease(float v){v=Clamp(v);return v*v*(3-2*v);}
 static float S(float a,float b,float v)=>Ease((v-a)/(b-a));
 static float Clamp(float x)=>Max(0,Min(x,1));
 static float Arc(float a,float b,float x)=>Sin(PI*Clamp((x-a)/(b-a)));
 static P V(float x,float y)=>new(x,y);
 static P Ray(float a)=>V(Cos(a),Sin(a));
 static PointF Pt(P p)=>new(p.X,p.Y);
 static P Rot(P p,float a)=>new(p.X*Cos(a)-p.Y*Sin(a),p.Y*Cos(a)+p.X*Sin(a));
 float Part(int a,int n){u=Clamp((f-a)/(float)(n-1));return u;}
 void Local(P pos,float rad,Action draw,float sx=1,float sy=1){
    var s=g.Save();g.TranslateTransform(pos.X,pos.Y);g.RotateTransform(rad*D);g.ScaleTransform(sx,sy);
    draw();g.Restore(s);
 }
 static GraphicsPath Path(P[] p){
    var path=new GraphicsPath();
    path.AddPolygon(Array.ConvertAll(p,Pt));return path;
 }
 void Finish(GraphicsPath path,string color,string bottom,string edge,float size){
    if(edge!=null && size>.01f){
        using var pen=new Pen(Col(edge),size*2){LineJoin=LineJoin.Round};
        g.DrawPath(pen,path);
    }
    if(color==null)return;
    if(bottom!=null) {
        var rect=path.GetBounds();rect.Inflate(.07f,.07f);
        using var paint=new LinearGradientBrush(rect,Col(color),Col(bottom),76f);
        g.FillPath(paint,path);
    }else{
        using var paint=new SolidBrush(Col(color));g.FillPath(paint,path);
    }
 }
 void Poly(string color,params P[] p){using var h=Path(p);Finish(h,color,null,null,0);}
 void Facet(string color,string dark,float w,params P[] p){using var h=Path(p);Finish(h,color,dark,Ink,w);}
 void Stroke(string color,float width,params P[] p){
    if(width<=.01f)return;
    using var pen=new Pen(Col(color),width){LineJoin=LineJoin.Round,StartCap=LineCap.Round,EndCap=LineCap.Round};
    g.DrawLines(pen,Array.ConvertAll(p,Pt));
 }
 void Orb(P p,float x,float y,string top,string bottom=null,float outline=0){
    using var h=new GraphicsPath();h.AddEllipse(p.X-x,p.Y-y,2*x,2*y);Finish(h,top,bottom,Ink,outline);
 }
 void Loop(P p,float x,float y,string c,float width,float start=0,float sweep=360){
    using var pen=new Pen(Col(c),width);
    g.DrawArc(pen,p.X-x,p.Y-y,x*2,y*2,start,sweep);
 }
 void Tube(P a,P b,float w,string bright,string shadow,float outline=1.15f) {
    Stroke(Ink,w+outline*2,a,b); Stroke(shadow,w,a,b); Stroke(bright,w*.57f,a-V(.32f,.51f),b-V(.32f,.51f));
 }
 void Spark(P p,float r,string c=Light){
    Poly(c,p+V(0,-r),p+V(.23f,.24f)*r,p+V(0,r),p-V(.21f,.11f)*r);
    Poly(c,p-V(.84f,0)*r,p-V(0,.25f)*r,p+V(.84f,0)*r,p+V(0,.22f)*r);
 }
 void Gem(P p,float x,float y,string top,string bottom,float k=.83f){
    P a=p-V(0,y),b=p+V(x,0),c=p+V(0,y),d=p-V(x,0),m=p+V(-x*.13f,-.24f*y);
    Facet(top,bottom,k,a,b,c,d);
    Poly(Light,a,m,d); Poly(top,a,b,m); Poly(bottom,m,b,c);
    Stroke(top,.65f,d,c);Stroke(Light,.64f,a,b);
 }
 // A native-pixel face inlay with an alpha mask.
 void Portrait(int x,int y,int w,int h,P p,float rx,float ry) {
    var state=g.Save();using var mask=new GraphicsPath();
    mask.AddEllipse(p.X-rx,p.Y-ry,rx*2,ry*2);g.SetClip(mask,CombineMode.Intersect);
    g.InterpolationMode=InterpolationMode.NearestNeighbor;
    g.DrawImage(atlas,new RectangleF(p.X-w*.5f,p.Y-h*.5f,w,h),new RectangleF(x,y,w,h),GraphicsUnit.Pixel);
    g.Restore(state);
 }
 // Four two-joint legs and cloven hooves. The heels kick up after
 // contact, not in unison with the head. Positive model X points aft.
 void Hoof(P hip,P toe,bool front,bool far,float rake){
    P knee=P.Lerp(hip,toe,.50f)+V((front?-1:1)*(3+Max(0,17-(toe.Y-hip.Y))*.38f),0);
    string dark=far?"1d1939":"282548",high=far?"4b4b7a":"7478aa";
    Tube(hip,knee,7.6f,high,dark);
    Tube(knee,toe,5.2f,far?"44466b":"596292",dark);
    Orb(knee,4.1f,3.7f,high,dark,.85f);
    Stroke(far?"766274":Metal,1.3f,toe+V(-2.6f,-3.6f),toe+V(3,-3));
    Local(toe,rake,()=>{
        Facet(high,dark,.93f,V(-3.3f,-2.5f),V(3.2f,-2.5f),V(4.4f,1),V(3.1f,3),V(-6,3),V(-5,0));
        Stroke(far?"666892":"cdbde8",.98f,V(-4.9f,1.7f),V(-2.9f,-.6f));
        Stroke(Ink,1,V(-1,2.6f),V(-.2f,.7f));
    });
 }
 void Curl(P p,bool back,float pitch,float heat){
    string light=feral?"ffde7b":back?"d8c597":"c3f8fb",mid=feral?"f97932":back?"967464":"63b2dc",baseC=feral?"962335":back?"675263":"404787";
    int count=feral&&!back?15:19;
    P previous=p;
    for(int i=0;i<count;i++){
        float r=i/18f,angle=1.64f-r*4.73f;
        P loc=back?V(-16*Sin(r*2.34f),-24*r):V(5+Cos(angle)*(10+3*r),-13+Sin(angle)*(10+2*r));
        P next=p+Rot(loc,pitch);
        if(!back&&i==0)next=p;
        if(i>0){
            P dr=P.Normalize(next-previous),across=V(-dr.Y,dr.X);
            float a=(1-r)*4.9f+1,b=a-.33f;
            if(i==count-1&&count==19)b=.14f;
            var one=previous-across*a;var two=next-across*b;
            var three=next+across*b;var four=previous+across*a;
            Facet(i%4==0?Sun:light,baseC,.36f,one,two,three,four);
            Poly(mid,previous+across*(a*.26f),next+across*(b*.26f),three,four);
            Stroke(i%4==0?Metal:light,.85f,one,two);
            if(i%3==0)Stroke(baseC,.82f,P.Lerp(one,four,.12f),P.Lerp(one,four,.95f));
        }
        previous=next;
    }
    if(feral&&!back){Gem(previous,2.2f,3.4f,"ffc654","ec482d");Spark(previous+V(0,-1.7f),1.4f+heat*2);}
 }
 // Positive model X points aft. Plant each hoof with a linear stance,
 // then fold the knee as the toe travels back over the rock. The phase
 // offsets form a diagonal gallop, or a slow backwards walk.
 P Gait(bool front,bool far,bool backing,float brace,out float raise){
    float v=((f-(backing?44:32))+(far?6:0)+(front?0:5))%12/12f;
    float contact=backing?.5f:1f/3;
    float swing=Clamp((v-contact)/(1-contact));
    float stride=backing?-60:96;
    float x=stride*(v-contact*.5f-Ease(swing));
    raise=Sin(PI*swing);
    return V((front?-15:19)+(far?7:-2)+(front?-3:3)*brace+x,
        17-(backing?7:13)*raise);
 }
 void Ram(){
    float phase=f*TAU/12,walk=0,scrape=0,hit=0,brace=0,daze=0,stomp=0,down=0,flare=0,run=0;
    if(f<12){Part(0,12);stomp=Arc(.12f,1,u);flare=1-u;}
    else if(f<32){Part(12,20);brace=S(.03f,.95f,u);scrape=Arc(.11f,.72f,u);flare=Arc(0,.7f,u);}
    else if(f<44){Part(32,12);walk=run=1;phase=(f-32)*TAU/12;brace=1;}
    else if(f<56){Part(44,12);walk=1;phase=-(f-44)*TAU/12;flare=.28f+.24f*Cos(phase);hit=.21f+.18f*Cos(phase);}
    else if(f<74){Part(56,18);hit=1-S(0,.33f,u);flare=Arc(.13f,.90f,u);stomp=S(.72f,.97f,u);}
    else if(f<88){Part(74,14);hit=1-S(0,.28f,u);daze=Arc(.02f,1,u);stomp=Arc(0,.36f,u);}
    else{Part(88,8);down=S(0,.75f,u);flare=Arc(0,.6f,u);daze=down;}
    float bounce=walk*(.4f+2.9f*Cos(2*phase-1.5f))-.43f*Sin(f*.51f);
    float lean=4*brace-6*run-2.4f*stomp+4.8f*hit;
    P rump=V(14+lean,-10+bounce+3*daze+6*down-2*hit);
    P neck=V(-10+lean,-12+bounce+5*brace+7*stomp+6*daze-6*flare+7*down);
    P head=neck+V(-15-4*run+4*hit,-3+2*brace+6*daze-5*flare);
    float nod=-.47f*brace-.21f*stomp+.30f*flare+.42f*hit-.40f*daze+.093f*Sin(phase)*run+.11f*Sin(f*1.6f)*daze;
    // Tail whips behind the high hip.
    P tuft=rump+V(30+5*run,-10-9*brace+5*Sin(.61f*f)+12*daze);
    Tube(rump+V(9,-3),tuft,2.8f,"8193ba","343359");
    Gem(tuft+V(3,-1),4,6,feral?"ffa23d":"9dd9ff",feral?"e33929":"384b7c");
    for(int j=0;j<2;j++){
        bool front=j%2==0,far=true;
        P hip=(front?neck:rump)+V(far?3:-1,4);
        float raise=0;
        float lift=front?5*hit:0;
        P at=walk>0 ? Gait(front,far,run==0,brace,out raise)
                     : V((front?-15:19)+7+(front?-1:1)*(3*brace+7*down),17-lift);
        if(walk>0)lift=0;
        Hoof(hip,at,front,far,(front?1:-1)*(.57f*raise+lift*.025f));
    }
    // Rigid overlapping haunch and shoulder with a layered, ragged pelt.
    Orb(rump,22,16,"8286c4","24234a",1.6f);
    Orb(neck,22,18,"616aa2","282348",1.4f);
    P torso=(neck+rump)*.5f;
    Local(torso,Atan2(rump.Y-neck.Y,rump.X-neck.X),()=>{
        Orb(V(0,0),29,16,"5a659b","302f57",0);
        for(int j=0;j<14;j++){
            float x=-26+j*4.1f,v=2*Sin(j*1.57f+.4f*f),drop=9+2*Cos(j*2.86f);
            Facet(j%3==1?"626da6":"505587","272446",.52f,V(x-3,4),V(x+3,0),V(x+6,11),V(x+3+v,drop+5),V(x,10));
            Stroke("8683b1",.79f,V(x+1,6),V(x+3,11));
        }
        for(int j=0;j<8;j++){
            float x=-11+j*5;
            Poly("7e8bc1",V(x,1),V(x+2,-5),V(x+3,-2));
        }
    });
    for(int j=0;j<6;j++){
        float x=-2+7*j;
        P root=P.Lerp(neck,rump,.22f+.14f*j)+V(x*.28f,-11+.29f*Abs(3-j));
        float h=13+10*Sin((j+.3f)*PI/6)+4*(feral?1:0);
        Local(root,-.27f+j*.19f-.36f*flare+.2f*run,()=>{
            var a=V(-6,1);var b=V(-5,-h*.62f);var tip=V(.5f,-h);var c=V(6,-h*.55f);var d=V(5,1);
            string high=feral?"ffcc60":"c2fcff",mid=feral?"ff7f2e":"66cdf6";
            Facet(mid,feral?"ac2539":"33457a",1,a,b,tip,c,d,V(0,4));Poly(high,a,b,tip,V(0,-.43f*h));
            Poly(Light,b,tip,V(-1,-h*.69f));Stroke(mid,1f,d,V(0,-.43f*h),tip);
            if(j%2==0)Spark(V(-1,-.73f*h),1.3f+scrape);
        });
    }
    for(int j=2;j<4;j++){
        bool front=j==2;
        float raise=0;
        float lift=front?12*scrape+9*flare+5*hit:0;
        P foot=walk>0 ? Gait(front,false,run==0,brace,out raise)
                       : V((front?-15:19)-2+(front?-1:1)*(3*brace+7*down),17-lift);
        if(walk>0)lift=0;
        P pivot=(front?neck:rump)+V(-1,8);
        Hoof(pivot,foot,front,false,(front?1:-1)*(.67f*raise+lift*.025f));
        Orb(pivot,5.5f,5.5f,"5a649c","303562");
        Poly("9899cc",pivot+V(-3,-1),pivot+V(0,-4),pivot+V(2,0),pivot+V(-1,-2));
    }
    // Heavy chain and mantle between the moving head and body.
    Orb(neck,12,15,"6e6596","201d3f",1.2f);
    for(int j=0;j<6;j++){
        P pin=neck+V(5+3*Sin(j*.57f),-9+j*4);
        Orb(pin,2.8f,2.6f,Sun,"aa5c39",.7f);Orb(pin,1.1f,1.1f,"703949");
    }
    Gem(neck+V(4,12),4,5,feral?"ff9f44":"76f6ff","72467a");
    Local(head,nod,()=>{
        Curl(V(-8,-9),true,-.10f,brace);
        Orb(V(0,0),19,17,"7177a8","24223c",1.6f);
        for(int j=0;j<5;j++){
            float x=7+j*2;
            Facet("62668c","363454",.57f,V(x,-11+j),V(x+8,-14+j*5),V(x+4,1+j*3),V(x-2,0));
        }
        Portrait(1817,493,32,29,V(-4,3),15.4f,13.25f);
        Poly("525480",V(-14,-8),V(-11,-14),V(0,-15),V(-3,-8),V(-9,-5));
        Poly("7b80a6",V(-11,-11),V(-3,-14),V(-9,-7));
        for(int j=0;j<2;j++){
            P eye=V(-13+j*13,-1.6f);
            Orb(eye,3.1f,4.1f,"362033",Ink);
            if(daze>.5f||down>.5f){Stroke(Sun,1,eye-V(2,0),eye+V(2,0));continue;}
            Orb(eye,2.1f,3.1f,feral?"ff622a":"ffa939","74213d");
            Orb(eye-V(.7f,.3f),.65f,2.5f,Ink);
            Orb(eye-V(1,1),.85f,.88f,Light);
            Stroke(Ink,1.8f,eye+V(-3,-1.6f),eye+V(3,-3.5f-1.5f*brace));
        }
        Orb(V(-9.8f,7),12,7.3f,"ebcdab","774452",1);
        Portrait(1821,509,23,14,V(-9.8f,7),11,6);
        for(int j=0;j<2;j++)Orb(V(-15+j*7.4f,6),1.4f,1.8f,"643544");
        if(feral)Gem(V(3,-8),3,5,"ffc750","f23925");
        Curl(V(6,-10),false,-.11f*brace,brace);
        Gem(V(9,-10),3.6f,5,feral?"ff9b25":"6dd4f6",feral?"b12238":"323f7d");
    });
 }
 void Bell(){
    float tick=f*.26f,dive=0,fling=0,breathe=0,drift=0,pull=0,settle=0,down=0;
    if(f<12){Part(0,12);dive=1-S(.0f,.76f,u);fling=Arc(.13f,.88f,u);}
    else if(f<36){Part(12,24);dive=S(.0f,.83f,u);pull=Arc(.0f,.93f,u);fling=S(.80f,1,u);}
    else if(f<76){Part(36,40);dive=1-S(0,.27f,u);fling=1-S(.05f,.55f,u);drift=Arc(.02f,.92f,u);breathe=Sin(TAU*2*u)*Arc(.03f,.92f,u);pull=S(.74f,1,u);}
    else if(f<88){Part(76,12);pull=1-S(.0f,.37f,u);settle=Arc(.0f,1,u);fling=.67f*Arc(.0f,.56f,u);}
    else{Part(88,8);down=S(.0f,1,u);settle=1;pull=down;}
    string pale=feral?"ffdfa0":"ccf9ff",aqua=feral?"ffae51":"65e3fb",span=feral?"e67852":"4d8ad5";
    string dark="352057",silk=feral?"ec89d4":"cd8aff";
    float y=-1+3*Sin(tick)-4*pull+6*dive-10*fling+3*breathe-2*drift;
    // The crown faces into the current. Delayed tentacle drag trails
    // behind even as the bell relaxes for its second propulsion stroke.
    float thrust=feral ? drift*(.82f+.27f*Sin(TAU*2*u-.6f)) : 0;
    float lean=.26f*thrust;
    y-=2.8f*thrust;
    float crown=26+7*dive-10*fling-4*breathe-17*down;
    float radius=37-8*dive+15*fling+4*breathe+4*settle+6*down;
    // Tentacles radiate from nine different attachment points, then
    // sweep outwards in a delayed wave which reaches each hanging jewel.
    Local(V(0,y+down*6),lean,()=>{
        for(int j=0;j<9;j++){
            float v=(j-4)/4f,side=j<4?-1:1;
            P prev=V(v*(radius-6),2-3*Abs(v));
            int n=j==4?9:8;
            float stem=4.1f*(1-.25f*Abs(v));
            for(int i=0;i<n;i++){
                float time=tick-i*.45f+j*1.5f;
                float curl=.43f*Sin(time)+.19f*Sin(j*4.2f+i*.76f);
                float force=v*(.37f+1.46f*fling-.91f*pull+.25f*drift);
                if(j==4)force=.5f*Sin(tick)*fling;
                float angle=curl+force+.115f*i*v*settle+down*side*1.5f-thrust*(.24f+.052f*i);
                P edge=prev+V(Sin(angle),Cos(angle))*stem;
                float w=(j%2==0?3.1f:1.58f)-i*.096f;
                Tube(prev,edge,w,j%2==0?silk:aqua,"563184",.62f);
                if(i%2==0&&j%2==0){
                    P fin=edge+V(3.45f*side,1.6f);
                    Poly("cb86ee",prev,fin,edge+V(0,2.6f));Stroke(pale,.6f,prev,fin);
                }
                prev=edge;
            }
            Gem(prev+V(0,1.9f),1.9f+fling*.6f,3.5f,aqua,span,.71f);
        }
        Orb(V(0,.92f),radius-2,11,"57348d","20143a",1.75f);
        for(int sign=-1;sign<=1;sign+=2){
            float reach=radius*.85f;
            P at=V(sign*reach,-2);
            for(int j=0;j<5;j++){
                float a=.7f+.64f*fling-.8f*pull+.24f*Sin(tick+j*.72f);
                P b=at+V(sign*Sin(a),Cos(a))*4;
                Tube(at,b,1.72f,pale,span,.55f);
                at=b;
            }
            Gem(at,2.8f,4.5f,pale,span);
            Spark(at,1.9f);
        }
        P head=V(0,5+.96f*Sin(tick+1)-4*dive+3*fling);
        Orb(head,14,12,"773d94","341941",1.14f);
        Portrait(431,490,33,24,head,14,10);
        for(int side=-1;side<=1;side+=2){
            P eye=head+V(5.3f*side,0);
            Orb(eye,3.6f,4.4f,"472051");
            if(pull>.83f||down>.32f)Stroke(pale,1.4f,eye-V(2,0),eye+V(2,.4f));
            else{
                Orb(eye,2.5f,3.6f,"ff6fcf","993684");
                Orb(eye-V(.5f,.8f),1.15f,1.6f,Light);
            }
            Orb(head+V(9.2f*side,3),1.8f,.84f,"c952a4");
        }
        if(fling>.41f)Orb(head+V(0,4),1.9f,2.6f,Ink,aqua,.61f);
        else Stroke("ffaddd",1.18f,head+V(-1.8f,2),head+V(0,3.4f),head+V(2,2));
        Gem(head+V(0,12),3.25f,5.2f,Sun,"d84b71");
        // Each radial rib opens on its own. The skirt has a second row
        // of scallops and a lip which passes in front of the face.
        P cap(float a,float s){
            float ridge=Sin(a*4+tick)*1.32f*s;
            return V(Sin(a)*radius*s,-crown*Cos(s*PI*.5f)-4+ridge+5*(1-Cos(a))*s*s);
        }
        for(int i=0;i<12;i++){
            int n=(i%2==0?i/2:11-i/2);
            float a=-PI*.5f+n*PI/12,b=a+PI/12,m=(a+b)*.5f;
            List<P> hull=new();
            for(int q=0;q<=7;q++)hull.Add(cap(a,q/7f));
            P middle=cap(m,1),offset=V(0,4.6f+Sin(6*m+tick*1.42f));
            hull.Add(middle+offset);for(int q=7;q>0;q--)hull.Add(cap(b,q/7f));
            string top=n%2==0?"edbbff":"d998fb";
            Facet(top,n%2==0?"7d42bf":"632e9a",.61f,hull.ToArray());
            for(int q=1;q<7;q++){
                P v=cap(m,(q+.5f)/7);
                Stroke("bd79ec",1.03f,cap(a,q/7f),cap(a,(q+1)/7f));
                if(q%3==1&&Abs(m)<1.27f)Orb(v,.77f,.8f,"ffdeff");
            }
            P v0=cap(a,1),v1=cap(b,1);
            P joint=middle+offset*.78f;
            Stroke(aqua,1.17f,v0,joint,v1);
            if(n%2==0)Gem(cap(m,.83f),1.5f+1.1f*Cos(m),3.3f,pale,span,.49f);
        }
        for(int side=-1;side<=1;side+=2){
            var line=new List<P>();
            for(int j=0;j<=9;j++)line.Add(cap(j*.165f*side,.63f+.055f*Cos(j*.65f)));
            Stroke(dark,2.9f,line.ToArray());Stroke(feral?Metal:aqua,1.43f,line.ToArray());
            for(int j=1;j<=8;j+=3)Orb(line[j],1.22f,1.22f,Light,aqua);
            var root=cap(side*1.44f,.93f);
            Gem(root,3.5f,5.2f,pale,span);
        }
        P moon=V(0,-crown-5);
        Orb(moon,9.4f,9.4f,"653d9d",dark,1.28f);
        Orb(moon,8.75f,8.75f,pale,aqua);
        Orb(moon+V(2.65f,-2),6.64f,6.64f,"674492","483371");
        Spark(moon+V(2,-2),3.13f+fling);
        Gem(moon+V(0,10),2.66f,4.1f,pale,span);
    });
 }
 // The wing plane turns about the shoulder. Its painted ellipse and
 // veins foreshorten along the transverse axis while the plates behind
 // it fold at a different rate. Hour and minute dials turn in opposition.
 void Wing(int side,bool aft,float bank,float dip,float phase,float spark,float shed){
    string baseC=side>0?"651f47":"25285d",mid=side>0?"cd4a52":"5069c4",lit=side>0?"ffb382":"90defa",shine=side>0?"ffdf9c":"d7faff";
    float span=Cos(bank);
    Local(V(side*(6+14*shed),aft?3:0),side*(dip+1.2f*shed),()=>{
        if(aft) {
            P tail=V(29+8*Sin(phase),41+4*Cos(phase));
            Facet(mid,baseC,1.38f,V(0,0),V(21,-8),V(43,1),V(46,11),V(40,19),V(29,23),V(24,31),V(15,34),V(8,24));
            Poly(lit,V(8,6),V(35,3),V(40,5),V(27,11));
            Facet(mid,baseC,1,V(14,21),V(29,12),V(23,26),tail,V(20,32));
            Stroke(lit,1.16f,V(5,1),V(21,18),V(19,25),tail);
            Gem(tail,2.7f,3.8f,shine,mid);
            for(int i=0;i<5;i++){
                P q=V(16+i*5,17+2*Sin(i*1.2f));
                Orb(q,2,2.6f,Light,i%2==0?mid:Metal,.73f);
            }
        }else{
            Facet(lit,baseC,1.5f,V(0,.5f),V(6,-17),V(19,-34),V(33,-42),V(48,-42),V(57,-35),V(51,-13),V(46,-8),V(48,-2),V(36,5),V(15,6));
            Poly(mid,V(0,0),V(16,-18),V(48,-39),V(53,-33),V(48,-15),V(38,-7),V(30,1));
            Poly(lit,V(2,-4),V(13,-22),V(29,-35),V(42,-38),V(35,-29));
            Poly(shine,V(9,-16),V(21,-32),V(41,-39),V(32,-36));
            for(int i=0;i<4;i++) {
                P start=V(7+i*5,-1-i*1.7f);
                P edge=V(38+i*4,2-i*12);
                Stroke(baseC,1.78f,start,edge);
                Stroke(lit,.73f,start,edge+V(-2,0));
                Gem(edge+V(-2,-1.6f),1.38f,2.33f,shine,mid,.41f);
            }
            for(int i=0;i<5;i++){
                P sp=V(12+i*8,-13-4*i);
                Spark(sp,1+(.43f+spark)*Abs(Sin(i+phase)),shine);
            }
            // Burnished escapement nested in a blue or red vitreous scale.
            P center=V(32,-21);
            float radius=feral?12.5f:11f;
            for(int i=0;i<12;i++){
                float a=i*TAU/12+phase*.19f;
                P outwards=Ray(a);
                Gem(center+outwards*(radius+.54f),2.1f,2.4f,Metal,"824232",.6f);
            }
            Orb(center,radius,radius,Sun,"9e5139",1.4f);
            Orb(center,radius-1.75f,radius-1.75f,baseC,mid,1.36f);
            for(int i=0;i<12;i++){
                P at=Ray(i*TAU/12);
                Stroke(shine,i%3==0?1.35f:.75f,center+at*(radius-3.1f),center+at*(radius-(i%3==0?5.1f:4.1f)));
            }
            float angle=phase*side*(side<0?.73f:1.31f)-PI*.5f;
            Stroke(shine,1.4f,center+Ray(angle)*(radius-3),center,center+Ray(angle*.35f)*5.1f);
            Orb(center,1.65f,1.65f,Light,Metal,.56f);
            Loop(center,radius-4,radius-4,shine,.86f,199,63);
            Gem(V(52,-33),2.33f,3.45f,shine,baseC);
            if(feral){
                Facet(Sun,mid,.85f,V(7,-14),V(14,-34),V(31,-46),V(25,-37),V(17,-32));
                Stroke(Light,.9f,V(9,-17),V(16,-33),V(27,-41));
            }
        }
    },side*span,1);
 }
 void Moth(){
    float b=f*.46f,angle=f*.29f,fold=0,burst=0,fall=0,flutter=0,wind=0,down=0;
    if(f<12){Part(0,12);fold=1-S(0,.69f,u);flutter=Arc(.23f,1,u);}
    else if(f<38){
        Part(12,26);wind=S(0,.72f,u);fold=S(.08f,.82f,u)*(1-S(.78f,1,u));burst=S(.82f,1,u);
        angle+=u*u*7;
    }else if(f<62){Part(38,24);burst=1-S(0,.28f,u);flutter=Arc(.09f,1,u);angle+=7;}
    else if(f<84){Part(62,22);burst=1-S(0,.21f,u);fall=Arc(.01f,1,u);flutter=S(.65f,1,u);}
    else{Part(84,12);down=S(.01f,1,u);fall=1;fold=down*.74f;}
    // Turn the body while keeping the blue dial on the left and the
    // red one on the right. The antennae and clock hands keep their IDs.
    float travel=flutter*(1-fall)*(1-burst)*direction;
    if(direction<0)b+=.12f;
    float tilt=.093f*Sin(b)+.22f*travel+.36f*down;
    P center=V(1.84f*Sin(.65f*b),2*Sin(b)+3.7f*wind-6*burst+4*fall);
    Local(center,tilt,()=>{
        for(int pass=0;pass<2;pass++){
            bool aft=pass==0;
            for(int side=-1;side<=1;side+=2){
                float lag=b+(aft?-.89f:0)+side*(.18f+.51f*travel);
                float flaps=.35f*(1+Sin(lag))*(1-fold)*(1-burst)*(1-fall);
                float bank=.14f+flaps+.94f*fold+.15f*fall+.17f*side*travel;
                float dip=.15f*Sin(lag*1.13f)+.19f*flaps+(aft?.19f:-.28f)*fold+.54f*fall+(aft?.04f:-.05f)*burst;
                if(aft)dip-=.42f*fall+.33f*burst;
                Wing(side,aft,bank,dip,angle,wind,down*.44f);
            }
        }
        // Six pivoting gold plates wave from the base of the abdomen.
        P at=V(0,7);
        for(int j=0;j<6;j++){
            float a=.3f*Sin(b-.44f*j)+.14f*fall*j-.34f*wind-.33f*travel;
            float r=6.9f-j*.66f;
            P tip=at+V(Sin(a),Cos(a))*4.5f;
            Orb(tip,r,r*.86f,"805184","261335",1.04f);
            Stroke(j%2==0?Sun:Metal,1.25f,tip+V(-r,.2f),tip+V(0,r*.42f),tip+V(r,.2f));
            at=tip;
        }
        Gem(at+V(0,3),2.5f,4.5f,feral?Air:Sun,"9643b9");
        for(int side=-1;side<=1;side+=2){
            P shoulder=V(side*6,1);
            P elbow=V(side*(12+5*burst),5+2.4f*Sin(b));
            P finger=V(side*(11-4*wind+14*burst),13-7*wind+3*fall);
            Tube(shoulder,elbow,2.7f,Metal,"79403e");
            Tube(elbow,finger,2.4f,Sun,"855537");
            Gem(finger,1.75f,2.55f,side>0?"ff8853":"7eeaff","72367d");
        }
        Orb(V(0,2),8.4f,12.5f,"ffb454","942c48",1.47f);
        Gem(V(0,4),5.8f,8.4f,feral?"adfaff":"ffdf7e","ae3f81",1.1f);
        Spark(V(0,3),1.73f+3*burst);
        P head=V(0,-10+3*fall-1.6f*wind);
        Local(head,-tilt*.68f,()=>{
            for(int side=-1;side<=1;side+=2){
                P start=V(side*4,-5),bend=V(side*8,-19),end=V(side*(18+3*Sin(b)-7*fold),-26+6*fall);
                Stroke(Ink,3.3f,start,bend,end);Stroke(Sun,1.55f,start,bend,end);
                Gem(end,2.2f,3.9f,side>0?"ffa562":"6bdafa","5c407d");
            }
            Orb(V(0,0),10,10,"ffbd5e","98375c",1.47f);
            Portrait(950,1045,19,18,V(0,0),9.3f,8.3f);
            for(int side=-1;side<=1;side+=2){
                P eye=V(4.7f*side,0);
                Orb(eye,3.4f,4.1f,Ink);
                if(fall>.46f){Stroke(Metal,1.33f,eye-V(2,0),eye+V(2,.5f));continue;}
                Orb(eye,2.27f,3.12f,side>0?"ffa36a":"5cf4fe",side>0?"a32248":"554ce0");
                Orb(eye-V(.8f,1.3f),1.1f,1.25f,Light);
            }
            Facet(Sun,"b14b29",.85f,V(-8,-6),V(-11,-14),V(-4,-11),V(.1f,-16),V(4,-11),V(11,-14),V(8,-6),V(0,-4));
            Gem(V(0,-9),3.4f,4.62f,feral?Air:"ffd094","af386e");
        });
    });
 }
 public static void Bake(bool study,string dir) {
    using var art=new Bitmap("game/field/images/creatures.png");
    int[] set={0,14,26,33,37,48,63,76,99,126,134,147,157,165,176,190};
    string[] keys={"ram","bell","moth"};
    if (study) {
        int[,] poses={{11,19,30,36,160,176},{11,25,35,44,148,175},{11,31,38,52,167,177}};
        using var reel=new Bitmap(W*6,H*3,PixelFormat.Format32bppArgb);
        using (var ctx=Graphics.FromImage(reel)) {
            ctx.Clear(Col("171331"));
            ctx.SmoothingMode=SmoothingMode.AntiAlias;ctx.PixelOffsetMode=PixelOffsetMode.Half;
            for(int j=0;j<3;j++)for(int i=0;i<6;i++)new Dens(ctx,art,j,poses[j,i],i*W,j*H);
        }
        reel.Save(System.IO.Path.Combine(dir,"den_poses.png"),ImageFormat.Png);
    }
    for(int k=0;k<3;k++) {
        int nx=study?4:12,ny=study?4:(k==2?20:16);
        using var image=new Bitmap(W*nx,H*ny,PixelFormat.Format32bppArgb);
        using(var ctx=Graphics.FromImage(image)){
            ctx.SmoothingMode=SmoothingMode.AntiAlias;ctx.PixelOffsetMode=PixelOffsetMode.Half;
            if(study)ctx.Clear(Col("171331"));
            for(int i=0;i<nx*ny;i++)new Dens(ctx,art,k,study?set[i]:i,(i%nx)*W,(i/nx)*H);
        }
        if(!study) {
           int l=W,r=W,t=H,b=H;
           for(int j=0;j<image.Height;j++)for(int i=0;i<image.Width;i++){
             if(image.GetPixel(i,j).A==0)continue;
             l=Math.Min(l,i%W);r=Math.Min(r,W-1-i%W);t=Math.Min(t,j%H);b=Math.Min(b,H-1-j%H);
           }
           Console.WriteLine($"{keys[k]} margin L{l} R{r} T{t} B{b}");
           if (Math.Min(Math.Min(l,r),Math.Min(t,b))<3)
               throw new InvalidDataException("Silhouette too close to frame edge for "+keys[k]);
        }
        string file=System.IO.Path.Combine(dir,"den_"+keys[k]+(study?"_study":"")+".png");
        image.Save(file,ImageFormat.Png);
        Console.WriteLine(file);
    }
 }
}
