"""Generates the allin wordmark SVG and the app icon. Run: python3 Branding/make_logo.py

The in-app wordmark is drawn in SwiftUI (BrandWordmark) with the same geometry, so it adapts
to light and dark mode; keep the two in sync when changing proportions."""
import sys, pathlib
import cairosvg

ROOT = pathlib.Path(__file__).resolve().parent.parent
INK, PAPER, RED = "#1A1714", "#F4F1EA", "#FF5A36"
RED_LIGHT = "#D2401F"
W = 56          # stroke width
XH = 230        # x-height (outer)
ASC = 330       # ascender height (outer)
GAP = 46        # space between letters (outer edges)
R = (XH - W) / 2

def wordmark(fg, accent):
    base, x = ASC, 0.0          # baseline y (outer), cursor at outer left
    top_x, top_a = base - XH + W / 2, W / 2
    bot = base - W / 2
    parts = []
    line = lambda d, c: parts.append(f'<path d="{d}" stroke="{c}"/>')
    # a: bowl + stem
    cx = x + W / 2 + R; cy = base - XH / 2
    parts.append(f'<circle cx="{cx}" cy="{cy}" r="{R}" stroke="{fg}"/>')
    line(f"M{cx+R},{top_x} V{bot}", fg); x = cx + R + W / 2 + GAP
    # l, l
    for _ in range(2):
        sx = x + W / 2; line(f"M{sx},{top_a} V{bot}", fg); x = sx + W / 2 + GAP
    # i (accent dot)
    sx = x + W / 2; line(f"M{sx},{top_x} V{bot}", fg)
    parts.append(f'<circle cx="{sx}" cy="{top_a}" r="{W*0.62}" fill="{accent}" stroke="none"/>')
    x = sx + W / 2 + GAP
    # n
    sx = x + W / 2; yc = top_x + R
    line(f"M{sx},{bot} V{yc} A{R},{R} 0 0 1 {sx+2*R},{yc} V{bot}", fg)
    width = sx + 2 * R + W / 2
    g = (f'<g fill="none" stroke-width="{W}" stroke-linecap="round" '
         f'stroke-linejoin="round">{"".join(parts)}</g>')
    return g, width, ASC

def svg(inner, w, h, bg=None):
    rect = f'<rect width="100%" height="100%" fill="{bg}"/>' if bg else ""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" '
            f'width="{w}" height="{h}">{rect}{inner}</svg>')

def placed(fg, accent, size, frac):
    g, w, h = wordmark(fg, accent)
    s = size * frac / w
    tx, ty = (size - w * s) / 2, (size - h * s) / 2 + h * s * 0.06
    return f'<g transform="translate({tx},{ty}) scale({s})">{g}</g>'

def main():
    g, w, h = wordmark(INK, RED_LIGHT)
    pad = W * 0.7
    mark = svg(f'<g transform="translate({pad},{pad})">{g}</g>', w + 2 * pad, h + 2 * pad)
    icon = svg(placed(PAPER, RED, 1024, 0.70), 1024, 1024, INK)
    (ROOT / "Branding/allin-wordmark.svg").write_text(mark)
    (ROOT / "Branding/allin-appicon.svg").write_text(icon)
    out = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "GymSwift/Assets.xcassets"
    cairosvg.svg2png(bytestring=icon.encode(), write_to=str(out / "AppIcon.appiconset/AppIcon.png"))

if __name__ == "__main__":
    main()
