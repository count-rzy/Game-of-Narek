"""Draw original screen prints for the workshop. Pillow and the bundled OFL font."""
from pathlib import Path
import calendar
import random

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]/"project"
atlas = Image.new("RGB", (1024,1024), "#373d3c")
draw = ImageDraw.Draw(atlas)
rng = random.Random(81)
cream, gold, red, teal, ink = "#f1e1bf", "#efae46", "#ce553a", "#426168", "#1c3037"

def type_at(x,y,text,px,color,anchor="mm"):
    font = ImageFont.truetype(str(ROOT/"ui/fonts/BarlowCondensed_700Bold.ttf"),px)
    draw.text((x,y), text, fill=color, font=font, anchor=anchor)

def mountain(x,y,w,h,night=False):
    sky, sun, ridge = ("#85aec1",cream,"#597989") if night else ("#d88550",gold,"#8e4f41")
    draw.rectangle((x,y,x+w,y+h),sky)
    def points(xy):
        return [(x+a*w/320,y+b*h/180) for a,b in xy]
    draw.ellipse(points([(173,15),(255,97)]),sun)
    draw.polygon(points([(0,50),(24,55),(72,16),(98,52),(123,39),(174,90),
                         (222,62),(248,75),(290,44),(320,57),(320,180),(0,180)]),ridge)
    draw.polygon(points([(34,46),(72,16),(98,52),(71,32),(60,36),(65,28)]),cream)
    draw.polygon(points([(0,66),(62,96),(170,111),(280,81),(320,52),(320,180),(0,180)]),ink)
    draw.polygon(points([(0,143),(320,101),(320,162),(0,177)]),"#52656a")
    for i in range(16):
        a = rng.randint(6,312)
        b = 103-abs(a-155)*.18
        draw.polygon(points([(a-5,b),(a,b-rng.randint(12,34)),(a+5,b)]),ink)
    draw.line(points([(30,166),(290,149)]),cream,2)

def coupe(x,y,k,body):
    # Side elevation of Narek's fastback, including the rear haunch and diffuser.
    def points(xy):
        return [(x+a*k,y+b*k) for a,b in xy]
    draw.polygon(points([(1,33),(4,16),(37,10),(63,-3),(110,-4),(145,12),(195,17),
                         (214,25),(216,43),(203,48),(18,48),(3,43)]),body)
    draw.polygon(points([(45,12),(67,0),(106,0),(138,12),(101,13)]),ink)
    draw.line(points([(83,0),(80,13)]),body,max(1,int(k*4)))
    draw.polygon(points([(0,18),(35,20),(29,25),(0,24)]),ink)
    draw.polygon(points([(188,23),(211,26),(212,30),(194,29)]),cream)
    draw.line(points([(66,36),(147,31),(129,42),(65,42)]),ink,max(1,int(k*3)))
    for hub in [42,172]:
        for r,col in [(21,ink),(14,cream),(10,teal),(4,gold)]:
            draw.ellipse(points([(hub-r,42-r),(hub+r,42+r)]),col)

# Old enamel fascia. The two mountain ridges converge on the name.
draw.rectangle((0,0,1023,351),ink)
draw.rectangle((12,12,1011,339),outline="#aa9569",width=4)
for sign in [-1,1]:
    def edge(x): return 512+sign*x
    for i,c in enumerate([red,"#db7945",gold]):
        y=134+i*32
        draw.polygon([(edge(498),y),(edge(310),y),(edge(277),y+24),(edge(498),y+24)],c)
    draw.line([(edge(335),269),(edge(231),269)],gold,3)
draw.polygon([(365,80),(463,53),(478,58),(530,22),(611,66),(629,61),(682,80)],"#ba9a62")
draw.polygon([(454,80),(529,29),(576,62),(530,45),(504,76)],cream)
type_at(513,152,"N A R E K",155,cream)
type_at(514,261,"M O T O R   W O R K S",49,gold)
type_at(512,310,"KX-81     /     ALPINE DIVISION",20,"#b7c1ac")
for i in range(9200):
    x,y=rng.randrange(1024),rng.randrange(352)
    draw.line((x,y,min(x+rng.randrange(1,6),1023),y),rng.choice([ink,ink,teal,"#937e59"]))
# Two track prints with a handwritten-style date strip.
for i,(caption,body) in enumerate([("PASS   /   16.08",red),("FIRST SNOW   /   09.12",gold)]):
    x=320*i
    draw.rectangle((x,360,x+311,583),cream)
    mountain(x+9,369,293,173,i==1)
    coupe(x+57,457,.91,body)
    type_at(x+155,558,caption,24,ink)
# January calendar, with the first weekend marked for a drive.
draw.rectangle((0,592,303,1023),cream)
mountain(6,598,291,152,True)
coupe(66,667,.85,red)
type_at(150,770,"JANUARY     2027",36,red)
for i,week in enumerate(calendar.monthcalendar(2027,1)):
    for j,day in enumerate(week):
        if not day: continue
        x,y=30+40*j,819+40*i
        type_at(x,y,str(day),27,ink if j<5 else red)
        if day==2: draw.ellipse((x-17,y-15,x+18,y+18),outline=red,width=3)
# Fictional pressed plates, no real country insignia.
for i,(text,bg,fg) in enumerate([("NRK  081",gold,ink),("KX  482",cream,teal)]):
    x,y=648,360+116*i
    draw.rectangle((x,y,x+375,y+107),bg)
    draw.rounded_rectangle((x+6,y+5,x+368,y+101),10,outline=fg,width=4)
    type_at(x+186,y+47,text,92,fg)
    for dx in (20,352):draw.ellipse((x+dx-5,y+48,x+dx+5,y+58),ink)
# A pair of original rally prints mounted near the two work areas.
for i in range(2):
    x=320+i*356
    draw.rectangle((x,592,x+347,1023),cream)
    draw.rectangle((x+10,602,x+337,1013),teal if i else ink)
    type_at(x+172,649,["ALPINE  81","WINTER  RUN"][i],60,cream)
    mountain(x+11,693,325,215,i==1)
    coupe(x+33,779,1.23,red if i else gold)
    type_at(x+174,943,"N A R E K   /   K X - 8 1",31,cream)
    type_at(x+173,984,["SUMMIT   SERIES","SNOW   SESSION"][i],24,gold)
atlas.save(ROOT/"art/garage/workshop_prints.png")
