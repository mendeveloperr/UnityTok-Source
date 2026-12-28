using System;
using System.IO;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
public static class UnityTokArt {
 static PointF P(double x,double y){return new PointF((float)x,(float)y);}
 static Color C(string s){return ColorTranslator.FromHtml("#"+s);}
 static GraphicsPath Face(int n){
  var path=new GraphicsPath();
  path.AddPolygon(new PointF[]{P(484,164),P(484,293),P(367,367),P(512,457),P(657,367),P(540,293),P(540,164),P(815,333),P(512,519),P(209,333)});
  using(var a=new Matrix()){a.RotateAt(120*n,P(512,512));path.Transform(a);}
  return path;
 }
 static void Draw(Graphics g,string id){
  g.SmoothingMode=SmoothingMode.AntiAlias;g.PixelOffsetMode=PixelOffsetMode.HighQuality;
  string[] faces={"FFFFFF","8F949E","C6CAD1"};
  g.Clear(C("090A0C"));
  if(id=="expressive"){
    g.Clear(C("D8F7DD"));
    PointF[] petals=new PointF[400];
    for(int i=0;i<400;i++){double a=i*Math.PI/200;double r=434+27*Math.Cos(10*a);petals[i]=P(512+r*Math.Cos(a),512+r*Math.Sin(a));}
    using(var b=new SolidBrush(C("A3E5BF")))g.FillPolygon(b,petals);
    faces=new[]{"006B53","003B33","00816B"};
  }else if(id=="nothing"){
    g.Clear(C("161618"));
    using(var b=new SolidBrush(C("EE2433")))g.FillEllipse(b,778,107,117,117);
  }
  for(int n=0;n<3;n++)using(var p=Face(n))using(var b=new SolidBrush(C(faces[n]))){
    if(id=="nothing"){
      for(int y=152;y<900;y+=24)for(int x=200;x<850;x+=24)if(p.IsVisible(x,y))g.FillEllipse(b,x-10,y-10,20,20);
    }else g.FillPath(b,p);
  }

 }
 public static void Render(string root){
  Directory.CreateDirectory(root);
  foreach(string id in new[]{"black","expressive","nothing"})
  using(var img=new Bitmap(2048,2048,PixelFormat.Format24bppRgb)){
    using(var g=Graphics.FromImage(img)){g.ScaleTransform(2,2);Draw(g,id);}
    foreach(int w in new[]{120,180,152,167,1024})
    using(var outp=new Bitmap(w,w,PixelFormat.Format24bppRgb)){
     using(var g=Graphics.FromImage(outp)){
       g.CompositingQuality=CompositingQuality.HighQuality;
       g.InterpolationMode=InterpolationMode.HighQualityBicubic;g.PixelOffsetMode=PixelOffsetMode.HighQuality;
       using(var attr=new ImageAttributes()){attr.SetWrapMode(WrapMode.TileFlipXY);g.DrawImage(img,new Rectangle(0,0,w,w),0,0,2048,2048,GraphicsUnit.Pixel,attr);}
     }
     outp.Save(Path.Combine(root,id+"-"+w+".png"),ImageFormat.Png);
    }
  }
 }
}
