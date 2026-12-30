// Feed Quartz events through the real backend without needing a GL context.
#include "vid_quartz.c"
host_static_t host;
client_state_t cl;
viddef_t vid;
qbool vid_activewindow;
cvar_t vid_mouse;
keydest_t key_dest;
int key_consoleactive;
float in_windowmouse_x, in_windowmouse_y, in_mouse_x, in_mouse_y;
static int key, text, released, grab;
static struct quartz_event event;

int quartz_capture(int enabled) { grab = enabled; return 0; }
int quartz_poll(struct quartz_event *out) {
    *out = event;
    event.kind = 0;
    return out->kind != 0;
}
void Key_Event(int k, int ascii, qbool down) { key = down ? k : 0; text = ascii; }
void Key_ReleaseAll(void) { released++; }
static void send_event(struct quartz_event e) {
    event = e;
    Sys_SDL_HandleEvents();
    IN_Move();
}
int main(void) {
    opened = vid_activewindow = true;
    vid.mode.width = 640;
    vid.mode.height = 480;
    vid_mouse.integer = 1;
    key_dest = key_game;
    send_event((struct quartz_event){1,42,1});
    send_event((struct quartz_event){1,17,1});
    if (!grab || key != 'w' || text != 'W') return 1;
    send_event((struct quartz_event){2,0,0,1,17,-3});
    if (key != K_MOUSE1 || in_mouse_x != 17 || in_mouse_y != -3) return 2;
    IN_Move();
    if (in_mouse_x || in_mouse_y) return 3;
    send_event((struct quartz_event){4});
    if (!released || vid_activewindow || captured || buttons || shifts) return 4;
    key_dest = key_menu;
    send_event((struct quartz_event){2,0,0,0,800,-10});
    if (in_windowmouse_x != 639 || in_windowmouse_y != 0) return 5;
    send_event((struct quartz_event){1,200,1});
    if (key != K_UPARROW) return 6;
    send_event((struct quartz_event){3});
    return host.state != host_shutdown;
}
