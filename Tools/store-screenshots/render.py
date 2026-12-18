#!/usr/bin/env python3
"""Make App Store screenshots for Bowerbird: a serif headline on a flat
Bower teal background over a framed app screen that runs off the bottom edge.

Reads the raw simulator captures in Docs/review/screenshots/ and writes framed
versions, at the exact pixel size App Store Connect accepts, to
Docs/review/store/<device>/. Rendered with headless Google Chrome so the type
is the system serif (New York) and SF Pro.

    python3 Tools/store-screenshots/render.py
"""
import html
import pathlib
import struct
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
RAW = ROOT / "Docs/review/screenshots"
OUT = ROOT / "Docs/review/store"
ICON = ROOT / "Bowerbird/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

TEAL = "#0E6B5C"
SAND = "#EDE6D8"
CREAM = "#F4F2EE"
INK = "#14312B"

# Output size for each device slot.
SIZES = {
    "iphone": (1206, 2622),   # 6.3" iPhone, iPhone 18 Pro simulator
    "ipad": (2064, 2752),     # 13" iPad, iPad Pro 13-inch (M5) simulator
    "inner": (2853, 2007),    # iPhone Duo inner screen
    "outer": (1398, 2034),    # iPhone Duo outer screen
    "mac": (1440, 900),       # Mac, window captures at 1x shown pixel for pixel
}

# (device, output name, raw capture or None for a text-only card, headline, line under it).
# In a headline, "\n" is a line break and *word* is set in italics.
SHOTS = [
    ("iphone", "01-home", "iphone/1-home.png", "Everything worth\nkeeping, *one\nquestion away*", "Save in a tap. No folders, no filing."),
    ("iphone", "02-ask", "iphone/2-ask.png", "Just *ask*", "Get an answer from your saves, in plain words."),
    ("iphone", "03-read", "iphone/3-read.png", "It reads what\nyou *save*", "Text in photos and PDFs, read on this device."),
    ("iphone", "04-reminders", "iphone/4-reminders.png", "Never miss a\n*return date*", "Dates in your saves become reminders."),
    ("iphone", "05-library", "iphone/5-library.png", "Sorted *for you*", "Suggested collections, never required."),
    ("iphone", "06-share", "iphone/6-share-sheet.png+iphone/6-share-card.png", "Save from\n*any app*", "Share a photo, link or file to Bowerbird."),
    ("iphone", "07-devices", "@devices", "On every\n*device*", "iPhone, iPad and Mac, synced through your own iCloud."),
    ("iphone", "08-private", None, "Private by\n*construction*", ""),

    ("ipad", "01-home", "ipad/1-home.png", "Everything worth keeping,\n*one question away*", "Save in a tap. No folders, no filing."),
    ("ipad", "02-read", "ipad/3-read.png", "It reads what you *save*", "Text in photos and PDFs, read on this device."),
    ("ipad", "03-reminders", "ipad/4-reminders.png", "Never miss a *return date*", "Dates in your saves become reminders."),
    ("ipad", "04-library", "ipad/5-library.png", "Sorted *for you*", "Suggested collections, never required."),
    ("ipad", "05-devices", "@devices", "On every *device*", "iPhone, iPad and Mac, synced through your own iCloud."),
    ("ipad", "06-private", None, "Private by\n*construction*", ""),

    ("inner", "01-home", "duo/inner-1-home.png", "Everything worth keeping, *one question away*", "Save in a tap. No folders, no filing."),
    ("inner", "02-read", "duo/inner-2-read.png", "It reads what you *save*", "Text in photos and PDFs, read on this device."),
    ("inner", "03-library", "duo/inner-3-library.png", "Sorted *for you*", "Suggested collections, never required."),
    ("outer", "04-outer-home", "duo/outer-1-home.png", "Folded or\n*open*", "A layout for each screen."),
    ("outer", "05-outer-ask", "duo/outer-2-ask.png", "Just *ask*", "Get an answer from your saves, in plain words."),
    ("outer", "06-outer-reminders", "duo/outer-3-reminders.png", "Never miss a\n*return date*", "Dates in your saves become reminders."),
    ("outer", "07-devices", "@devices", "On every\n*device*", "iPhone, iPad and Mac, synced through your own iCloud."),
    ("outer", "08-private", None, "Private by\n*construction*", ""),

    # Mac: window captures from `screencapture -o -l<window>` (Debug build,
    # sample vault). A second capture after "+" is floated over the first.
    ("mac", "01-home", "mac/1-home.png", "Everything worth keeping, *one question away*", "Save in a click. No folders, no filing."),
    ("mac", "02-ask", "mac/2-ask.png", "Just *ask*", "Find any save in plain words, and see the text read from it."),
    ("mac", "03-library", "mac/3-library.png", "Sorted *for you*", "Suggested collections, never required."),
    ("mac", "04-quicksave", "mac/4-home-behind-quicksave.png+mac/4-quicksave.png", "Save from *anywhere*", "Quick save from the menu bar or \u2325\u2318V: the clipboard, a screenshot, a file."),
    ("mac", "05-devices", "@devices", "On every *device*", "iPhone, iPad and Mac, synced through your own iCloud."),
    ("mac", "06-private", None, "Private by *construction*", ""),
]

PRIVATE_POINTS = [
    "Read on your device",
    "No account, no server, no cloud AI",
    "Syncs with your own iCloud",
    "Face ID for IDs and documents",
    "Free. No ads, no tracking",
]

MAC_PRIVATE_POINTS = [p.replace("Face ID", "Touch ID") for p in PRIVATE_POINTS]

PAGE = """<!DOCTYPE html>
<html><head><meta charset="utf-8"><style>
  html, body {{ margin: 0; width: {w}px; height: {h}px; overflow: hidden; background: {bg}; }}
  body {{ position: relative; color: {ink}; font-family: -apple-system, "SF Pro Text", system-ui, sans-serif; }}
  .text {{ position: absolute; left: {pad}px; top: {top}px; right: {pad}px; }}
  h1 {{ margin: 0; font-family: "New York", ui-serif, Georgia, serif; font-weight: 500;
        font-size: {head}px; line-height: 1.04; letter-spacing: -0.02em; }}
  h1 em {{ font-style: italic; font-weight: 400; }}
  p.sub {{ margin: {gap}px 0 0; font-size: {sub}px; line-height: 1.3; opacity: 0.82; }}
  ul {{ margin: {list_gap}px 0 0; padding: 0; list-style: none; }}
  li {{ font-size: {li}px; line-height: 1.25; padding: {li_pad}px 0; border-top: {rule}px solid rgba(20, 49, 43, 0.22); }}
  li:last-child {{ border-bottom: {rule}px solid rgba(20, 49, 43, 0.22); }}
  .icon {{ display: block; width: {icon}px; height: {icon}px; border-radius: {icon_r}px; margin-bottom: {icon_gap}px;
           box-shadow: 0 12px 30px rgba(20, 49, 43, 0.18); }}
  .mark {{ position: absolute; left: {pad}px; bottom: {pad}px; font-family: "New York", ui-serif, serif;
           font-size: {mark}px; font-style: italic; opacity: 0.7; }}
  .device {{ position: absolute; left: {dev_left}px; top: {dev_top}px; padding: {bezel}px; background: #0B0D0C;
             border-radius: {outer_radius}px; box-shadow: 0 {shadow}px {shadow2}px rgba(0, 0, 0, 0.30); }}
  .device img {{ display: block; width: {shot_w}px; height: {shot_h}px; border-radius: {inner_radius}px; }}
  .window {{ position: absolute; display: block; filter: drop-shadow(0 18px 40px rgba(0, 0, 0, 0.35)); }}
</style></head><body>
  <div class="text">{icon_html}<h1>{headline}</h1>{sub_html}{list_html}</div>
  {device_html}{mark_html}
</body></html>"""


def layout(kind, w, h, raw_w, raw_h):
    """Type sizes and device placement. The device runs off the bottom edge."""
    if kind == "iphone":
        L = dict(pad=96, top=170, head=112, sub=44, gap=30, shot_w=900, bezel=24, inner_radius=120)
    elif kind == "outer":
        L = dict(pad=110, top=170, head=128, sub=48, gap=30, shot_w=1000, bezel=26, inner_radius=96)
    elif kind == "ipad":
        L = dict(pad=150, top=190, head=136, sub=54, gap=34, shot_w=1640, bezel=30, inner_radius=60)
    elif kind == "mac":
        L = dict(pad=130, top=70, head=60, sub=24, gap=14, shot_w=raw_w, bezel=0, inner_radius=0)
    else:  # inner, landscape
        L = dict(pad=170, top=150, head=118, sub=50, gap=26, shot_w=2280, bezel=32, inner_radius=70)
    L["shot_h"] = round(L["shot_w"] * raw_h / raw_w)
    L["dev_left"] = round((w - L["shot_w"]) / 2 - L["bezel"])
    L.update(li=round(L["sub"] * 1.25), li_pad=round(L["sub"] * 0.62), list_gap=L["head"] // 2, rule=3,
             mark=round(L["sub"] * 1.1), shadow=40, shadow2=100)
    return L


def png_size(path):
    """Pixel width and height from a PNG header."""
    with open(path, "rb") as f:
        return struct.unpack(">II", f.read(24)[16:24])


def mac_html(raw, L, w):
    """The main window centred under the text, running off the bottom edge,
    with an optional second window floated over its lower right."""
    main_raw, *extra = raw.split("+")
    mw, mh = png_size(RAW / main_raw)
    left = (w - mw) // 2
    parts = [f'<img class="window" style="left:{left}px; top:{L["dev_top"]}px; width:{mw}px; height:{mh}px" '
             f'src="{(RAW / main_raw).as_uri()}">']
    for e in extra:
        ew, eh = png_size(RAW / e)
        parts.append(f'<img class="window" style="left:{left + mw - ew - 150}px; top:{L["dev_top"] + 260}px; '
                     f'width:{ew}px; height:{eh}px" src="{(RAW / e).as_uri()}">')
    return "".join(parts)


def floated_html(raw, L, w):
    """A phone or tablet screen with an optional sheet cropped from a second
    capture floated over its lower part, as wide as the device."""
    main_raw, *extra = raw.split("+")
    parts = [f'<div class="device"><img src="{(RAW / main_raw).as_uri()}"></div>']
    for e in extra:
        ew, eh = png_size(RAW / e)
        fw = L["shot_w"] + 2 * L["bezel"]
        fh = round(fw * eh / ew)
        top = L["dev_top"] + L["bezel"] + round(L["shot_h"] * 0.64)
        parts.append(f'<img class="window" style="left:{(w - fw) // 2}px; top:{top}px; width:{fw}px; '
                     f'height:{fh}px" src="{(RAW / e).as_uri()}">')
    return "".join(parts)


# The cross-device card: the Mac window at the back, the iPad over its lower
# left and the iPhone over its lower right, all from the sample vault.
DEVICES_RAW = {"mac": "mac/1-home.png", "ipad": "ipad/5-library.png", "iphone": "iphone/2-ask.png"}

# Per canvas shape, as fractions of the canvas width: Mac window width, iPad and
# iPhone screen widths, and how far down the Mac window each device starts.
DEVICES_LAYOUT = {
    "tall": dict(mac_w=0.94, ipad_w=0.66, ipad_x=0.03, ipad_dy=0.78, phone_w=0.48, phone_x=0.47, phone_dy=0.58),
    "portrait": dict(mac_w=0.92, ipad_w=0.50, ipad_x=0.04, ipad_dy=0.40, phone_w=0.30, phone_x=0.66, phone_dy=0.26),
    "landscape": dict(mac_w=0.60, ipad_w=0.22, ipad_x=0.11, ipad_dy=0.30, phone_w=0.12, phone_x=0.73, phone_dy=0.22),
}


def framed(src, x, y, shot_w, shot_h, bezel, radius):
    """A device bezel around a screen capture, positioned absolutely."""
    return (f'<div class="device" style="left:{x}px; top:{y}px; padding:{bezel}px; border-radius:{radius + bezel}px">'
            f'<img src="{src.as_uri()}" style="width:{shot_w}px; height:{shot_h}px; border-radius:{radius}px"></div>')


def devices_html(L, w, h):
    shape = "landscape" if w > h else "tall" if h > 1.6 * w else "portrait"
    F = DEVICES_LAYOUT[shape]
    top = L["dev_top"]
    mrw, mrh = png_size(RAW / DEVICES_RAW["mac"])
    mw = round(w * F["mac_w"]); mh = round(mw * mrh / mrw)
    mx = (w - mw) // 2
    parts = [f'<img class="window" style="left:{mx}px; top:{top}px; width:{mw}px; height:{mh}px" '
             f'src="{(RAW / DEVICES_RAW["mac"]).as_uri()}">']
    iw_raw, ih_raw = png_size(RAW / DEVICES_RAW["ipad"])
    iw = round(w * F["ipad_w"]); ih = round(iw * ih_raw / iw_raw)
    parts.append(framed(RAW / DEVICES_RAW["ipad"], round(w * F["ipad_x"]), top + round(mh * F["ipad_dy"]),
                        iw, ih, max(6, round(iw * 0.02)), round(iw * 0.04)))
    pw_raw, ph_raw = png_size(RAW / DEVICES_RAW["iphone"])
    pw = round(w * F["phone_w"]); ph = round(pw * ph_raw / pw_raw)
    parts.append(framed(RAW / DEVICES_RAW["iphone"], round(w * F["phone_x"]), top + round(mh * F["phone_dy"]),
                        pw, ph, max(5, round(pw * 0.027)), round(pw * 0.135)))
    return "".join(parts)


def headline_html(text):
    out = []
    for i, part in enumerate(html.escape(text).split("*")):
        out.append(f"<em>{part}</em>" if i % 2 else part)
    return "".join(out).replace("\n", "<br>")


def main():
    with tempfile.TemporaryDirectory() as tmp:
        for i, (kind, name, raw, headline, sub) in enumerate(SHOTS):
            w, h = SIZES[kind]
            out_dir = OUT / ("duo" if kind in ("inner", "outer") else kind)
            out_dir.mkdir(parents=True, exist_ok=True)
            real_raw = raw and not raw.startswith("@")
            raw_w, raw_h = png_size(RAW / raw.split("+")[0]) if kind == "mac" and real_raw else SIZES[kind]
            L = layout(kind, w, h, raw_w, raw_h)
            lines = headline.count("\n") + 1
            text_bottom = L["top"] + lines * L["head"] * 1.04 + (L["gap"] + L["sub"] * 1.3 if sub else 0)
            L["dev_top"] = round(text_bottom + L["head"] * 0.62)
            L["outer_radius"] = L["inner_radius"] + L["bezel"]
            if raw == "@devices":
                device_html = devices_html(L, w, h)
                list_html, mark_html, bg, ink = "", "", TEAL, CREAM
            elif raw and kind == "mac":
                device_html = mac_html(raw, L, w)
                list_html, mark_html, bg, ink = "", "", TEAL, CREAM
            elif raw:
                device_html = floated_html(raw, L, w)
                list_html, mark_html, bg, ink = "", "", TEAL, CREAM
            else:
                device_html = ""
                L.update(head=round(L["head"] * 1.35), li=round(L["sub"] * 1.45), li_pad=round(L["sub"] * 0.85),
                         top=round(h * 0.14), list_gap=round(L["head"] * 0.8))
                if kind == "mac":  # landscape and short: tighter, so the list clears the mark
                    L.update(head=72, li=30, li_pad=14, top=80, list_gap=44)
                points = MAC_PRIVATE_POINTS if kind == "mac" else PRIVATE_POINTS
                list_html = "<ul>" + "".join(f"<li>{p}</li>" for p in points) + "</ul>"
                mark_html = '<div class="mark">Bowerbird</div>'
                bg, ink = SAND, INK
            icon = L["head"] * 1.5
            L.update(icon=round(icon), icon_r=round(icon * 0.225), icon_gap=round(L["head"] * 0.5))
            icon_html = "" if raw else f'<img class="icon" src="{ICON.as_uri()}">'
            sub_html = f'<p class="sub">{html.escape(sub)}</p>' if sub else ""
            page = pathlib.Path(tmp) / f"{i}-{name}.html"
            page.write_text(PAGE.format(w=w, h=h, bg=bg, ink=ink, headline=headline_html(headline),
                                        sub_html=sub_html, list_html=list_html, device_html=device_html,
                                        mark_html=mark_html, icon_html=icon_html, **L))
            out = out_dir / f"{name}.png"
            subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                            "--force-device-scale-factor=1", f"--window-size={w},{h}",
                            "--allow-file-access-from-files", f"--screenshot={out}", page.as_uri()],
                           check=True, capture_output=True)
            print(out.relative_to(ROOT))


if __name__ == "__main__":
    main()
