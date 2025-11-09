

version (linux) {
    pragma(lib, "X11");
    pragma(lib, "Xfixes");
    pragma(lib, "z");
}

import core.stdc.config : c_long, c_ulong;
import core.stdc.stdlib : malloc, free;
import core.stdc.string : memset, strlen;
import core.stdc.time : time_t;
import core.thread : Thread;
import core.time : dur;
import std.stdio;
import std.getopt;
import std.algorithm;
import std.array;
import std.conv;
import std.datetime.stopwatch;
import std.datetime.systime : Clock, SysTime;
import std.exception;
import std.file;
import std.format;
import std.path;
import std.string;
import std.uni;
import std.digest.crc : CRC32;
import std.math : abs;
import std.zlib : compress;

extern(C) {

    alias Bool   = int;
    alias Status = int;
    alias Time   = c_ulong;

    struct Display;
    alias Drawable = c_ulong;
    alias Window   = c_ulong;
    alias Cursor   = c_ulong;
    alias Atom     = c_ulong;
    alias Pixmap   = c_ulong;
    alias Colormap = c_ulong;
    alias KeyCode  = uint;
    alias KeySym   = c_ulong;
    alias GC       = void*;

    struct Visual {
        void*     ext_data;
        c_ulong   visualid;
        int       _class;
        c_ulong   red_mask;
        c_ulong   green_mask;
        c_ulong   blue_mask;
        int       bits_per_rgb;
        int       map_entries;
    }

    // basic Xlib
    Display* XOpenDisplay(const(char)* display_name);
    int      XCloseDisplay(Display*);

    Window   XDefaultRootWindow(Display*);
    int      XDefaultScreen(Display*);

    Status   XGetGeometry(Display*, Drawable, Window* root_return,
                          int* x, int* y,
                          uint* width, uint* height,
                          uint* border_width, uint* depth);

    Visual*  XDefaultVisual(Display*, int screen_number);

    struct XImage; // opaque to us

    XImage*  XGetImage(Display*, Drawable, int x, int y, uint width, uint height,
                       c_ulong plane_mask, int format);
    c_ulong  XGetPixel(XImage*, int x, int y);
    int      XDestroyImage(XImage*);

    // queries & tree walking
    Status   XQueryTree(Display*, Window, Window* root_return, Window* parent_return,
                        Window** children_return, uint* nchildren_return);
    int      XFree(void*);

    Bool     XQueryPointer(Display*, Window, Window* root_return, Window* child_return,
                           int* root_x, int* root_y, int* win_x, int* win_y,
                           uint* mask_return);

    // names
    Status   XFetchName(Display*, Window, char** window_name_return);

    Status   XGetTextProperty(Display*, Window, XTextProperty*, Atom);
    Atom     XInternAtom(Display*, const(char)* name, Bool only_if_exists);

    struct XTextProperty {
        ubyte* value;
        Atom   encoding;
        int    format;
        c_ulong nitems;
    }

    int      XGrabPointer(Display*, Window, Bool owner_events, uint event_mask,
                          int pointer_mode, int keyboard_mode,
                          Window confine_to, Cursor cursor, Time time);
    int      XUngrabPointer(Display*, Time);
    Cursor   XCreateFontCursor(Display*, uint shape);
    int      XFreeCursor(Display*, Cursor);
    int      XSetSelectionOwner(Display*, Atom, Window, Time);
    Window   XGetSelectionOwner(Display*, Atom);

    // XFixes cursor image
    struct XFixesCursorImage {
        c_long   x;
        c_long   y;
        uint     width;
        uint     height;
        uint     xhot;
        uint     yhot;
        c_ulong  cursor_serial;
        c_ulong* pixels;       // ARGB32 (A in high byte)
        Atom     atom;
        const(char)* name;
    }
    XFixesCursorImage* XFixesGetCursorImage(Display*);

    struct XSetWindowAttributes {
        Pixmap background_pixmap;
        c_ulong background_pixel;
        Pixmap border_pixmap;
        c_ulong border_pixel;
        int bit_gravity;
        int win_gravity;
        int backing_store;
        c_ulong backing_planes;
        c_ulong backing_pixel;
        Bool save_under;
        c_long event_mask;
        c_long do_not_propagate_mask;
        Bool override_redirect;
        Colormap colormap;
        Cursor cursor;
    }

    Pixmap XCreatePixmap(Display*, Drawable, uint, uint, uint);
    int    XFreePixmap(Display*, Pixmap);

    Window XCreateWindow(Display*, Window parent, int x, int y,
                         uint width, uint height, uint border_width,
                         int depth, uint _class, Visual* visual,
                         c_ulong valuemask, XSetWindowAttributes* attributes);
    Window XCreateSimpleWindow(Display*, Window parent, int x, int y,
                               uint width, uint height, uint border_width,
                               c_ulong border, c_ulong background);
    int    XDestroyWindow(Display*, Window);
    int    XMapRaised(Display*, Window);
    int    XMapWindow(Display*, Window);
    int    XChangeWindowAttributes(Display*, Window, c_ulong, XSetWindowAttributes*);
    int    XSelectInput(Display*, Window, c_long);
    int    XNextEvent(Display*, XEvent*);
    int    XPending(Display*);
    int    XFlush(Display*);
    int    XSync(Display*, Bool);
    int    XClearWindow(Display*, Window);

    GC     XCreateGC(Display*, Drawable, c_ulong, void*);
    int    XFreeGC(Display*, GC);
    int    XSetForeground(Display*, GC, c_ulong);
    int    XSetBackground(Display*, GC, c_ulong);
    int    XSetFunction(Display*, GC, int);
    int    XFillRectangle(Display*, Drawable, GC, int, int, uint, uint);
    int    XDrawRectangle(Display*, Drawable, GC, int, int, uint, uint);
    int    XDrawString(Display*, Drawable, GC, int, int, const(char)*, int);
    int    XPutImage(Display*, Drawable, GC, XImage*, int, int, int, int, uint, uint);

    int    XGrabKeyboard(Display*, Window, Bool, int, int, Time);
    int    XUngrabKeyboard(Display*, Time);

    struct XAnyEvent {
        int type;
        c_ulong serial;
        Bool send_event;
        Display* display;
        Window window;
    }

    struct XKeyEvent {
        int type;
        c_ulong serial;
        Bool send_event;
        Display* display;
        Window window;
        Window root;
        Window subwindow;
        Time time;
        int x;
        int y;
        int x_root;
        int y_root;
        uint state;
        uint keycode;
        Bool same_screen;
    }

    struct XButtonEvent {
        int type;
        c_ulong serial;
        Bool send_event;
        Display* display;
        Window window;
        Window root;
        Window subwindow;
        Time time;
        int x;
        int y;
        int x_root;
        int y_root;
        uint state;
        uint button;
        Bool same_screen;
    }

    struct XMotionEvent {
        int type;
        c_ulong serial;
        Bool send_event;
        Display* display;
        Window window;
        Window root;
        Window subwindow;
        Time time;
        int x;
        int y;
        int x_root;
        int y_root;
        uint state;
        char is_hint;
        Bool same_screen;
    }

    struct XExposeEvent {
        int type;
        c_ulong serial;
        Bool send_event;
        Display* display;
        Window window;
        int x;
        int y;
        int width;
        int height;
        int count;
    }

    struct XMapEvent {
        int type;
        c_ulong serial;
        Bool send_event;
        Display* display;
        Window event;
        Window window;
        Bool override_redirect;
    }

    struct XSelectionRequestEvent {
        int type;
        c_ulong serial;
        Bool send_event;
        Display* display;
        Window owner;
        Window requestor;
        Atom selection;
        Atom target;
        Atom property;
        Time time;
    }

    struct XSelectionEvent {
        int type;
        c_ulong serial;
        Bool send_event;
        Display* display;
        Window requestor;
        Atom selection;
        Atom target;
        Atom property;
        Time time;
    }

    struct XSelectionClearEvent {
        int type;
        c_ulong serial;
        Bool send_event;
        Display* display;
        Window window;
        Atom selection;
        Time time;
    }

    union XEvent {
        int type;
        XAnyEvent xany;
        XKeyEvent xkey;
        XButtonEvent xbutton;
        XMotionEvent xmotion;
        XExposeEvent xexpose;
        XMapEvent xmap;
        XSelectionRequestEvent xselectionrequest;
        XSelectionEvent xselection;
        XSelectionClearEvent xselectionclear;
        ubyte[192] pad; // ensure union is large enough for any XEvent variant
    }
    static assert(XEvent.sizeof >= 192, "XEvent union too small");

    KeySym XLookupKeysym(XKeyEvent*, int);
    int    XSendEvent(Display*, Window, Bool, c_long, XEvent*);
    int    XChangeProperty(Display*, Window, Atom, Atom, int, int,
                           const(ubyte)*, int);
}

// constants we need (from Xlib)
enum ZPixmap            = 2;
enum AllPlanes          = cast(c_ulong)~0UL;
enum Button1Mask        = 1u << 8;
enum KeyPressMask       = 1u << 0;
enum KeyReleaseMask     = 1u << 1;
enum PointerMotionMask  = 1u << 6;
enum ButtonMotionMask   = 1u << 13;
enum ExposureMask       = 1u << 15;
enum StructureNotifyMask= 1u << 17;
enum ButtonPressMask    = 1u << 2; 
enum ButtonReleaseMask  = 1u << 3;
enum GrabModeSync       = 0;
enum GrabModeAsync      = 1;
enum CurrentTime        = 0;
enum XC_crosshair       = 34;        // standard font cursor id
enum InputOutputClass   = 1;
enum CopyFromParent     = 0;
enum CWBackPixmap       = 1 << 0;
enum CWOverrideRedirect = 1 << 9;
enum GXcopy             = 3;
enum PropModeReplace    = 0;
enum EventKeyPress      = 2;
enum EventButtonPress   = 4;
enum EventButtonRelease = 5;
enum EventMotionNotify  = 6;
enum EventExpose        = 12;
enum EventMapNotify     = 19;
enum EventSelectionClear   = 29;
enum EventSelectionRequest = 30;
enum EventSelectionNotify  = 31;
enum KeySym KeySym_XK_Return   = cast(KeySym)0xFF0D;
enum KeySym KeySym_XK_KP_Enter = cast(KeySym)0xFF8D;
enum KeySym KeySym_XK_Escape   = cast(KeySym)0xFF1B;

// ----------------- helpers: color extraction from X pixels -----------------

struct MaskInfo { uint shift; uint bits; c_ulong mask; }

MaskInfo analyzeMask(c_ulong mask) @safe nothrow @nogc {
    MaskInfo mi;
    mi.mask = mask;
    uint s = 0;
    while ((mask & 1) == 0 && mask != 0) { ++s; mask >>= 1; }
    mi.shift = s;
    uint b = 0;
    while ((mask & 1) == 1) { ++b; mask >>= 1; }
    mi.bits = b;
    return mi;
}

@safe nothrow @nogc
ubyte to8(c_ulong value, MaskInfo mi) {
    if (mi.bits == 0) return 0;
    auto v = (value & mi.mask) >> mi.shift;
    if (mi.bits == 8) return cast(ubyte)v;
    if (mi.bits > 8)  return cast(ubyte)(v >> (mi.bits - 8));
    // scale up to 8 bits
    const uint maxv = (1u << mi.bits) - 1u;
    return cast(ubyte)((v * 255u + maxv/2u) / maxv);
}

// ----------------- tiny BMP writer (24-bit, top-down) -----------------

void writeBMP(string path, int w, int h, const(ubyte)[] rgbTopDown /*RGBRGB...*/) {
    auto encoded = encodeBMPBuffer(w, h, rgbTopDown);
    File f = File(path, "wb");
    f.rawWrite(encoded[]);
}

// ----------------- X11 helpers -----------------

struct Rect { int x, y, w, h; }

Rect clampToScreen(Rect r, int sw, int sh) {
    int x = r.x, y = r.y, w = r.w, h = r.h;
    if (x < 0) { w += x; x = 0; }
    if (y < 0) { h += y; y = 0; }
    if (x + w > sw) w = sw - x;
    if (y + h > sh) h = sh - y;
    return Rect(x, y, w < 0 ? 0 : w, h < 0 ? 0 : h);
}

struct Capture {
    int width;
    int height;
    ubyte[] rgb; // top-down, 3 bytes per pixel
}

Capture grabRGB(Display* dpy, Drawable src, Rect r) {
    auto screen = XDefaultScreen(dpy);
    auto vis = XDefaultVisual(dpy, screen);
    enforce(vis !is null, "Failed to get default visual");

    auto rmi = analyzeMask(vis.red_mask);
    auto gmi = analyzeMask(vis.green_mask);
    auto bmi = analyzeMask(vis.blue_mask);

    auto img = XGetImage(dpy, src, r.x, r.y, cast(uint)r.w, cast(uint)r.h,
                         AllPlanes, ZPixmap);
    enforce(img !is null, "XGetImage failed");

    scope(exit) XDestroyImage(img);

    auto outs = new ubyte[cast(size_t)r.w * r.h * 3];
    size_t p = 0;
    foreach (yy; 0 .. r.h) {
        foreach (xx; 0 .. r.w) {
            c_ulong px = XGetPixel(img, xx, yy);
            outs[p++] = to8(px, rmi); // R
            outs[p++] = to8(px, gmi); // G
            outs[p++] = to8(px, bmi); // B
        }
    }
    return Capture(r.w, r.h, outs);
}

string getWindowName(Display* dpy, Window w) {
    // try _NET_WM_NAME (UTF8)
    Atom utf8 = XInternAtom(dpy, "UTF8_STRING", 1);
    Atom netWmName = XInternAtom(dpy, "_NET_WM_NAME", 1);
    if (utf8 != 0 && netWmName != 0) {
        XTextProperty prop;
        if (XGetTextProperty(dpy, w, &prop, netWmName) != 0 && prop.value !is null) {
            scope(exit) XFree(prop.value);
            // prop.format==8 => bytes
            string s = cast(string)(prop.value[0 .. prop.nitems]);
            return s;
        }
    }
    // fallback to XFetchName (may be non-UTF8)
    char* nm;
    if (XFetchName(dpy, w, &nm) != 0 && nm !is null) {
        scope(exit) XFree(nm);
        return cast(string)nm[0 .. strlen(nm)];
    }
    return "";
}

struct WindowInfo { Window id; string name; Rect rect; }

Rect getWindowRect(Display* dpy, Window w, Window root) {
    int x, y;
    uint ww, hh, bw, depth;
    Status ok = XGetGeometry(dpy, w, &root, &x, &y, &ww, &hh, &bw, &depth);
    enforce(ok != 0, "XGetGeometry failed");
    // For top-level frame windows, x/y are relative to root already.
    // For child windows: still relative to parent; we’ll translate below if needed.
    // Here we assume w is top-level (we select it that way), so geometry is OK.
    return Rect(x, y, cast(int)ww, cast(int)hh);
}

Window[] topLevelWindows(Display* dpy, Window root) {
    Window rret;
    Window pret;
    Window *children;
    uint n = 0;
    Window[] outs;
    if (XQueryTree(dpy, root, &rret, &pret, &children, &n) == 0) return outs;
    scope(exit) if (children !is null) XFree(children);
    outs.length = n;
    foreach (i; 0 .. n) outs[i] = children[i];
    return outs;
}

Window findWindowByTitle(Display* dpy, Window root, string needle) {
    auto low = needle.toLower();
    foreach (w; topLevelWindows(dpy, root)) {
        auto name = getWindowName(dpy, w).toLower();
        if (name.length && name.canFind(low)) return w;
    }
    return 0;
}

Window pickWindowByClick(Display* dpy, Window root) {
    Cursor cur = XCreateFontCursor(dpy, XC_crosshair);
    scope(exit) XFreeCursor(dpy, cur);

    int grab = XGrabPointer(dpy, root, 0,
                            ButtonPressMask | ButtonReleaseMask,
                            GrabModeAsync, GrabModeAsync,
                            0, cur, CurrentTime);
    enforce(grab == 0, "Failed to grab pointer; another grab is active?");

    scope(exit) XUngrabPointer(dpy, CurrentTime);

    Window rret, child, current = root;
    int rx, ry, wx, wy;
    uint mask;

    // wait for press
    while (true) {
        if (XQueryPointer(dpy, current, &rret, &child, &rx, &ry, &wx, &wy, &mask) == 0) continue;
        if ((mask & Button1Mask) != 0) break;
    }

    // follow deepest child under the pointer
    current = root;
    while (true) {
        if (XQueryPointer(dpy, current, &rret, &child, &rx, &ry, &wx, &wy, &mask) == 0) break;
        if (child == 0) break;
        current = child;
    }

    // ascend to top-level (parent == root)
    Window prow = 0; Window rroot; Window* kids; uint nk;
    while (true) {
        if (XQueryTree(dpy, current, &rroot, &prow, &kids, &nk) == 0) break;
        if (kids !is null) XFree(kids);
        if (prow == root || prow == 0) break;
        current = prow;
    }
    return current;
}

// overlay cursor onto RGB buffer
void overlayCursor(Display* dpy, Rect capRect, ref ubyte[] rgb /*RGB..*/) {
    auto ci = XFixesGetCursorImage(dpy);
    if (ci is null || ci.pixels is null) return;
    scope(exit) XFree(ci);

    const int cx0 = cast(int)(ci.x - ci.xhot);
    const int cy0 = cast(int)(ci.y - ci.yhot);

    // intersection with capture rect
    const int xStart = max(capRect.x, cx0);
    const int yStart = max(capRect.y, cy0);
    const int xEnd   = min(capRect.x + capRect.w, cx0 + cast(int)ci.width);
    const int yEnd   = min(capRect.y + capRect.h, cy0 + cast(int)(ci.height));
    if (xEnd <= xStart || yEnd <= yStart) return;

    foreach (y; yStart .. yEnd) {
        foreach (x; xStart .. xEnd) {
            int dstX = x - capRect.x;
            int dstY = y - capRect.y;
            size_t di = (cast(size_t)dstY * capRect.w + dstX) * 3;

            int srcX = x - cx0;
            int srcY = y - cy0;
            c_ulong pix = ci.pixels[cast(size_t)(srcY) * ci.width + cast(size_t)(srcX)];
            // ARGB32 with alpha in high byte
            ubyte A = cast(ubyte)((pix >> 24) & 0xFF);
            if (A == 0) continue;
            ubyte R = cast(ubyte)((pix >> 16) & 0xFF);
            ubyte G = cast(ubyte)((pix >>  8) & 0xFF);
            ubyte B = cast(ubyte)((pix      ) & 0xFF);

            // alpha blend: out = (A*src + (255-A)*dst)/255
            uint a  = A;
            uint ia = 255 - a;
            uint r = (a * R + ia * rgb[di+0]) / 255;
            uint g = (a * G + ia * rgb[di+1]) / 255;
            uint b = (a * B + ia * rgb[di+2]) / 255;

            rgb[di+0] = cast(ubyte)r;
            rgb[di+1] = cast(ubyte)g;
            rgb[di+2] = cast(ubyte)b;
        }
    }
}

enum ResizeEdge : int { none = 0, left = 1, right = 2, top = 4, bottom = 8 }

struct HitInfo {
    bool inside;
    int edges;
}

int clampInt(int value, int lo, int hi) {
    if (value < lo) return lo;
    if (value > hi) return hi;
    return value;
}

Rect rectFromPointsClamped(int ax, int ay, int bx, int by, int sw, int sh) {
    ax = clampInt(ax, 0, sw);
    ay = clampInt(ay, 0, sh);
    bx = clampInt(bx, 0, sw);
    by = clampInt(by, 0, sh);
    int x = min(ax, bx);
    int y = min(ay, by);
    int w = abs(bx - ax);
    int h = abs(by - ay);
    return clampToScreen(Rect(x, y, w, h), sw, sh);
}

bool rectHasArea(Rect r) {
    return r.w > 0 && r.h > 0;
}

HitInfo hitTestRect(Rect r, int px, int py, int margin) {
    HitInfo info;
    if (!rectHasArea(r)) return info;
    const int rx2 = r.x + r.w;
    const int ry2 = r.y + r.h;
    bool insideX = (px >= r.x) && (px < rx2);
    bool insideY = (py >= r.y) && (py < ry2);
    info.inside = insideX && insideY;
    const int rightEdge = rx2 > r.x ? rx2 - 1 : r.x;
    const int bottomEdge = ry2 > r.y ? ry2 - 1 : r.y;
    if (abs(px - r.x) <= margin)        info.edges |= ResizeEdge.left;
    if (abs(px - rightEdge) <= margin)  info.edges |= ResizeEdge.right;
    if (abs(py - r.y) <= margin)        info.edges |= ResizeEdge.top;
    if (abs(py - bottomEdge) <= margin) info.edges |= ResizeEdge.bottom;
    return info;
}

Rect applyResize(Rect base, int edges, int dx, int dy, int sw, int sh) {
    int left = base.x;
    int right = base.x + base.w;
    int top = base.y;
    int bottom = base.y + base.h;

    if ((edges & ResizeEdge.left) != 0)
        left = clampInt(base.x + dx, 0, sw);
    if ((edges & ResizeEdge.right) != 0)
        right = clampInt(base.x + base.w + dx, 0, sw);
    if ((edges & ResizeEdge.top) != 0)
        top = clampInt(base.y + dy, 0, sh);
    if ((edges & ResizeEdge.bottom) != 0)
        bottom = clampInt(base.y + base.h + dy, 0, sh);

    if (right < left) swap(left, right);
    if (bottom < top) swap(top, bottom);

    Rect r = Rect(left, top, right - left, bottom - top);
    return clampToScreen(r, sw, sh);
}

void drawHandle(Display* dpy, Window win, GC gc, int cx, int cy) {
    const uint size = 6;
    int half = size / 2;
    XFillRectangle(dpy, win, gc, cx - half, cy - half, size, size);
}

void renderSelectionOverlay(Display* dpy, Window win, GC gc,
                            Rect selection, bool hasSelection,
                            int sw, int sh) {
    XClearWindow(dpy, win);

    if (hasSelection && rectHasArea(selection)) {
        XSetForeground(dpy, gc, 0x00FF00);
        int bw = selection.w > 0 ? selection.w - 1 : selection.w;
        int bh = selection.h > 0 ? selection.h - 1 : selection.h;
        if (bw > 0 && bh > 0) {
            XDrawRectangle(dpy, win, gc, selection.x, selection.y,
                           cast(uint)bw, cast(uint)bh);
        }

        if (selection.w >= 2 && selection.h >= 2) {
            const int left = selection.x;
            const int right = selection.x + selection.w - 1;
            const int top = selection.y;
            const int bottom = selection.y + selection.h - 1;
            const int midX = selection.x + selection.w / 2;
            const int midY = selection.y + selection.h / 2;
            drawHandle(dpy, win, gc, left, top);
            drawHandle(dpy, win, gc, right, top);
            drawHandle(dpy, win, gc, left, bottom);
            drawHandle(dpy, win, gc, right, bottom);
            drawHandle(dpy, win, gc, midX, top);
            drawHandle(dpy, win, gc, midX, bottom);
            drawHandle(dpy, win, gc, left, midY);
            drawHandle(dpy, win, gc, right, midY);
        }

        auto dims = format("%dx%d", selection.w, selection.h);
        auto dimsZ = dims.toStringz();
        int textW = cast(int)dims.length * 7;
        int textMaxX = sw - textW - 4;
        if (textMaxX < 0) textMaxX = 0;
        int textX = clampInt(selection.x + 6, 0, textMaxX);
        int textY = selection.y > 24 ? selection.y - 8
                                     : min(selection.y + selection.h + 16, sh - 4);
        if (textY - 14 < 0) textY = 18;
        XSetForeground(dpy, gc, 0x000000);
        XFillRectangle(dpy, win, gc, textX - 4, textY - 14, cast(uint)(textW + 8), 16);
        XSetForeground(dpy, gc, 0x00FF00);
        XDrawString(dpy, win, gc, textX, textY - 2, dimsZ, cast(int)dims.length);
    }

    XFlush(dpy);
}

Capture captureFromImage(XImage* img, Rect rect,
                         MaskInfo rmi, MaskInfo gmi, MaskInfo bmi) {
    enforce(rectHasArea(rect), "Empty capture rect");
    auto outs = new ubyte[cast(size_t)rect.w * rect.h * 3];
    size_t p = 0;
    foreach (yy; 0 .. rect.h) {
        foreach (xx; 0 .. rect.w) {
            c_ulong px = XGetPixel(img, rect.x + xx, rect.y + yy);
            outs[p++] = to8(px, rmi);
            outs[p++] = to8(px, gmi);
            outs[p++] = to8(px, bmi);
        }
    }
    return Capture(rect.w, rect.h, outs);
}

ubyte[] encodeBMPBuffer(int w, int h, const(ubyte)[] rgbTopDown) {
    enforce(w > 0 && h > 0 && rgbTopDown.length == cast(size_t)w * h * 3,
            "Invalid image buffer");
    const int headerSize = 14 + 40;
    const int rowSizePadded = ((w * 3 + 3) / 4) * 4;
    const int imageSize = rowSizePadded * h;
    auto buf = new ubyte[headerSize + imageSize];

    auto put32 = (size_t off, uint v) {
        buf[off + 0] = cast(ubyte)(v & 0xFF);
        buf[off + 1] = cast(ubyte)((v >> 8) & 0xFF);
        buf[off + 2] = cast(ubyte)((v >> 16) & 0xFF);
        buf[off + 3] = cast(ubyte)((v >> 24) & 0xFF);
    };

    buf[0] = 'B';
    buf[1] = 'M';
    put32(2, cast(uint)(headerSize + imageSize));
    put32(10, cast(uint)headerSize);

    put32(14 + 0, 40);
    put32(14 + 4, cast(uint)w);
    put32(14 + 8, cast(uint)(-h));
    buf[14 + 12] = 1; buf[14 + 13] = 0;
    buf[14 + 14] = 24; buf[14 + 15] = 0;
    put32(14 + 20, cast(uint)imageSize);
    put32(14 + 24, 2835);
    put32(14 + 28, 2835);

    size_t pos = headerSize;
    const int pad = rowSizePadded - w * 3;
    size_t src = 0;
    foreach (yy; 0 .. h) {
        foreach (xx; 0 .. w) {
            auto r = rgbTopDown[src++];
            auto g = rgbTopDown[src++];
            auto b = rgbTopDown[src++];
            buf[pos++] = b;
            buf[pos++] = g;
            buf[pos++] = r;
        }
        foreach (pp; 0 .. pad) {
            buf[pos++] = 0;
        }
    }
    return buf;
}

ubyte[] encodePNGBuffer(int w, int h, const(ubyte)[] rgbTopDown) {
    enforce(w > 0 && h > 0 && rgbTopDown.length == cast(size_t)w * h * 3,
            "Invalid image buffer");

    auto scanlineSize = w * 3 + 1;
    auto raw = new ubyte[scanlineSize * h];
    size_t src = 0;
    foreach (yy; 0 .. h) {
        size_t rowStart = yy * scanlineSize;
        raw[rowStart] = 0; // filter type 0
        size_t dst = rowStart + 1;
        foreach (xx; 0 .. w) {
            raw[dst++] = rgbTopDown[src++]; // R
            raw[dst++] = rgbTopDown[src++]; // G
            raw[dst++] = rgbTopDown[src++]; // B
        }
    }

    auto compressed = compress(raw);

    auto buffer = appender!(ubyte[])();
    buffer.reserve(8 + (12 + 13) + (12 + compressed.length) + 12);

    immutable ubyte[8] signature = [0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A];
    buffer.put(signature[]);

    void put32be(uint v) {
        buffer.put(cast(ubyte)((v >> 24) & 0xFF));
        buffer.put(cast(ubyte)((v >> 16) & 0xFF));
        buffer.put(cast(ubyte)((v >> 8) & 0xFF));
        buffer.put(cast(ubyte)(v & 0xFF));
    }

    void writeChunk(string type, const(ubyte)[] data) {
        assert(type.length == 4);
        put32be(cast(uint)data.length);
        buffer.put(cast(const(ubyte)[])type);
        auto crc = CRC32();
        crc.put(cast(const(ubyte)[])type);
        if (data.length) crc.put(data);
        buffer.put(data);
        auto digest = crc.finish();
        uint crcValue = (cast(uint)digest[0] << 24) |
                        (cast(uint)digest[1] << 16) |
                        (cast(uint)digest[2] << 8)  |
                        cast(uint)digest[3];
        put32be(crcValue);
    }

    ubyte[13] ihdr;
    auto store32 = (size_t off, uint v) {
        ihdr[off + 0] = cast(ubyte)((v >> 24) & 0xFF);
        ihdr[off + 1] = cast(ubyte)((v >> 16) & 0xFF);
        ihdr[off + 2] = cast(ubyte)((v >> 8) & 0xFF);
        ihdr[off + 3] = cast(ubyte)(v & 0xFF);
    };
    store32(0, cast(uint)w);
    store32(4, cast(uint)h);
    ihdr[8] = 8;  // bit depth
    ihdr[9] = 2;  // color type RGB
    ihdr[10] = 0; // compression
    ihdr[11] = 0; // filter
    ihdr[12] = 0; // interlace

    writeChunk("IHDR", ihdr[]);
    writeChunk("IDAT", compressed[]);
    const(ubyte)[] emptyChunk;
    writeChunk("IEND", emptyChunk);

    return buffer.data;
}

bool copyCaptureToClipboard(Display* dpy, Window root, const Capture cap) {
    auto pngData = encodePNGBuffer(cap.width, cap.height, cap.rgb);
    auto bmpData = encodeBMPBuffer(cap.width, cap.height, cap.rgb);

    Atom clipboard = XInternAtom(dpy, "CLIPBOARD", 0);
    if (clipboard == 0) clipboard = XInternAtom(dpy, "CLIPBOARD", 0);
    enforce(clipboard != 0, "CLIPBOARD atom unavailable");

    Window owner = XCreateSimpleWindow(dpy, root, 0, 0, 1, 1, 0, 0, 0);
    enforce(owner != 0, "Failed to create clipboard owner window");
    XSelectInput(dpy, owner, cast(c_long)StructureNotifyMask);

    XSetSelectionOwner(dpy, clipboard, owner, CurrentTime);
    enforce(XGetSelectionOwner(dpy, clipboard) == owner,
            "Could not take clipboard ownership");

    Atom targetsAtom = XInternAtom(dpy, "TARGETS", 0);
    Atom pngAtom = XInternAtom(dpy, "image/png", 0);
    Atom bmpAtom = XInternAtom(dpy, "image/bmp", 0);
    Atom bmpMsAtom = XInternAtom(dpy, "image/x-ms-bmp", 0);
    Atom atomAtom = XInternAtom(dpy, "ATOM", 0);

    const auto waitDuration = dur!"msecs"(1500);
    auto deadline = Clock.currTime() + waitDuration;
    bool running = true;
    bool served = false;

    while (running) {
        while (XPending(dpy) == 0) {
            if (Clock.currTime() >= deadline) {
                running = false;
                break;
            }
            Thread.sleep(dur!"msecs"(10));
        }
        if (!running) break;

        XEvent ev;
        XNextEvent(dpy, &ev);
        switch (ev.type) {
            case EventSelectionRequest:
                auto req = &ev.xselectionrequest;
                Atom property = req.property != 0 ? req.property : req.target;
                bool handled = false;
                if (req.target == targetsAtom) {
                    Atom[] targets = [targetsAtom, pngAtom, bmpAtom, bmpMsAtom];
                    XChangeProperty(dpy, req.requestor, property, atomAtom, 32,
                                    PropModeReplace,
                                    cast(const(ubyte)*)targets.ptr,
                                    cast(int)targets.length);
                    handled = true;
                } else if (req.target == pngAtom) {
                    XChangeProperty(dpy, req.requestor, property, pngAtom, 8,
                                    PropModeReplace, pngData.ptr,
                                    cast(int)pngData.length);
                    handled = true;
                } else if (req.target == bmpAtom || req.target == bmpMsAtom) {
                    XChangeProperty(dpy, req.requestor, property, req.target, 8,
                                    PropModeReplace, bmpData.ptr,
                                    cast(int)bmpData.length);
                    handled = true;
                }

                XEvent reply = XEvent.init;
                reply.xselection.type = EventSelectionNotify;
                reply.xselection.display = req.display;
                reply.xselection.requestor = req.requestor;
                reply.xselection.selection = req.selection;
                reply.xselection.target = req.target;
                reply.xselection.property = handled ? property : 0;
                reply.xselection.time = req.time;
                XSendEvent(dpy, req.requestor, 0, 0, &reply);
                XFlush(dpy);
                if (handled) served = true;
                break;
            case EventSelectionClear:
                running = false;
                break;
            default:
                break;
        }
    }

    XDestroyWindow(dpy, owner);
    XFlush(dpy);
    return served;
}

struct PortionResult {
    bool ok;
    bool canceled;
    Rect rect;
    Capture capture;
}

PortionResult selectPortion(Display* dpy, Window root, int screenW, int screenH, int screenDepth) {
    PortionResult result;

    auto screen = XDefaultScreen(dpy);
    auto vis = XDefaultVisual(dpy, screen);
    enforce(vis !is null, "Failed to get default visual");
    auto rmi = analyzeMask(vis.red_mask);
    auto gmi = analyzeMask(vis.green_mask);
    auto bmi = analyzeMask(vis.blue_mask);

    auto bg = XGetImage(dpy, root, 0, 0, cast(uint)screenW, cast(uint)screenH,
                        AllPlanes, ZPixmap);
    enforce(bg !is null, "Unable to freeze screen contents");
    scope(exit) XDestroyImage(bg);

    Pixmap bgPixmap = XCreatePixmap(dpy, root,
                                    cast(uint)screenW, cast(uint)screenH,
                                    cast(uint)screenDepth);
    enforce(bgPixmap != 0, "Failed to create background pixmap");
    scope(exit) XFreePixmap(dpy, bgPixmap);

    GC pixGC = XCreateGC(dpy, bgPixmap, 0, null);
    enforce(pixGC !is null, "Failed to create pixmap GC");
    scope(exit) XFreeGC(dpy, pixGC);
    XPutImage(dpy, bgPixmap, pixGC, bg, 0, 0, 0, 0,
              cast(uint)screenW, cast(uint)screenH);

    XSetWindowAttributes attrs;
    attrs = XSetWindowAttributes.init;
    attrs.override_redirect = 1;
    attrs.background_pixmap = bgPixmap;
    auto overlay = XCreateWindow(dpy, root, 0, 0, cast(uint)screenW, cast(uint)screenH,
                                 0, CopyFromParent, InputOutputClass, null,
                                 CWOverrideRedirect | CWBackPixmap, &attrs);
    enforce(overlay != 0, "Failed to create overlay");
    scope(exit) XDestroyWindow(dpy, overlay);

    c_long mask = cast(c_long)(KeyPressMask | KeyReleaseMask | ButtonPressMask |
                               ButtonReleaseMask | PointerMotionMask | ButtonMotionMask |
                               ExposureMask | StructureNotifyMask);
    XSelectInput(dpy, overlay, mask);
    XMapRaised(dpy, overlay);

    Cursor cross = XCreateFontCursor(dpy, XC_crosshair);
    enforce(cross != 0, "Failed to create cursor");
    scope(exit) XFreeCursor(dpy, cross);

    int grabPtr = XGrabPointer(dpy, overlay, 1,
                               ButtonPressMask | ButtonReleaseMask |
                               PointerMotionMask | ButtonMotionMask,
                               GrabModeAsync, GrabModeAsync,
                               overlay, cross, CurrentTime);
    enforce(grabPtr == 0, "Failed to grab pointer for selection");
    scope(exit) XUngrabPointer(dpy, CurrentTime);

    int grabKey = XGrabKeyboard(dpy, overlay, 1, GrabModeAsync, GrabModeAsync, CurrentTime);
    enforce(grabKey == 0, "Failed to grab keyboard for selection");
    scope(exit) XUngrabKeyboard(dpy, CurrentTime);

    GC gc = XCreateGC(dpy, overlay, 0, null);
    enforce(gc !is null, "Failed to create GC");
    scope(exit) XFreeGC(dpy, gc);

    Rect selection = Rect(0, 0, 0, 0);
    bool hasSelection = false;
    XClearWindow(dpy, overlay);
    renderSelectionOverlay(dpy, overlay, gc, selection, hasSelection, screenW, screenH);

    enum DragMode { none, creating, moving, resizing }
    DragMode dragMode = DragMode.none;
    int dragStartX = 0;
    int dragStartY = 0;
    Rect dragStartRect;
    int resizeMask = ResizeEdge.none;

    bool done = false;

    while (!done) {
        XEvent ev;
        XNextEvent(dpy, &ev);
        bool redraw = false;

        switch (ev.type) {
            case EventExpose:
            case EventMapNotify:
                redraw = true;
                break;
            case EventKeyPress:
                auto key = XLookupKeysym(&ev.xkey, 0);
                if (key == KeySym_XK_Escape) {
                    result.canceled = true;
                    done = true;
                } else if ((key == KeySym_XK_Return || key == KeySym_XK_KP_Enter) &&
                           hasSelection && rectHasArea(selection)) {
                    result.ok = true;
                    done = true;
                }
                break;
            case EventButtonPress:
                if (ev.xbutton.button == 3) {
                    result.canceled = true;
                    done = true;
                    break;
                }
                if (ev.xbutton.button != 1) break;
                dragStartX = ev.xbutton.x;
                dragStartY = ev.xbutton.y;
                dragStartRect = selection;
                auto hit = hitTestRect(selection, ev.xbutton.x, ev.xbutton.y, 6);
                if (hasSelection && hit.edges != ResizeEdge.none) {
                    dragMode = DragMode.resizing;
                    resizeMask = hit.edges;
                } else if (hasSelection && hit.inside) {
                    dragMode = DragMode.moving;
                } else {
                    dragMode = DragMode.creating;
                    hasSelection = true;
                    selection = Rect(ev.xbutton.x, ev.xbutton.y, 0, 0);
                }
                break;
            case EventMotionNotify:
                if (dragMode == DragMode.none) break;
                int mx = clampInt(ev.xmotion.x, 0, screenW);
                int my = clampInt(ev.xmotion.y, 0, screenH);
                if (dragMode == DragMode.creating) {
                    selection = rectFromPointsClamped(dragStartX, dragStartY, mx, my, screenW, screenH);
                    hasSelection = rectHasArea(selection);
                } else if (dragMode == DragMode.moving) {
                    int dx = mx - dragStartX;
                    int dy = my - dragStartY;
                    auto moved = dragStartRect;
                    int maxX = screenW - dragStartRect.w;
                    int maxY = screenH - dragStartRect.h;
                    if (maxX < 0) maxX = 0;
                    if (maxY < 0) maxY = 0;
                    moved.x = clampInt(dragStartRect.x + dx, 0, maxX);
                    moved.y = clampInt(dragStartRect.y + dy, 0, maxY);
                    selection = clampToScreen(moved, screenW, screenH);
                } else if (dragMode == DragMode.resizing) {
                    int dx = mx - dragStartX;
                    int dy = my - dragStartY;
                    selection = applyResize(dragStartRect, resizeMask, dx, dy, screenW, screenH);
                }
                redraw = true;
                break;
            case EventButtonRelease:
                if (dragMode != DragMode.none && ev.xbutton.button == 1) {
                    dragMode = DragMode.none;
                    if (!rectHasArea(selection)) {
                        hasSelection = false;
                    }
                    redraw = true;
                }
                break;
            default:
                break;
        }

        if (redraw) {
            renderSelectionOverlay(dpy, overlay, gc, selection, hasSelection, screenW, screenH);
        }

        if (done) break;
    }

    if (result.ok) {
        selection = clampToScreen(selection, screenW, screenH);
        enforce(rectHasArea(selection), "Selection collapsed");
        result.rect = selection;
        result.capture = captureFromImage(bg, selection, rmi, gmi, bmi);
        auto copied = copyCaptureToClipboard(dpy, root, result.capture);
        if (!copied) {
            stderr.writeln("Warning: clipboard manager did not accept image data; saved file instead.");
        }
    }
    return result;
}

enum Mode { screen, window, region, portion }

struct Options {
    Mode   mode = Mode.screen;
    string displayStr;
    string outPath = "screenshot.bmp";
    bool   includeCursor = false;
    double delaySeconds = 0;

    c_ulong windowId = 0;
    string  windowTitle;
    bool    pickWindow = false;

    int rx, ry, rw, rh;
    bool regionSet = false;

    bool listWindows = false;
}

void parseRegion(string spec, ref Options opt) {
    // spec: x,y,w,h
    auto parts = spec.splitter(',').array;
    enforce(parts.length == 4, "--region must be x,y,w,h");
    opt.rx = to!int(parts[0]);
    opt.ry = to!int(parts[1]);
    opt.rw = to!int(parts[2]);
    opt.rh = to!int(parts[3]);
    opt.regionSet = true;
}

void printWindows(Display* dpy, Window root) {
    writeln("Top-level windows:");
    foreach (w; topLevelWindows(dpy, root)) {
        auto name = getWindowName(dpy, w);
        Rect r = getWindowRect(dpy, w, root);
        writefln("  0x%016x  (%7d x %7d @ %6d,%6d)  %s",
                 cast(ulong)w, r.w, r.h, r.x, r.y, name.length ? name : "<unnamed>");
    }
}

int main(string[] args) {
    Options opt;
    auto helpMsg = getopt(args,
    "screen",{
        opt.mode = Mode.screen;
    },
    "region",{
        opt.mode = Mode.region;
    },
    "window",{
        opt.mode = Mode.window;
    },
    "portion",{
        opt.mode = Mode.portion;
    },

    "display",      &opt.displayStr,
    "o|output",     &opt.outPath,
    "include-cursor", &opt.includeCursor,
    "delay",        &opt.delaySeconds,
    "window-id",    &opt.windowId,
    "window-title", &opt.windowTitle,
    "pick-window",  &opt.pickWindow,
    "bounds", (string s) { parseRegion(s, opt); },
    "list-windows", &opt.listWindows
);

if (helpMsg.helpWanted) {
    defaultGetoptPrinter("X11 screenshot utility\n", helpMsg.options);
    writeln("\nExamples:");
    writeln("  ./screenshot --screen -o screen.bmp");
    writeln("  ./screenshot --region --bounds=100,200,800,600 -o cut.bmp");
    writeln("  ./screenshot --window --window-title='Firefox' -o ff.bmp");
    writeln("  ./screenshot --window --pick-window -o clicked.bmp");
    writeln("  ./screenshot --portion -o portion.bmp");
    writeln("\nPortion mode freezes the display, lets you adjust a rectangle,");
    writeln("and copies the confirmed selection to the clipboard (Enter) or cancels (Esc).");
    return 0;
}

    // open display
    const(char)* dname = opt.displayStr.length ? opt.displayStr.toStringz() : null;
    auto dpy = XOpenDisplay(dname);
    enforce(dpy !is null, "Failed to open X display");

    scope(exit) XCloseDisplay(dpy);

    Window root = XDefaultRootWindow(dpy);
    enforce(root != 0, "Failed to get root window");

    // root size via XGetGeometry (no macros required)
    int rx, ry; uint rw, rh, bw, depth;
    enforce(XGetGeometry(dpy, root, &root, &rx, &ry, &rw, &rh, &bw, &depth) != 0,
            "XGetGeometry failed on root");
    const int screenW = cast(int)rw;
    const int screenH = cast(int)rh;

    if (opt.listWindows) {
        printWindows(dpy, root);
        return 0;
    }

    if (opt.delaySeconds > 0) {
        import core.thread : Thread;
        import core.time : dur;
        Thread.sleep(dur!"msecs"(cast(long)(opt.delaySeconds * 1000)));
    }

    Rect cap;
    Capture img;
    bool captureReady = false;
    final switch (opt.mode) {
        case Mode.screen:
            cap = Rect(0, 0, screenW, screenH);
            break;
        case Mode.region:
            enforce(opt.regionSet, "--region required for mode=region");
            cap = clampToScreen(Rect(opt.rx, opt.ry, opt.rw, opt.rh), screenW, screenH);
            enforce(cap.w > 0 && cap.h > 0, "Region outside screen");
            break;
        case Mode.window:
            Window target = 0;
            if (opt.windowId != 0) {
                target = cast(Window)opt.windowId;
            } else if (opt.windowTitle.length) {
                target = findWindowByTitle(dpy, root, opt.windowTitle);
                enforce(target != 0, "No window title containing `" ~ opt.windowTitle ~ "` found");
            } else if (opt.pickWindow) {
                writeln("Click on a window to capture…");
                target = pickWindowByClick(dpy, root);
            } else {
                enforce(false, "For mode=window, provide --window-id, --window-title, or --pick-window");
            }
            enforce(target != 0, "Invalid window");

            auto wr = getWindowRect(dpy, target, root);
            cap = clampToScreen(wr, screenW, screenH);
            enforce(cap.w > 0 && cap.h > 0, "Window has empty/invalid geometry on screen");
            break;
        case Mode.portion:
            auto portion = selectPortion(dpy, root, screenW, screenH, cast(int)depth);
            if (!portion.ok) {
                if (portion.canceled) {
                    writeln("Selection canceled");
                    return 1;
                }
                enforce(false, "Interactive selection failed");
            }
            cap = portion.rect;
            img = portion.capture;
            captureReady = true;
            break;
    }

    if (!captureReady) {
        img = grabRGB(dpy, root, cap);
    }

    if (opt.includeCursor) {
        overlayCursor(dpy, cap, img.rgb);
    }

    string outs = opt.outPath.length ? opt.outPath : "screenshot.bmp";
    if (outs.extension.toLower() != ".bmp")
        outs ~= ".bmp";

    writeBMP(outs, img.width, img.height, img.rgb);
    writeln("Saved ", outs, "  (", img.width, "×", img.height, ")");
    return 0;
}
