"""Draws the nieGRAMotny profile art (logo, avatar, banner, background).
Run from the project root:  python itch/source/make_profile_art.py
Font: BoldPixels by YukiPixels (CC BY-SA 4.0), see CREDITS.md."""
from PIL import Image, ImageDraw, ImageFont

OUT = "itch/profile/"
FONT = ImageFont.truetype("assets/BoldPixels.ttf", 32)
PAPER, LINE, MARGIN = (244, 236, 216), (184, 206, 220), (222, 120, 108)
INK, RED = (43, 52, 92), (204, 52, 40)
OUTLINE, KEY_TOP, KEY_SIDE, KEY_SHINE, KEY_TEXT = (36, 26, 20), (242, 128, 38), (158, 69, 28), (255, 190, 104), (255, 246, 226)
RULE = 16


def text_mask(text):
    box = FONT.getbbox(text)
    mask = Image.new("1", (box[2], 44))
    draw = ImageDraw.Draw(mask)
    draw.fontmode = "1"
    draw.text((0, 0), text, font=FONT, fill=1)
    return mask


def put_text(img, xy, text, colour, scale=1):
    mask = text_mask(text)
    mask = mask.resize((mask.width * scale, mask.height * scale), Image.NEAREST)
    img.paste(colour, (xy[0], xy[1], xy[0] + mask.width, xy[1] + mask.height), mask)
    return mask.width


def ink_box(text):
    return text_mask(text).getbbox()


def put_key(img, x, y, letter, size=28, scale=1):
    """An arcade key; (x, y) is its top left corner."""
    d = ImageDraw.Draw(img)
    depth = max(3, size // 7)
    d.rectangle((x + 1, y, x + size - 2, y + size + depth - 1), fill=OUTLINE)
    d.rectangle((x, y + 1, x + size - 1, y + size + depth - 2), fill=OUTLINE)
    d.rectangle((x + 1, y + size - 2, x + size - 2, y + size + depth - 2), fill=KEY_SIDE)
    d.rectangle((x + 1, y + 1, x + size - 2, y + size - 2), fill=KEY_TOP)
    d.line((x + 2, y + 1, x + size - 3, y + 1), fill=KEY_SHINE)
    d.line((x + 1, y + 2, x + 1, y + size - 4), fill=KEY_SHINE)
    b = [v * scale for v in ink_box(letter)]
    at = (x + (size - (b[2] - b[0])) // 2 - b[0], y + (size - (b[3] - b[1])) // 2 - b[1])
    put_text(img, (at[0], at[1] + scale), letter, KEY_SIDE, scale)
    put_text(img, (at[0], at[1] - scale // 2), letter, KEY_TEXT, scale)


def squiggle(img, x0, x1, y):
    d = ImageDraw.Draw(img)
    wave = (0, 1, 2, 2, 1, 0, -1, -1)
    for x in range(x0, x1):
        dy = wave[(x - x0) % len(wave)]
        d.rectangle((x, y + dy, x, y + dy + 1), fill=RED)


def paper(w, h, first_rule=10, margin=None):
    img = Image.new("RGB", (w, h), PAPER)
    d = ImageDraw.Draw(img)
    for y in range(first_rule, h, RULE):
        d.line((0, y, w, y), fill=LINE)
    if margin is not None:
        d.line((margin, 0, margin, h), fill=MARGIN)
    return img


def wordmark(img, x, y):
    """Returns the x where it ends. (x, y): left edge, top of the keys."""
    nie, otny = ink_box("nie"), ink_box("otny")
    base = y + 25                       # baseline shared by ink and keys
    cap = ink_box("n")[3]
    start = x
    put_text(img, (x - nie[0], base - cap), "nie", INK)
    x += nie[2] - nie[0] + 5
    squiggle(img, start, x - 5, base + 5)
    for letter in "GRAM":
        put_key(img, x, y, letter)
        x += 30
    x += 3
    put_text(img, (x - otny[0], base - cap), "otny", INK)
    end = x + otny[2] - otny[0]
    squiggle(img, x, end, base + 11)
    return end


def small_text(img, xy, text, colour):
    font = ImageFont.truetype("assets/BoldPixels.ttf", 16)
    mask = Image.new("1", (font.getbbox(text)[2], 22))
    d = ImageDraw.Draw(mask)
    d.fontmode = "1"
    d.text((0, 0), text, font=font, fill=1)
    img.paste(colour, (xy[0], xy[1], xy[0] + mask.width, xy[1] + mask.height), mask)
    return mask.width


def portrait():
    """The author's avatar without its flat background, back on its own 160x160 pixel grid."""
    src = Image.open("itch/source/avatar-original.jpg").convert("RGB")
    small = Image.new("RGB", (160, 160))
    for y in range(160):
        for x in range(160):
            small.putpixel((x, y), src.getpixel((int(x * 2.5 + 1.25), int(y * 2.5 + 1.25))))
    small = small.quantize(128, dither=Image.Dither.NONE).convert("RGB")
    key = (255, 0, 255)
    for corner in ((0, 0), (159, 0), (0, 159), (159, 159)):
        ImageDraw.floodfill(small, corner, key, thresh=40)
    cut = small.convert("RGBA")
    pixels = cut.load()
    for y in range(160):
        for x in range(160):
            if pixels[x, y][:3] == key:
                pixels[x, y] = (0, 0, 0, 0)
    return cut


def save(img, name, scale):
    img.resize((img.width * scale, img.height * scale), Image.NEAREST).save(OUT + name, optimize=True)


def main():
    probe = Image.new("RGB", (400, 60))
    width = wordmark(probe, 0, 8)

    # banner 960x320: the wordmark at 3x, the author at 2x, standing on the bottom edge
    img = paper(320, 107, 10, 12)
    end = wordmark(img, 16, 38)
    small_text(img, (end - 24, 18), "ort.!", RED)
    img = img.resize((960, 321), Image.NEAREST).crop((0, 0, 960, 320))
    man = portrait()
    man = man.crop(man.getbbox())
    man = man.resize((man.width * 2, man.height * 2), Image.NEAREST)
    img.paste(man, (960 - man.width - 6, 320 - man.height), man)
    save(img, "banner.png", 1)

    # logo, transparent
    big = Image.new("RGB", (width + 12, 50), (255, 0, 255))
    wordmark(big, 6, 6)
    logo = big.convert("RGBA")
    pixels = logo.load()
    for y in range(logo.height):
        for px in range(logo.width):
            if pixels[px, y][:3] == (255, 0, 255):
                pixels[px, y] = (0, 0, 0, 0)
    save(logo, "logo.png", 4)

    # avatar: the same picture as on the author's social media
    Image.open("itch/source/avatar-original.jpg").save(OUT + "avatar.png", optimize=True)

    # small key icon, spare
    img = paper(64, 64, 14, 6)
    put_key(img, 11, 4, "G", 44, 2)
    squiggle(img, 11, 55, 58)
    save(img, "icon-g.png", 8)

    # seamless background tile
    save(paper(32, 32, 10), "background.png", 2)


main()
