package pk.ranaracing.pakistan;

import android.app.Activity;
import android.os.Bundle;
import android.view.*;
import android.graphics.*;
import android.content.Context;

public class MainActivity extends Activity {
    @Override public void onCreate(Bundle b) { super.onCreate(b); getWindow().getDecorView().setSystemUiVisibility(5894|1024|512); setContentView(new DriveView(this)); }
    static class DriveView extends View {
        Paint p=new Paint(3); long last=System.currentTimeMillis(), started=System.currentTimeMillis(); float speed=0, lane=0, distance=0; boolean left=false,right=false,gas=false,brake=false; int sky=Color.rgb(135,206,235);
        DriveView(Context c){super(c);}
        void paint(Canvas c,int color){p.setColor(color);p.setStyle(Paint.Style.FILL);}
        @Override protected void onDraw(Canvas c){
            float w=getWidth(),h=getHeight(); long now=System.currentTimeMillis();
            if(now-started<2200){
                c.drawColor(Color.rgb(8,28,20));
                paint(c,Color.WHITE);p.setTextAlign(Paint.Align.CENTER);p.setTypeface(Typeface.create("sans-serif-black",Typeface.BOLD));p.setTextSize(Math.max(30,w*.055f));
                c.drawText("RANA JAMEEL",w/2,h/2,p);p.setTextAlign(Paint.Align.LEFT);
                postInvalidateDelayed(30);return;
            }
            float dt=Math.min(.05f,(now-last)/1000f);last=now;
            speed += (gas?42:0)*dt-(brake?100:18)*dt; speed=Math.max(0,Math.min(160,speed)); lane += ((right?2.2f:0)-(left?2.2f:0))*dt; lane=Math.max(-1,Math.min(1,lane)); distance+=speed*dt/3600f;
            c.drawColor(sky); paint(c,Color.rgb(65,145,65)); c.drawRect(0,h*.48f,w,h,p);
            Path road=new Path(); road.moveTo(w*.43f,h*.42f);road.lineTo(w*.57f,h*.42f);road.lineTo(w*.92f,h);road.lineTo(w*.08f,h);road.close();paint(c,Color.rgb(65,65,68));c.drawPath(road,p);
            paint(c,Color.WHITE); c.drawLine(w*.43f,h*.42f,w*.08f,h,p);c.drawLine(w*.57f,h*.42f,w*.92f,h,p);
            for(int i=0;i<7;i++){float z=((i/7f)+(distance*3)%1);float y=h*.43f+z*z*h*.62f;float x=w*.5f;float ww=2+z*8;paint(c,Color.WHITE);c.drawRect(x-ww,y,x+ww,y+z*24,p);}
            for(int i=0;i<5;i++){float y=h*.48f+i*h*.11f;float bh=h*.10f+i*h*.025f;paint(c,i%2==0?Color.rgb(210,190,160):Color.rgb(180,175,160));c.drawRect(0,y-bh,w*.12f,y,p);c.drawRect(w*.88f,y-bh,w,y,p);}
            float cx=w*.5f+lane*w*.16f, cy=h*.78f;paint(c,Color.rgb(20,110,220));c.drawRoundRect(cx-w*.055f,cy-h*.13f,cx+w*.055f,cy+h*.04f,18,18,p);paint(c,Color.CYAN);c.drawRoundRect(cx-w*.04f,cy-h*.11f,cx+w*.04f,cy-h*.025f,10,10,p);
            paint(c,Color.rgb(0,100,0));c.drawRect(cx-2,cy-h*.19f,cx+2,cy-h*.13f,p);c.drawRect(cx+2,cy-h*.19f,cx+w*.035f,cy-h*.165f,p);paint(c,Color.WHITE);c.drawCircle(cx+w*.023f,cy-h*.177f,3,p);
            paint(c,Color.WHITE);p.setTypeface(Typeface.create("sans-serif",Typeface.BOLD));p.setTextSize(16);p.setTextAlign(Paint.Align.RIGHT);c.drawText("RANA JAMEEL",w-20,28,p);p.setTextAlign(Paint.Align.LEFT);p.setTextSize(18);c.drawText("SPEED "+(int)speed+" km/h   DISTANCE "+String.format("%.2f",distance)+" km",24,54,p);
            drawButton(c,w*.08f,h*.82f,w*.22f,h*.96f,"LEFT");drawButton(c,w*.24f,h*.82f,w*.38f,h*.96f,"RIGHT");drawButton(c,w*.72f,h*.82f,w*.86f,h*.96f,"BRAKE");drawButton(c,w*.88f,h*.82f,w*.98f,h*.96f,"GO");
            postInvalidateDelayed(30);
        }
        void drawButton(Canvas c,float l,float t,float r,float b,String s){paint(c,Color.argb(170,0,70,35));c.drawRoundRect(l,t,r,b,16,16,p);paint(c,Color.WHITE);p.setTextSize(18);p.setTextAlign(Paint.Align.CENTER);c.drawText(s,(l+r)/2,(t+b)/2+6,p);p.setTextAlign(Paint.Align.LEFT);}
        @Override public boolean onTouchEvent(android.view.MotionEvent e){float x=e.getX()/getWidth(),y=e.getY()/getHeight();boolean down=e.getAction()!=MotionEvent.ACTION_UP&&e.getAction()!=MotionEvent.ACTION_CANCEL;left=down&&y>.78f&&x<.23f;right=down&&y>.78f&&x>=.23f&&x<.4f;brake=down&&y>.78f&&x>=.7f&&x<.87f;gas=down&&y>.78f&&x>=.87f;return true;}
    }
}