#include <wayland-client.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "fi.h"
static struct org_kde_kwin_fake_input*f;
static void g(void*d,struct wl_registry*r,uint32_t n,const char*i,uint32_t v){if(!strcmp(i,"org_kde_kwin_fake_input"))f=wl_registry_bind(r,n,&org_kde_kwin_fake_input_interface,4);}
static void gr(void*d,struct wl_registry*r,uint32_t n){}
static const struct wl_registry_listener l={g,gr};
int main(int c,char**v){struct wl_display*d=wl_display_connect(0);if(!d)return 1;wl_registry_add_listener(wl_display_get_registry(d),&l,0);wl_display_roundtrip(d);if(!f){puts("no fake input");return 2;}
org_kde_kwin_fake_input_authenticate(f,"t","t");if(!strcmp(v[1],"keys")){for(int i=2;i<c;i++){int k=atoi(v[i]);int ctrl=k>1000;k%=1000;if(ctrl)org_kde_kwin_fake_input_keyboard_key(f,29,1);org_kde_kwin_fake_input_keyboard_key(f,k,1);org_kde_kwin_fake_input_keyboard_key(f,k,0);if(ctrl)org_kde_kwin_fake_input_keyboard_key(f,29,0);wl_display_roundtrip(d);usleep(30000);}usleep(100000);return 0;}
if(!strcmp(v[1],"wheel")){/* wheel x y clicks [ms between]; clicks < 0 = up */int n=atoi(v[4]);org_kde_kwin_fake_input_pointer_motion_absolute(f,wl_fixed_from_double(atof(v[2])),wl_fixed_from_double(atof(v[3])));wl_display_roundtrip(d);usleep(150000);for(int i=0;i<abs(n);i++){org_kde_kwin_fake_input_axis(f,0,wl_fixed_from_double(n<0?-15:15));wl_display_roundtrip(d);usleep((c>5?atoi(v[5]):40)*1000);}usleep(100000);return 0;}
double x=atof(v[1]),y=atof(v[2]),X=atof(v[3]),Y=atof(v[4]);
#define M(a,b) org_kde_kwin_fake_input_pointer_motion_absolute(f,wl_fixed_from_double(a),wl_fixed_from_double(b));wl_display_roundtrip(d)
M(x-3,y);usleep(80000);M(x,y);usleep(150000);int b=c>5?atoi(v[5]):272;org_kde_kwin_fake_input_button(f,b,1);wl_display_roundtrip(d);usleep(120000);
for(int i=1;i<=30;i++){M(x+(X-x)*i/30,y+(Y-y)*i/30);usleep(15000);}usleep(150000);
org_kde_kwin_fake_input_button(f,b,0);wl_display_roundtrip(d);usleep(100000);return 0;}
