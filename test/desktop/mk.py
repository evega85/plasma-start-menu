"""Makes a throwaway Plasma setup for run.sh: mk.py <work folder> <package> <name> <panel location> <form factor> <1 = demo pins, wheel = the same, wheel-long = more pins than fit>"""
import sys,os,shutil,json
S,SRC,name,loc,ff,pins=sys.argv[1:7]
T=f'{S}/t-{name}';shutil.rmtree(T,ignore_errors=True)
for d in ('data/plasma/plasmoids','config','cache','state'): os.makedirs(f'{T}/{d}')
for f in ('kdeglobals',): shutil.copy(os.path.expanduser('~/.config/'+f),T+'/config/')
shutil.copytree(os.path.expanduser('~/.config/kdedefaults'),T+'/config/kdedefaults')
P=T+'/data/plasma/plasmoids/io.github.evega85.startfolders';shutil.copytree(SRC,P)
A=lambda *n:[x+'.desktop' for x in n]
demo=[{"name":"Office","apps":A('org.kde.kate','org.kde.okular','org.kde.kcalc')},{"name":"System","apps":A('org.kde.plasma-systemmonitor','org.kde.partitionmanager','org.kde.ksystemlog','org.kde.konsole')},{"name":"Games","apps":A('org.kde.kmahjongg','org.kde.kmines','org.kde.ksudoku')}]+[{"id":x} for x in A('org.kde.dolphin','systemsettings','org.kde.discover','org.kde.ark','org.kde.kamoso','org.kde.haruna','org.kde.gwenview','org.kde.elisa')]
have=set()
for d in ('/usr/share/applications',): have|=set(os.listdir(d))
demo=[({"name":e["name"],"apps":[a for a in e["apps"] if a in have]} if "apps" in e else e) for e in demo if "apps" in e or e["id"] in have]
if pins=='wheel-long': demo=[{'id':x} for x in sorted(have) if x.endswith('.desktop')][:90]
pin='pins='+json.dumps(demo)+'\n' if pins in ('1','wheel','wheel-long') else ''
open(T+'/config/plasma-org.kde.plasma.desktop-appletsrc','w').write(f'''[Containments][1]
activityId=
formfactor=0
immutability=1
lastScreen=0
location=0
plugin=org.kde.desktopcontainment
wallpaperplugin=org.kde.color

[Containments][3]
formfactor={ff}
immutability=1
lastScreen=0
location={loc}
plugin=org.kde.panel
wallpaperplugin=org.kde.image

[Containments][3][Applets][35]
immutability=1
plugin=io.github.evega85.startfolders

[Containments][3][Applets][35][Configuration][General]
searchFolders={S}/fs/demo,{S}/fs/names = /mnt/real
skipFolders=Skipme
{pin}
[Containments][3][Applets][36]
immutability=1
plugin=org.kde.plasma.icontasks

[Containments][3][General]
AppletOrder=35;36
''')
open(T+'/config/plasmashellrc','w').write("[PlasmaViews][Panel 3]\nfloating=0\n\n[PlasmaViews][Panel 3][Defaults]\nthickness=48\n")
p=P+'/contents/ui/StartView.qml';s=open(p).read().replace('view.launcher.user.fullName || view.launcher.user.loginName','"Demo user"').replace('source: view.launcher.user.faceIconUrl;','source: "";').rstrip()
open(p,'w').write(s[:-1]+'    function typed(t) { search.text = t; }\n    function probe() { return results.rows.map(r => r.name).join(" | "); }\n    function scrolled() { return [allApps ? "ALL" : "PINS", Math.round(pinnedPage.contentY), Math.round(allList.contentY - allList.originY)].join(" "); }\n}\n')
p=P+'/contents/ui/main.qml';s=open(p).read().rstrip()
open(p,'w').write(s[:-1]+'''    readonly property bool demo: '''+('false' if pins.startswith('wheel') else 'true')+'''
    Timer { interval: 250; repeat: true; running: true; property string was; property int t; onTriggered: { t++;
        if (t === 8) start.toggle(); if (demo && t === 14 && start.pins.length) view.openAt(0); if (demo && t === 20) { view.folder = -1; view.typed("cabin"); }
        
        const n = ["ST", t >= 8 ? dialog.visible : "", dialog.x, dialog.y, dialog.width, dialog.height, "area", dialog.area.x, dialog.area.y, dialog.area.width, dialog.area.height, view.probe(), start.looking ? "LOOKING" : "", "AT", view.scrolled()].join(" "); if (n !== was) console.log("t" + t, was = n); } }
}
''')
open(T+'/run.sh','w').write('''export QT_QPA_PLATFORM=wayland WAYLAND_DISPLAY=$SOCK QT_FORCE_STDERR_LOGGING=1
kbuildsycoca6 >/dev/null 2>&1; plasmashell --no-respawn > $T/app.log 2>&1 & p=$!
w(){ for i in $(seq 80); do grep -qE "$1" $T/app.log 2>/dev/null && break; sleep .15; done; }
shot(){ timeout 8 spectacle -b -n -f -o $T/$1.png >/dev/null 2>&1; }
w 'ST true'; sleep .5; shot a; sleep .3
at(){ sleep .6; echo "$1: $(grep -oE 'AT (ALL|PINS).*' $T/app.log | tail -1)"; }
if [[ $MORE == wheel* ]]; then
  read X Y < <(grep -oE 'ST true [0-9 ]+' $T/app.log | tail -1 | awk '{print int($3+$5/2), int($4+$6/2)}'); wh(){ $T/../drag wheel $X $Y "$@"; }
  { at start; wh 1; at 'down 1'; wh 30; at 'down 30 fast'; shot b; wh 3; at 'down 3 more'; wh 40 ; at 'down 40'; wh -60; at 'up 60 fast'; wh -1; at 'up 1'; wh -1; at 'up 1 again'; wh -60; at 'up 60'; wh -2; at 'up 2'; } > $T/wheel.txt 2>&1
  kill $p; exit
fi
[ -n "$MORE" ] && { shot b; w 'floor plan'; shot c; $T/../drag 71 1012 71 1012; sleep 2.5; shot d; }; kill $p
''')
