"""Builds itch/wklejki.html: every itch.io field with a copy button. Run from the project root."""
import html, pathlib
root = pathlib.Path("itch"); base = pathlib.Path(".").resolve()
desc = (root / "game/description.html").read_text(encoding="utf8")
bio = (root / "profile/bio.html").read_text(encoding="utf8")
n = 0

def text(label, value, note=""):
    return f'<div class="row"><div><b>{label}</b><small>{note}</small></div><code>{html.escape(value)}</code><button data-t="{html.escape(value)}">Kopiuj</button></div>'

def rich(label, value, note):
    return f'<div class="row"><div><b>{label}</b><small>{note}</small></div><details><summary>podgląd</summary><div class="rich">{value}</div></details><button data-h="{html.escape(value)}">Kopiuj</button></div>'

def pick(label, value, note=""):
    return f'<div class="row"><div><b>{label}</b><small>{note}</small></div><span class="pick">{value}</span></div>'

def file(label, path, note=""):
    full = str(base / path); img = path.startswith("itch/")
    pic = f'<img src="{path[5:]}" alt="">' if img else ""
    return f'<div class="row"><div><b>{label}</b><small>{note}</small></div><code>{pic}{pathlib.PurePath(path).name}</code><button data-t="{html.escape(full)}">Kopiuj ścieżkę</button></div>'

def colour(label, value):
    return f'<div class="row"><div><b>{label}</b></div><code><i style="background:{value}"></i>{value}</code><button data-t="{value}">Kopiuj</button></div>'

def step(title, link, rows, intro=""):
    global n; n += 1
    a = f'<a href="{link}" target="_blank" rel="noopener">{link.replace("https://", "")}</a>' if link else ""
    return f'<section><h2><span>{n}</span>{title}</h2>{a}<p>{intro}</p>{"".join(rows)}</section>'

page = [
 step("Profil: nazwa, avatar, bio", "https://itch.io/user/settings", [
  text("Display name", "nieGRAMotny"),
  file("Avatar", "itch/profile/avatar.png"),
  rich("Bio / Profile", bio, "wklej w edytor, formatowanie zostanie")],
  "Nazwy pól mogą się trochę różnić."),
 step("Nowa gra: dane", "https://itch.io/game/new", [
  text("Title", "Bomb Defusal"), text("Project URL", "bomb-defusal"),
  text("Short description", "Step on every plate before the fuse runs out. The bomb is watching."),
  pick("Classification / Kind", "Games / HTML"), pick("Release status", "Released"),
  pick("Pricing", "No payments albo $0 or donate"),
  file("Cover image", "itch/game/cover.gif", "animowana; statyczna to cover.png")]),
 step("Nowa gra: pliki", "", [
  file("Web", "build/itch/BombDefusal-web.zip", "zaznacz: This file will be played in the browser"),
  file("Windows", "build/itch/BombDefusal-windows.zip", "zaznacz: Windows"),
  file("Linux", "build/itch/BombDefusal-linux.zip", "zaznacz: Linux"),
  text("Szerokość", "768"), text("Wysokość", "720"),
  pick("Embed options", "Fullscreen button: tak. Click to play: tak. Mobile friendly i SharedArrayBuffer: nie")]),
 step("Nowa gra: opis i szczegóły", "", [
  rich("Description", desc, "wklej w edytor, formatowanie zostanie"),
  file("Screenshot 1", "itch/game/gameplay.gif"), file("Screenshot 2", "itch/game/kaboom.gif"),
  file("Screenshot 3", "itch/game/screenshots/1-portal.png"), file("Screenshot 4", "itch/game/screenshots/2-danger.png"),
  file("Screenshot 5", "itch/game/screenshots/5-bombs.png"),
  pick("Genre", "Puzzle"), *[text("Tag", t) for t in ("Pixel Art", "2D", "Singleplayer", "Short", "Retro", "Arcade", "Cute", "Godot")],
  pick("Generative AI disclosure", "Yes: Graphics, Sound, Text &amp; Dialog, Code"),
  pick("Visibility", "Draft, a potem Save")]),
 step("Wygląd strony gry (Edit theme)", "", [
  file("Banner", "itch/game/banner.png"), file("Background", "itch/game/background.png", "powtarzane w obu kierunkach"),
  file("Embed background", "itch/game/embed-background.png"),
  colour("BG", "#1f1c19"), colour("BG2", "#2b2724"), colour("Text", "#ede8e3"), colour("Link", "#f8a04a"),
  colour("Button", "#f28026"), colour("Headers", "#f8d878"),
  text("Header font", "Pixelify Sans"), text("Font", "Atkinson Hyperlegible"), pick("Screenshots", "Sidebar")]),
 step("Wygląd profilu (Edit theme na Twoim profilu)", "", [
  file("Banner", "itch/profile/banner.png"), file("Background", "itch/profile/background.png", "powtarzane w obu kierunkach"),
  colour("BG", "#f4ecd8"), colour("BG2", "#fffaf0"), colour("Text i Headers", "#2b345c"), colour("Link", "#b0421a"), colour("Button", "#f28026")]),
]
(root / "wklejki.html").write_text('''<!doctype html><html lang="pl"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Wklejki na itch</title>
<style>*{box-sizing:border-box}body{margin:0;background:#f4ecd8;color:#2b345c;font:16px/1.45 system-ui,sans-serif}main{max-width:760px;margin:auto;padding:20px 14px 60px}
section{background:#fffaf0;border:1px solid #dccfae;margin:18px 0;padding:14px 18px}h1{margin:0}h2{margin:0 0 4px;font-size:20px}h2 span{color:#b0421a;margin-right:10px}p{margin:4px 0 8px}a{color:#b0421a}
.row{display:grid;grid-template-columns:170px minmax(0,1fr) auto;gap:12px;align-items:center;padding:8px 0;border-top:1px solid #ece2c8}small{display:block;opacity:.75}
code{font:14px ui-monospace,Consolas,monospace;overflow-wrap:anywhere;display:flex;align-items:center;gap:10px}img{height:44px;max-width:120px;object-fit:contain;image-rendering:pixelated}i{width:24px;height:24px;border:1px solid #0004}
button{font:inherit;font-weight:600;background:#f28026;color:#1f1409;border:0;border-radius:4px;padding:8px 12px;cursor:pointer;min-width:92px}button:focus-visible{outline:3px solid #2b345c}button.ok{background:#8fc27a}.rich{max-height:320px;overflow:auto;padding:0 8px}
@media(max-width:560px){.row{grid-template-columns:1fr auto}.row>div:first-child{grid-column:1/-1}}</style>
<main><h1>Wklejki na itch</h1><p>Idź od góry do dołu. Przy plikach skopiuj ścieżkę i wklej ją w pole „Nazwa pliku” w oknie wyboru. Kliknięte przyciski robią się zielone, więc widać, na czym stanąłeś.</p>'''
+ "".join(page) + '''</main><script>
document.addEventListener("click", async e => { const b = e.target.closest("button"); if (!b) return;
  const h = b.dataset.h, t = b.dataset.t; let ok = false;
  const old = () => { const f = ev => { ev.preventDefault(); if (h) ev.clipboardData.setData("text/html", h); ev.clipboardData.setData("text/plain", h || t); };
    document.addEventListener("copy", f); const r = document.execCommand("copy"); document.removeEventListener("copy", f); return r; };
  ok = old(); if (!ok) try { await navigator.clipboard.writeText(h || t); ok = true; } catch {}
  b.textContent = ok ? "Skopiowane" : "Nie udało się"; if (ok) b.classList.add("ok"); });
</script></html>''', encoding="utf8", newline="\n")
