#!/usr/bin/env python3
"""Read a reference picture the way a builder needs it, then check the build against it.

  python3 reference.py sheet   ref.jpg [--crop x0,y0,x1,y1] [--grid 24] [--out sheet.png]
  python3 reference.py compare ref.jpg render.png [--out compare.png]

sheet    prints the colour plan (how much is dark, which hue owns the picture, what
         the accent is) and a palette ready to paste into StudKit, and draws a page
         with a numbered grid for measuring proportions and a blocked-out version.
compare  prints the same numbers for both pictures and what to change, and puts
         them side by side in full, in three greys, and as colour bars.

Crop to the subject first when the picture has phone chrome, borders or captions.
Needs Pillow and numpy.
"""
import argparse, colorsys, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HUES = ["red", "orange", "yellow", "lime", "green", "mint", "cyan", "azure", "blue", "violet", "magenta", "rose"]


def load(path, crop=None):
    im = Image.open(path).convert("RGB")
    if crop:
        x0, y0, x1, y1 = [float(v) for v in crop.split(",")]
        if max(x0, y0, x1, y1) <= 1:  # fractions of the picture
            w, h = im.size
            x0, y0, x1, y1 = x0 * w, y0 * h, x1 * w, y1 * h
        im = im.crop((int(x0), int(y0), int(x1), int(y1)))
    return im


def small(im, side=170):
    k = side / max(im.size)
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)


def oklab(rgb):
    c = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    lms = c @ np.array([[.4122214708, .2119034982, .0883024619], [.5363325363, .6806995451, .2817188376], [.0514459929, .1073969566, .6299787005]])
    lms = np.cbrt(lms)
    return lms @ np.array([[.2104542553, 1.9779984951, .0259040371], [.7936177850, -2.4285922050, .7827717662], [-.0040720468, .4505937099, -.8086757660]])


def clusters(px, k=9, seed=3):
    """k-means in a space where distance matches what the eye sees"""
    lab = oklab(px)
    lab = lab * np.array([1, 1.6, 1.6])  # small colourful areas matter more than small light changes
    rng = np.random.default_rng(seed)
    centres = [lab[rng.integers(len(lab))]]
    for _ in range(k - 1):
        d = np.min([((lab - c) ** 2).sum(1) for c in centres], axis=0)
        centres.append(lab[rng.choice(len(lab), p=d / d.sum())])
    centres = np.array(centres)
    for _ in range(24):
        near = ((lab[:, None] - centres[None]) ** 2).sum(2).argmin(1)
        for i in range(k):
            if (near == i).any():
                centres[i] = lab[near == i].mean(0)
    out = []
    for i in range(k):
        hit = near == i
        if hit.any():
            out.append((hit.mean(), px[hit].mean(0)))
    return sorted(out, key=lambda c: -c[0])


def hexof(c):
    return "#%02X%02X%02X" % tuple(int(round(v * 255)) for v in c)


def plan(im):
    px = np.asarray(small(im), float).reshape(-1, 3) / 255
    mx, mn = px.max(1), px.min(1)
    v, s = mx, (mx - mn) / np.maximum(mx, 1e-6)
    h = np.array([colorsys.rgb_to_hsv(*p)[0] for p in px])
    weight = v * s * ((s > .15) & (v > .10))
    total = weight.sum() + 1e-9
    # the 75-degree window holding the most colour is the hue that owns the picture
    fine, _ = np.histogram(h, bins=72, range=(0, 1), weights=weight)
    window = np.array([np.take(fine, range(i, i + 15), mode="wrap").sum() for i in range(72)])
    start = int(window.argmax())
    inside = np.take(fine, range(start, start + 15), mode="wrap")
    centre = ((start + (inside * np.arange(15)).sum() / max(inside.sum(), 1e-9) + .5) / 72) % 1
    away = np.abs(((h - centre + .5) % 1) - .5)
    accent = weight * (away > .25)
    fine2, _ = np.histogram(h, bins=36, range=(0, 1), weights=accent)
    return {
        "dark": float((v < .25).mean()), "mid": float(((v >= .25) & (v < .65)).mean()), "light": float((v >= .65).mean()),
        "owner": centre, "owner_share": float(window.max() / total),
        "accent": (int(fine2.argmax()) + .5) / 36, "accent_share": float(accent.sum() / total),
        "saturation": float(s[v > .1].mean()) if (v > .1).any() else 0.0,
    }


def name(hue):
    return HUES[int(round(hue * 12)) % 12]


def scheme(p):
    if p["accent_share"] >= .38:
        return "two opposite lights on greyed blocks"
    if p["owner_share"] >= .85:
        return "one hue owns the place, with a small opposite accent"
    return "a main hue, answered by its opposite"


def describe(p):
    return (f"dark {p['dark']:.0%}  middle {p['mid']:.0%}  light {p['light']:.0%}   |   {name(p['owner'])} ({p['owner'] * 360:.0f} deg) owns {p['owner_share']:.0%} of the colour, "
            f"far side of the wheel {p['accent_share']:.0%} (mostly {name(p['accent'])})   |   saturation {p['saturation']:.2f}")


def roles(cl, p):
    """label clusters by the job they could do in a build"""
    out, used = [], set()
    hsv = [colorsys.rgb_to_hsv(*c) for _, c in cl]
    dist = lambda a, b: abs(((a - b + .5) % 1) - .5)
    order = sorted(range(len(cl)), key=lambda i: hsv[i][2])
    tag = {}
    tag[order[0]] = "deepest shade"
    tag[order[-1]] = "brightest light"
    colourful = [i for i in range(len(cl)) if i not in tag and hsv[i][1] * hsv[i][2] > .12]
    far = [i for i in colourful if dist(hsv[i][0], p["owner"]) > .2]
    if far:
        tag[max(far, key=lambda i: hsv[i][1] * hsv[i][2])] = "accent"
    rest = [i for i in range(len(cl)) if i not in tag]
    if rest:
        tag[rest[0]] = "main"
    for i in rest[1:]:
        tag[i] = "support"
    return [(share, c, tag[i]) for i, (share, c) in enumerate(cl)]


def font(size):
    for f in ("DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "arialbd.ttf"):
        try:
            return ImageFont.truetype(f, size)
        except OSError:
            pass
    return ImageFont.load_default()


def fit(im, w, h):
    k = min(w / im.width, h / im.height)
    return im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)


def bars(d, cl, x, y, w, h, f, labels=True):
    at = x
    for share, c, *role in cl:
        step = max(2, w * share)
        d.rectangle([at, y, at + step, y + h], fill=tuple(int(v * 255) for v in c))
        at += step


def sheet(args):
    im = load(args.image, args.crop)
    p = plan(im)
    px = np.asarray(small(im), float).reshape(-1, 3) / 255
    cl = roles(clusters(px), p)
    print(describe(p))
    print("colour plan:", scheme(p))
    print("\npalette (share of the picture, possible job):")
    for share, c, role in cl:
        print(f"  {hexof(c)}  {share:5.1%}  {role}")
    print("\nThese are lit colours. For blocks, use the middle of a surface, not its shadow or highlight,")
    print("and let StudKit make the other four shades:\n")
    print("palette = {")
    for i, (share, c, role) in enumerate(cl):
        if role not in ("deepest shade", "brightest light"):
            print(f'\t{role.replace(" ", "")}{i} = "{hexof(c)}", -- {share:.0%}')
    print("}")
    view = fit(im, 900, 1100)
    n = args.grid
    cell = view.width / n
    rows = int(np.ceil(view.height / cell))
    pad = 34
    page = Image.new("RGB", (pad * 3 + view.width * 2, pad * 2 + view.height + 90), "#15171f")
    page.paste(view, (pad, pad))
    d, f = ImageDraw.Draw(page, "RGBA"), font(13)
    for i in range(n + 1):
        x = pad + i * cell
        d.line([x, pad, x, pad + view.height], fill=(255, 255, 255, 150 if i % 4 == 0 else 60))
        if i % 2 == 0:
            d.text((x, pad - 9), str(i), font=f, fill="white", anchor="mm")
    for j in range(rows + 1):
        y = pad + view.height - j * cell  # count up from the ground
        if y >= pad - 1:
            d.line([pad, y, pad + view.width, y], fill=(255, 255, 255, 150 if j % 4 == 0 else 60))
            if j % 2 == 0:
                d.text((pad - 16, y), str(j), font=f, fill="white", anchor="mm")
    tiny = im.resize((n, max(1, round(n * im.height / im.width))), Image.BOX)
    page.paste(tiny.resize(view.size, Image.NEAREST), (pad * 2 + view.width, pad))
    bars(d, cl, pad, pad * 1.4 + view.height, page.width - pad * 2, 50, f)
    page.save(args.out or "sheet.png")
    print(f"\nwrote {args.out or 'sheet.png'}: grid counts across from the left and up from the bottom, 1 square = 1/{n} of the width")


def greys(im):
    g = np.asarray(small(im, 420).convert("L"), float)
    # squint test: blur away detail, keep three values
    out = np.digitize(g, [64, 150])
    return Image.fromarray(np.choose(out, [18, 110, 235]).astype("uint8")).convert("RGB")


def compare(args):
    a, b = load(args.image, args.crop), load(args.render)
    pa, pb = plan(a), plan(b)
    print("reference:", describe(pa))
    print("build:    ", describe(pb))
    print("colour plan to match:", scheme(pa), "\n")
    notes = []
    for key, low, high in (("dark", "too bright overall: more shade, lower ambient", "too dark: lift ambient or add light"),
                           ("light", "not enough bright area: widen the light pools or the sky", "blown out: fewer or dimmer bright surfaces")):
        diff = pb[key] - pa[key]
        if abs(diff) > .12:
            notes.append(f"{key} area {pb[key]:.0%} against {pa[key]:.0%}: {low if diff < 0 else high}")
    d = abs(((pa["owner"] - pb["owner"] + .5) % 1) - .5)
    pair = pa["accent_share"] >= .38 and pb["accent_share"] >= .3  # with two lights, either may lead
    if d > .08 and not pair:
        notes.append(f"the build is mostly {name(pb['owner'])}, the reference {name(pa['owner'])}: change the biggest surfaces or the haze colour first")
    if pb["owner_share"] < pa["owner_share"] - .15:
        notes.append("too many hues share the picture: pull stray families toward the main hue")
    if pb["accent_share"] > pa["accent_share"] + .1:
        notes.append("the accent covers too much: keep it for one or two things")
    elif pb["accent_share"] < pa["accent_share"] * .45 and pa["accent_share"] > .02:
        notes.append(f"the accent is missing: add a little {name(pa['accent'])}")
    if abs(pb["saturation"] - pa["saturation"]) > .15:
        notes.append("saturation " + ("too high: grey the walls, keep colour for lights and cloth" if pb["saturation"] > pa["saturation"] else "too low: push the base colours, not the grade"))
    print("\n".join("- " + n for n in notes) or "colour plan matches. Now compare shapes: silhouette, proportions, how small the smallest block is")
    H = 620
    page_w = 0
    cols = []
    for im in (a, b):
        big = fit(im, 900, H)
        grey = greys(im).resize(big.size, Image.LANCZOS)
        px = np.asarray(small(im), float).reshape(-1, 3) / 255
        cols.append((big, grey, clusters(px)))
        page_w += big.width + 24
    page = Image.new("RGB", (page_w + 24, H * 2 + 130), "#15171f")
    d, f = ImageDraw.Draw(page), font(18)
    x = 24
    for (big, grey, cl), label in zip(cols, ("reference", "build")):
        d.text((x, 14), label, font=f, fill="white")
        page.paste(big, (x, 44)); page.paste(grey, (x, 56 + H))
        bars(d, cl, x, 68 + H * 2, big.width, 44, f)
        x += big.width + 24
    page.save(args.out or "compare.png")
    print(f"\nwrote {args.out or 'compare.png'}")


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("sheet"); s.add_argument("image"); s.add_argument("--grid", type=int, default=24)
    c = sub.add_parser("compare"); c.add_argument("image"); c.add_argument("render")
    for q in (s, c):
        q.add_argument("--crop"); q.add_argument("--out")
    a = ap.parse_args()
    sheet(a) if a.cmd == "sheet" else compare(a)
