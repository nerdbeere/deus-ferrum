"""Makes all files of the logo: python3 tools/make_logo.py

The source of the head is `brand/emblem.svg`, and the letters are Teko Bold. From these it makes:

- The iron logo, for large sizes. Each part has two pictures with the same size: cold iron, and
  the embers in it (`..._embers.webp`). The game and the website show the embers over the iron
  and let them flicker.
- The flat logo (SVG), for small sizes and for one that has to scale.

Needs numpy, scipy, Pillow and fontTools. Run tools/make_boot_picture.gd afterwards.
`emblem-mono.svg` is drawn by hand.
"""

import re
import shutil
from pathlib import Path

import numpy as np
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
BRAND, GAME = ROOT / "brand", ROOT / "game/ui"
SOOT, EMBER, WHITE_HEAT = "#0b0a0c", "#ff6a1a", "#ffc46b"
NAME = "DEUS FERRUM"
# Between two letters, in hundredths of the height of a capital. All lengths of letters use it.
TRACKING = 4
# Around the letters, so that their glow has space.
MARGIN = 14
# Pixels for each of these units, before the picture gets its final size.
DETAIL = 4

random = np.random.default_rng(7)


def rgb(text):
    return np.array([int(text[i : i + 2], 16) for i in (1, 3, 5)]) / 255


def blur(field, size):
    return ndimage.gaussian_filter(field, size)


def noise(shape, size):
    field = blur(random.standard_normal(shape), size)
    return field / field.std()


def directed(height):
    """How much light a surface gets from a direction."""
    down, right = np.gradient(height)
    normal = np.stack([-right, -down, np.full(height.shape, 0.85)], -1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    return lambda *way: np.clip(normal @ (np.array(way) / np.linalg.norm(way)), 0, 1)


def tinted(field, color):
    return field[..., None] * rgb(color)


# ------------------------------------------------------------------------- files


def save(name, iron, solid, lit, size):
    """Writes cold iron, and what the embers add to it. `solid` is where the iron is."""
    iron = np.clip(iron, 0, 1)
    height, width = solid.shape
    # The glow ends before the edge of the picture.
    edge = lambda count: np.clip(np.minimum(np.arange(count), np.arange(count)[::-1]) / (count * 0.03), 0, 1)
    light = np.clip(lit, 0, 1) * (edge(height)[:, None] * edge(width))[..., None]
    strength = light.max(-1)
    color = light / np.maximum(strength, 1e-4)[..., None]
    for suffix, colors, alpha in [("", iron, solid), ("_embers", color, strength)]:
        # Colors are weighted by their alpha, or the edges would get the color of the background.
        layers = [colors[..., i] * alpha for i in range(3)] + [alpha]
        small = [np.asarray(Image.fromarray(layer.astype("float32")).resize(size, Image.LANCZOS)) for layer in layers]
        alpha = np.clip(small[3], 0, 1)
        picture = np.stack([np.clip(layer / np.maximum(alpha, 1e-3), 0, 1) for layer in small[:3]] + [alpha], -1)
        file = BRAND / f"{name}{suffix}.webp"
        Image.fromarray((picture * 255 + 0.5).astype("uint8")).save(file, quality=90, alpha_quality=95, method=6)
        shutil.copy(file, GAME)


def stacked(name, parts, size):
    """A finished picture with embers. `parts` are names of pictures, their places and widths."""
    picture = np.zeros((size[1], size[0], 4))
    for part, (x, y), width in parts:
        for suffix in ["", "_embers"]:
            layer = Image.open(BRAND / f"{part}{suffix}.webp").convert("RGBA")
            layer = layer.resize((width, round(layer.height * width / layer.width)), Image.LANCZOS)
            whole = Image.new("RGBA", size)
            whole.paste(layer, (x, y))
            layer = np.asarray(whole) / 255
            under, over = picture[..., 3:], layer[..., 3:]
            alpha = over + under * (1 - over)
            # Embers are light: they do not cover what is below.
            stays = 1 if suffix else 1 - over
            color = (layer[..., :3] * over + picture[..., :3] * under * stays) / np.maximum(alpha, 1e-3)
            picture = np.concatenate([np.clip(color, 0, 1), alpha], -1)
    Image.fromarray((picture * 255 + 0.5).astype("uint8")).save(BRAND / f"{name}.webp", quality=92, method=6)


# ----------------------------------------------------------------------- letters


class Letters:
    def __init__(self, file):
        self.font = TTFont(file)
        self.glyphs = self.font.getGlyphSet()
        self.names = self.font.getBestCmap()
        self.scale = 100 / self.font["OS/2"].sCapHeight

    def path(self, text):
        """The outline as SVG, with the capitals from y = 0 to 100, and its width."""
        parts, x = [], 0
        for letter in text:
            glyph = self.glyphs[self.names[ord(letter)]]
            pen = SVGPathPen(self.glyphs, ntos=lambda value: f"{value:g}")
            glyph.draw(pen)
            if pen.getCommands():
                parts.append(f'<path transform="translate({x:.2f} 100) scale({self.scale:.5f} {-self.scale:.5f})" d="{pen.getCommands()}"/>')
            x += glyph.width * self.scale + TRACKING
        return "".join(parts), x - TRACKING

    def mask(self, text):
        """Where the letters are, from 0 to 1."""
        zoom = DETAIL * 2
        width = self.path(text)[1]
        size = (round((width + 2 * MARGIN) * zoom), round((100 + 2 * MARGIN) * zoom))
        image = Image.new("L", size)
        x = 0
        for letter in text:
            glyph = self.glyphs[self.names[ord(letter)]]
            outlines = Outlines(self.glyphs)
            glyph.draw(outlines)
            # Outlines can overlap. Holes turn the other way round.
            winding = np.zeros(size[::-1], int)
            for outline in outlines.done:
                one = Image.new("1", size)
                points = [((MARGIN + x + px * self.scale) * zoom, (MARGIN + 100 - py * self.scale) * zoom) for px, py in outline]
                ImageDraw.Draw(one).polygon(points, fill=1)
                area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1]))
                winding += np.asarray(one) * (1 if area > 0 else -1)
            image.paste(255, mask=Image.fromarray(winding != 0))
            x += glyph.width * self.scale + TRACKING
        return np.asarray(image.resize((size[0] // 2, size[1] // 2), Image.LANCZOS), float) / 255


class Outlines(SVGPathPen):
    """The outlines of a glyph as polygons."""

    def __init__(self, glyphs):
        super().__init__(glyphs)
        self.done = []

    def _moveTo(self, point):
        self.done.append([point])

    def _lineTo(self, point):
        self.done[-1].append(point)

    def _curveToOne(self, a, b, c):
        start = self.done[-1][-1]
        for t in np.linspace(0, 1, 13)[1:]:
            s = 1 - t
            self.done[-1].append(tuple(s**3 * start[i] + 3 * s * s * t * a[i] + 3 * s * t * t * b[i] + t**3 * c[i] for i in (0, 1)))

    def _qCurveToOne(self, a, b):
        start = self.done[-1][-1]
        for t in np.linspace(0, 1, 13)[1:]:
            s = 1 - t
            self.done[-1].append(tuple(s * s * start[i] + 2 * s * t * a[i] + t * t * b[i] for i in (0, 1)))

    def _closePath(self):
        pass


def cracks(shape, seed=4, width=1.6, between=85):
    """Cracks from the upper and the lower edge of the letters, which branch and get thinner."""
    own = np.random.default_rng(seed)
    image = Image.new("L", (shape[1], shape[0]))
    draw = ImageDraw.Draw(image)

    def run(x, y, angle, width, count):
        for step in range(count):
            turned = angle + (1 if step % 2 else -1) * own.uniform(0.35, 0.95)
            length = own.uniform(6, 12) * DETAIL
            way, side = np.array([np.cos(turned), np.sin(turned)]), np.array([-np.sin(turned), np.cos(turned)])
            a, b = np.array([x, y]), np.array([x, y]) + way * length
            wide, thin = side * width * (1 - step / count) * DETAIL, side * width * (1 - (step + 1) / count) * DETAIL
            draw.polygon([tuple(point) for point in (a + wide, b + thin, b - thin, a - wide)], fill=255)
            if width > 0.8 and own.random() < 0.5:
                run(*b, angle + own.choice([-1, 1]) * own.uniform(0.7, 1.2), width * 0.5, 4)
            x, y = b

    x = (MARGIN + 20) * DETAIL
    while x < shape[1] - MARGIN * DETAIL:
        is_above = own.random() < 0.5
        y = (MARGIN - 2 if is_above else MARGIN + 102) * DETAIL
        run(x, y, (1.57 if is_above else -1.57) + own.uniform(-0.5, 0.5), width * own.uniform(0.8, 1.2), 8)
        x += between * DETAIL * own.uniform(0.75, 1.25)
    return np.asarray(image, float) / 255


def iron_letters(name, text, width):
    solid = LETTERS.mask(text)
    shape, bevel = solid.shape, 6 * DETAIL
    inside = ndimage.distance_transform_edt(solid > 0.5)
    plate = np.clip((inside - bevel * 0.8) / (bevel * 0.4), 0, 1)
    height = blur(np.minimum(inside, bevel) * 1.05, 1.2)
    height += 0.55 * plate * (noise(shape, 9) * 2.2 + noise(shape, 3.5) * 0.5) + noise(shape, 1.3) * 0.14
    hot = blur(cracks(shape), 0.9) * solid
    height -= blur(hot, 3) * 12
    light = directed(height)
    key = light(-0.45, -0.8, 0.55)
    down = (np.mgrid[0 : shape[0], 0 : shape[1]][0] / DETAIL - MARGIN) / 100

    rust = np.clip(noise(shape, 14) * 0.5 + noise(shape, 3) * 0.4 - 0.35, 0, 1) * 0.5
    metal = tinted(1 - rust, "#5d5c66") + tinted(rust, "#6b3a1e")
    metal *= 1 - ((noise(shape, 1.8) > 1.9) * plate * 0.45)[..., None]
    iron = metal * ((0.16 + 1.3 * key) * (1.08 - 0.38 * np.clip(down, 0, 1)))[..., None]
    iron += tinted(light(-0.3, -0.55, 0.95) ** 18 * 0.34, "#cfd3e0")
    worn = np.exp(-(((inside - bevel) / (0.55 * DETAIL)) ** 2)) * np.clip(noise(shape, 5) * 0.5 + 0.5, 0, 1)
    iron += tinted(worn * (0.2 + 0.5 * key), "#e8dfd0")
    fall, right = np.gradient(blur(solid, 3))
    rim = np.exp(-(((inside - 0.8 * DETAIL) / (0.6 * DETAIL)) ** 2)) * np.clip((right * 0.5 + fall * 0.87) / 0.12, 0, 1)
    iron += tinted(rim * 0.55, "#d5d8e2")
    iron = iron * (1 - np.clip(hot * 1.6, 0, 1))[..., None] + tinted(hot, "#1c0b06")

    # The fire in the cracks, its light on the metal, and the light of a fire below the letters.
    heart = np.clip(blur(hot, 2.2) * 2.2 - 1, 0, 1)
    lit = tinted(hot, "#ff5d12") + heart[..., None] * (rgb(WHITE_HEAT) - rgb("#ff5d12"))
    below = light(0.15, 0.95, 0.25) ** 1.6 * 0.55 * np.clip(0.15 + down, 0, 1.2) * (1 - plate * 0.7)
    lit += tinted((blur(hot, 9) * 0.75 + below) * solid, "#ff4f10")
    lit += tinted(blur(hot, 20) * 0.5 * (1 - solid), "#ff4a10")
    save(name, iron, solid, lit, (width, round(width * shape[0] / shape[1])))


# -------------------------------------------------------------------------- head


def iron_head(name, size):
    side = size * 2
    source = (BRAND / "emblem.svg").read_text(encoding="utf-8")
    numbers, colors = Image.new("I", (side, side)), [SOOT]
    draw = ImageDraw.Draw(numbers)
    places = [np.eye(3)]
    for part in re.finditer(r'<g transform="([^"]+)">|</g>|<path ([^>]+)/>', source):
        if part[1]:
            place = places[-1]
            for kind, values in re.findall(r"(translate|scale)\(([^)]+)\)", part[1]):
                values = [float(value) for value in values.split()]
                x, y = values[0], values[-1]
                place = place @ np.array([[1, 0, x], [0, 1, y], [0, 0, 1]] if kind == "translate" else [[x, 0, 0], [0, y, 0], [0, 0, 1]])
            places.append(place)
        elif part[2]:
            points = [[*map(float, point.split()), 1] for point in re.search(r'\bd="M([^"]+)Z"', part[2])[1].split("L")]
            points = [tuple((places[-1] @ point)[:2] * side / 512) for point in points]
            colors.append(re.search(r'fill="(#\w+)"', part[2])[1])
            draw.polygon(points, fill=len(colors) - 1)
            stroke = float(re.search(r'stroke-width="([\d.]+)"', part[2])[1]) * places[-1][0, 0]
            if stroke > 2:
                draw.line(points + points[:2], fill=len(colors) - 1, width=round(stroke * side / 512), joint="curve")
        else:
            places.pop()
    numbers = np.asarray(numbers)
    shape, unit = numbers.shape, side / 1400
    flat = np.array([rgb(color) for color in colors])
    # What a part is made of: 0 nothing, 1 brass, 2 iron, 3 fire.
    fire = {EMBER, WHITE_HEAT, "#8a2c08"}
    kinds = np.array([0 if color == SOOT else 3 if color in fire else 1 if rgb(color)[0] > rgb(color)[2] * 1.5 else 2 for color in colors])[numbers]
    flat = flat[numbers]
    solid = (numbers > 0).astype(float)
    is_metal, hot = (kinds == 1) | (kinds == 2), (kinds == 3).astype(float)

    def to_border(field):
        border = np.zeros(shape, bool)
        border[:, 1:] |= field[:, 1:] != field[:, :-1]
        border[1:] |= field[1:] != field[:-1]
        return ndimage.distance_transform_edt(~border)

    part, facet, bevel = to_border(kinds), to_border(numbers), 6.5 * unit
    inner = np.clip((part - bevel * 0.7) / (bevel * 0.5), 0, 1)
    height = blur(np.minimum(part, bevel) * 0.8 + np.minimum(facet, 3 * unit) * 0.3, 1.1)
    height += 0.33 * inner * (noise(shape, 7 * unit) * 2 + noise(shape, 3 * unit) * 0.5) + noise(shape, 1.3) * 0.09
    height -= blur(hot, 3) * 5
    light = directed(height)
    key = light(-0.45, -0.8, 0.55) / 0.513
    bright = flat.mean(-1)

    metal = np.where((kinds == 1)[..., None], flat * [0.72, 0.66, 0.66], flat * 1.02 + 0.008)
    rust = np.clip(noise(shape, 14 * unit) * 0.5 + noise(shape, 3 * unit) * 0.4 - 0.4, 0, 1) * 0.55
    metal = metal * (1 - rust)[..., None] + tinted(rust * (0.25 + bright), "#6b3a1e")
    metal *= 1 - ((noise(shape, 1.8) > 2.1) * inner * 0.35)[..., None]
    metal *= 1 - (np.clip(1 - part / (20 * unit), 0, 1) * 0.3 * np.clip(noise(shape, 8 * unit) * 0.5 + 0.6, 0, 1))[..., None]
    iron = metal * (0.3 + 0.8 * key)[..., None] + tinted(light(-0.3, -0.55, 0.95) ** 18 * 0.2 * (0.4 + bright), "#cfd3e0")
    worn = np.exp(-(((facet - 1.2) / (1.5 * unit)) ** 2)) * np.clip(noise(shape, 6 * unit) * 0.5 + 0.45, 0, 1)
    iron += tinted(worn * (0.25 + 0.25 * key) * 0.85 * (0.3 + bright), "#dfe2ea")
    iron = np.where(is_metal[..., None], iron, np.where((hot > 0)[..., None], rgb("#1c0b06"), rgb(SOOT)))

    down = np.mgrid[0:side, 0:side][0] / side
    below = light(0.15, 0.95, 0.25) ** 1.6 * 0.45 * np.clip(down * 1.3 - 0.1, 0, 1) * (1 - inner * 0.7)
    lit = tinted((blur(hot, 7 * unit) * 0.55 + blur(hot, 26 * unit) * 0.6 + below) * is_metal, "#ff4f10")
    heart = np.clip(ndimage.distance_transform_edt(hot) / (8 * unit), 0, 1)[..., None]
    flame = rgb("#e23c06") * (1 - heart) + rgb("#ff8a2a") * heart
    flame = np.where((flat == rgb(WHITE_HEAT)).all(-1)[..., None], rgb("#ffcb78"), flame)
    within = np.maximum(blur(hot, 1.5 * unit), 0.01)
    flame = np.stack([blur(flame[..., i] * hot, 1.5 * unit) / within for i in range(3)], -1)
    lit += flame * hot[..., None] + tinted(blur(hot, 30 * unit) * 0.3 * (1 - is_metal) * (1 - hot), "#ff4a10")
    save(name, iron, solid, lit, (size, size))


# ------------------------------------------------------------------------- flat


def flat_files():
    """The same logo in plain areas."""
    emblem = (BRAND / "emblem.svg").read_text(encoding="utf-8")
    shutil.copy(BRAND / "emblem.svg", GAME)
    drawing = re.search(r"<svg[^>]+>(.+)</svg>", emblem, re.S)[1]
    steel = (
        '<defs><linearGradient id="iron" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="0" y2="100">'
        '<stop offset="0" stop-color="#c3c6cf"/><stop offset=".54" stop-color="#9497a2"/><stop offset=".54" stop-color="#6d6f7a"/>'
        '<stop offset=".93" stop-color="#4c4d57"/><stop offset=".93" stop-color="#ff6a1a"/></linearGradient></defs>'
    )

    def words(text, x, y, width):
        # The gradient belongs to the units of the letters, which each path turns upside down.
        outline, whole = LETTERS.path(text)
        zoom = width / whole
        outline = re.sub(r"<path", '<path fill="url(#iron)"', outline)
        upright = f'gradientTransform="translate(0 {100 / LETTERS.scale:.2f}) scale({1 / LETTERS.scale:.5f} {-1 / LETTERS.scale:.5f})" x1'
        defs.add(steel.replace("x1", upright, 1))
        return f'<g transform="translate({x:.1f} {y:.1f}) scale({zoom:.4f})">{outline}</g>', 100 * zoom

    def write(name, width, height, body):
        size = f'viewBox="0 0 {width} {height}" width="{width}" height="{height}"'
        (BRAND / f"{name}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" {size}>{"".join(defs)}{body}</svg>\n', encoding="utf-8", newline="")

    defs = set()
    write("wordmark", 1200, round(1200 * 100 / LETTERS.path(NAME)[1]) + 4, words(NAME, 0, 2, 1200)[0])
    letters = LETTERS.path("FERRUM")[1]
    second, tall = words("FERRUM", 50, 0, 620)
    first = words("DEUS", 360 - LETTERS.path("DEUS")[1] * 310 / letters, 545, LETTERS.path("DEUS")[1] * 620 / letters)[0]
    second = words("FERRUM", 50, 545 + tall * 1.16, 620)[0]
    write("logo", 720, round(545 + tall * 2.16 + 24), f'<g transform="translate(104 10)">{drawing}</g>{first}{second}')
    wide = 1000 / LETTERS.path(NAME)[1] * 100
    write("logo-wide", 1540, 512, f'<g transform="translate(-10 0)">{drawing}</g>{words(NAME, 510, 256 - wide / 2, 1000)[0]}')

    # The head in the icon is larger. Only the drawing changes, not its frame.
    icon = (BRAND / "icon.svg").read_text(encoding="utf-8")
    old = re.search(r'(<g transform="translate\(256 254\)[^"]*">).*?(</g></g><path fill="none")', icon, re.S)
    icon = icon.replace(old[0], old[1] + drawing + old[2])
    (BRAND / "icon.svg").write_text(icon, encoding="utf-8", newline="")
    (ROOT / "icon.svg").write_text(icon.replace('width="512" height="512">', 'width="256" height="256">', 1), encoding="utf-8", newline="")


if __name__ == "__main__":
    LETTERS = Letters(BRAND / "letters/Teko-Bold.ttf")
    flat_files()
    iron_letters("wordmark", NAME, 1600)
    iron_head("emblem", 1024)
    stacked("logo-wide", [("emblem", (0, 0), 512), ("wordmark", (500, 148), 1060)], (1580, 512))
    for line, text in enumerate(["DEUS", "FERRUM"]):
        iron_letters(f"line_{line}", text, 1000)
    lines = [Image.open(BRAND / f"line_{line}.webp").size for line in (0, 1)]
    # Both lines get letters of the same size.
    units = [LETTERS.path(text)[1] + 2 * MARGIN for text in ("DEUS", "FERRUM")]
    widths = [round(1120 * unit / units[1]) for unit in units]
    tall = widths[1] * lines[1][1] / lines[1][0]
    step = tall * 112 / (100 + 2 * MARGIN)
    top = 1000 - round(tall * MARGIN / (100 + 2 * MARGIN)) + 20
    stacked("logo", [("emblem", (88, 0), 1024), ("line_0", ((1200 - widths[0]) // 2, top), widths[0]), ("line_1", (40, round(top + step)), widths[1])], (1200, round(top + step + tall)))
    for folder in (BRAND, GAME):
        for file in folder.glob("line_*.webp"):
            file.unlink()
