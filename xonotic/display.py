"""Choose the primary X11 monitor, falling back to the root screen."""
import ctypes as c

x = c.CDLL("libX11.so.6")
x.XOpenDisplay.restype = c.c_void_p
display = c.c_void_p(x.XOpenDisplay(None))
if not display:
    raise SystemExit("No X11 display")
screen = x.XDefaultScreen(display)
w, h = x.XDisplayWidth(display, screen), x.XDisplayHeight(display, screen)


class Monitor(c.Structure):
    _fields_ = [("name", c.c_ulong)] + [(k, c.c_int) for k in
        "primary automatic count x y width height mmw mmh".split()] + [("outputs", c.c_void_p)]


try:
    randr = c.CDLL("libXrandr.so.2")
    randr.XRRGetMonitors.restype = c.POINTER(Monitor)
    count = c.c_int()
    monitors = randr.XRRGetMonitors(display, x.XRootWindow(display, screen), 1, c.byref(count))
    if count.value:
        m = next((m for m in monitors[:count.value] if m.primary), monitors[0])
        w, h = m.width, m.height
except (OSError, AttributeError):
    pass
scale = min(1, 8192 / max(w, h))
print(f"{int(w*scale)}x{int(h*scale)}")
