"""Select a source color without changing the compositor cursor to an eyedropper."""
from io import BytesIO
import math
from pathlib import Path
import subprocess

from PIL import Image
import gi
gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
gi.require_version("GdkPixbuf", "2.0")
gi.require_version("GtkLayerShell", "0.1")
from gi.repository import Gdk, GdkPixbuf, GLib, Gtk, GtkLayerShell as Layer


def decode(source):
    with Image.open(source) as image:
        rgb = image.convert("RGB")
        return GdkPixbuf.Pixbuf.new_from_bytes(GLib.Bytes.new(rgb.tobytes()),
            GdkPixbuf.Colorspace.RGB, False, 8, rgb.width, rgb.height, 3 * rgb.width)


def screenshot():
    # Never store desktop contents on disk.
    png = subprocess.run(["grim", "-t", "ppm", "-"], capture_output=True, check=True, timeout=6).stdout
    return decode(BytesIO(png))


def wallpaper(state):
    for key in ("path", "thumb"):
        path = state.get(key)
        if path and Path(path).is_file():
            try:
                return decode(path)
            except OSError:
                continue
    return None


class Picker:
    def __init__(self, state):
        if not Layer.is_supported():
            raise ValueError("The picker needs a Wayland layer-shell session.")
        self.wall = wallpaper(state)
        self.screen = None
        self.result = None
        self.x = self.y = None
        self.window = Gtk.Window()
        Layer.init_for_window(self.window)
        Layer.set_namespace(self.window, "wallpaper-accent")
        Layer.set_layer(self.window, Layer.Layer.OVERLAY)
        Layer.set_keyboard_mode(self.window, Layer.KeyboardMode.EXCLUSIVE)
        Layer.set_exclusive_zone(self.window, -1)
        for edge in (Layer.Edge.LEFT, Layer.Edge.RIGHT, Layer.Edge.TOP, Layer.Edge.BOTTOM):
            Layer.set_anchor(self.window, edge, True)
        self.area = Gtk.DrawingArea()
        self.area.add_events(Gdk.EventMask.POINTER_MOTION_MASK | Gdk.EventMask.BUTTON_PRESS_MASK |
                             Gdk.EventMask.ENTER_NOTIFY_MASK)
        self.area.connect("draw", self.draw)
        self.area.connect("motion-notify-event", self.move)
        self.area.connect("enter-notify-event", self.move)
        self.area.connect("button-press-event", self.click)
        self.window.add(self.area)
        self.window.connect("key-press-event", self.key)
        self.window.connect("destroy", Gtk.main_quit)
        self.set_image(self.wall if self.wall else self.capture())

    def capture(self):
        if self.screen is None:
            self.screen = screenshot()
        return self.screen

    def set_image(self, image):
        self.image = image
        self.pixels = image.get_pixels()
        self.area.queue_draw()

    def layout(self):
        w, h = self.area.get_allocated_width(), self.area.get_allocated_height()
        iw, ih = self.image.get_width(), self.image.get_height()
        scale = min(w / iw, h / ih)
        return scale, (w - iw * scale) / 2, (h - ih * scale) / 2

    def sample(self):
        if self.x is None:
            return None
        scale, left, top = self.layout()
        x, y = math.floor((self.x-left)/scale), math.floor((self.y-top)/scale)
        if not (0 <= x < self.image.get_width() and 0 <= y < self.image.get_height()):
            return None
        i = y * self.image.get_rowstride() + x * self.image.get_n_channels()
        return self.pixels[i:i+3]

    def move(self, area, event):
        self.x, self.y = event.x, event.y
        area.queue_draw()

    def choose(self):
        rgb = self.sample()
        if rgb is not None:
            self.result = "#" + rgb.hex()
            self.window.destroy()

    def click(self, area, event):
        self.move(area, event)
        if event.button == 1:
            self.choose()
        elif event.button == 3:
            self.window.destroy()
        return True

    def key(self, window, event):
        if event.keyval == Gdk.KEY_Escape:
            window.destroy()
        elif event.keyval in (Gdk.KEY_Return, Gdk.KEY_KP_Enter):
            self.choose()
        elif event.keyval in (Gdk.KEY_Tab, Gdk.KEY_ISO_Left_Tab) and self.wall and self.screen:
            self.set_image(self.screen if self.image is self.wall else self.wall)
        return True

    def draw(self, area, cr):
        w, h = area.get_allocated_width(), area.get_allocated_height()
        scale, left, top = self.layout()
        cr.set_source_rgb(.06, .06, .07)
        cr.paint()
        cr.save()
        cr.translate(left, top)
        cr.scale(scale, scale)
        Gdk.cairo_set_source_pixbuf(cr, self.image, 0, 0)
        cr.paint()
        cr.restore()
        rgb = self.sample()
        mode = "Wallpaper" if self.image is self.wall else "Screen"
        other = "Tab  Screen" if self.image is self.wall else "Tab  Wallpaper"
        label = mode + "    " + ("#" + rgb.hex().upper() if rgb else "Move onto image")
        label += "      Click or Enter to apply" + ("      " + other if self.wall and self.screen else "") + "      Esc  Cancel"
        cr.select_font_face("Inter")
        cr.set_font_size(15)
        width = cr.text_extents(label).width + 74
        x = (w - width) / 2
        y = 22 if self.y is not None and self.y > h - 100 else h - 72
        cr.set_source_rgba(.055, .055, .065, .94)
        cr.set_line_width(48)
        cr.set_line_cap(1)
        cr.move_to(x+24, y+24)
        cr.line_to(x+width-24, y+24)
        cr.stroke()
        if rgb:
            cr.arc(x+25, y+24, 12, 0, 2*math.pi)
            cr.set_source_rgb(*(v / 255 for v in rgb))
            cr.fill_preserve()
            cr.set_source_rgba(1, 1, 1, .55)
            cr.set_line_width(1)
            cr.stroke()
        cr.set_source_rgb(1, 1, 1)
        cr.move_to(x+48, y+29)
        cr.show_text(label)

    def run(self):
        # Capture before showing the overlay so Tab samples the original screen.
        try:
            self.capture()
        except (OSError, subprocess.SubprocessError):
            if not self.wall:
                raise
        self.window.show_all()
        self.area.get_window().set_cursor(Gdk.Cursor.new_from_name(self.window.get_display(), "default"))
        Gtk.main()
        Gdk.Display.get_default().sync()
        return self.result
