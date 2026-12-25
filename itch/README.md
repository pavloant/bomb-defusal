# Zestaw na itch.io

Wszystko, co trzeba wkleić i wgrać. Najwygodniej: otwórz `wklejki.html`, tam każde pole ma
przycisk „Kopiuj”. Podgląd obu stron: otwórz `preview.html` w przeglądarce.
Teksty na strony są po angielsku, tak jak gra.

## 1. Strona gry

### Pola formularza

| Pole | Wartość |
| --- | --- |
| Title | Bomb Defusal |
| Project URL | `bomb-defusal` |
| Short description or tagline | Step on every plate before the fuse runs out. The bomb is watching. |
| Classification | Games |
| Kind of project | HTML |
| Release status | Released |
| Pricing | No payments albo $0 or donate (gra HTML może przyjmować tylko dobrowolne wpłaty) |
| Genre | Puzzle |
| Tags (maks. 10) | Pixel Art, 2D, Singleplayer, Short, Retro, Arcade, Cute, Godot |
| Description | treść `game/description.html` (w edytorze włącz widok HTML) |
| Generative AI disclosure | **Yes**: Graphics, Sound, Text & Dialog, Code |

**O polu AI:** kod, część grafiki, dźwięki, muzyka w grze i te teksty powstały z pomocą Claude'a,
więc prawdziwa odpowiedź to „Yes”. itch sam doda wtedy tag „AI Generated”. Przy grach itch nie grozi
usunięciem z wyników za brak odpowiedzi, ale fałszywa może usunąć stronę z wyszukiwarki.
Jeśli zmienisz to pole, zmień też zdanie o AI na końcu opisu.

### Pliki do wgrania

Leżą w `build/itch/`.

| Plik | Oznacz jako |
| --- | --- |
| `BombDefusal-web.zip` | This file will be played in the browser |
| `BombDefusal-windows.zip` | Windows |
| `BombDefusal-linux.zip` | Linux |

### Embed options

- Embed in page, 768 x 720
- Fullscreen button: tak
- Mobile friendly: dopiero po sprawdzeniu gry na telefonie
- SharedArrayBuffer support: nie
- Click to play: zostaw włączone (przeglądarka włącza dźwięk dopiero po kliknięciu)

### Grafiki

| Plik | Gdzie |
| --- | --- |
| `game/cover.gif` (animowana) albo `game/cover.png` | Cover image, 630 x 500 |
| `game/gameplay.gif`, `game/kaboom.gif` | Screenshots, jako pierwsze |
| `game/screenshots/1..5` | Screenshots; itch poleca 3-5 obrazów razem, więc wybierz np. oba GIF-y oraz 1, 2 i 5 |
| `game/banner.png` | Edit theme > Banner (zastępuje tytuł na stronie), 960 x 270 |
| `game/background.png` | Edit theme > Background, powtarzane w obu kierunkach |
| `game/embed-background.png` | Edit theme > tło pod przyciskiem Run game |

Na stronach z grą w przeglądarce itch domyślnie ukrywa screenshoty. Żeby je pokazać:
Edit theme > Screenshots > Sidebar.

### Kolory (Edit theme)

| Pole | Kolor |
| --- | --- |
| BG | `#1f1c19` |
| BG2 | `#2b2724` |
| Text | `#ede8e3` |
| Link | `#f8a04a` |
| Button | `#f28026` |
| Headers | `#f8d878` |
| Header font | Pixelify Sans |
| Font | Atkinson Hyperlegible |

## 2. Profil nieGRAMotny

Pomysł: „niegramotny” + „gram” (w gry wideo) = lubię grać, ale gram kiepsko. Grafiki to kartka
z zeszytu: GRAM ułożono z klawiszy, a resztę nauczyciel podkreślił na czerwono.

| Co | Wartość |
| --- | --- |
| Display name | nieGRAMotny |
| Adres | `niegramotny.itch.io`, jeśli nazwa jest wolna |
| Avatar | `profile/avatar.png`, 1024 x 1024 (odtworzony z JPEG-a; oryginalny rozmiar 256 x 256: `source/avatar-256.png`, bez tła: `profile/avatar-transparent.png`) |
| Banner | `profile/banner.png`, 960 x 270 |
| Background | `profile/background.png`, powtarzane w obu kierunkach |
| Bio | `profile/bio.html` |
| Logo bez tła, na jasne tła | `profile/logo.png` |
| Zapasowa ikona z klawiszem G | `profile/icon-g.png` |

| Pole koloru | Kolor |
| --- | --- |
| BG | `#f4ecd8` |
| BG2 | `#fffaf0` |
| Text i Headers | `#2b345c` |
| Link | `#b0421a` |
| Button | `#f28026` |

Dokumentacja itch nie podaje wymiarów avatara i banera ani listy pól motywu dla profilu. Jeśli
któregoś pola nie ma, pomiń je. Własny CSS itch włącza na prośbę i tylko kontom, które mają już
opublikowane projekty. Ten zestaw go nie wymaga.

## 3. Przed publikacją

1. Ustaw stronę jako Draft i zagraj na niej z dźwiękiem.
2. Obejrzyj stronę w wąskim oknie albo na telefonie.
3. Sprawdź linki w opisie.
4. Zmień widoczność na Public.

Grafiki profilu odtworzysz poleceniem `python itch/source/make_profile_art.py`.
Napisy na grafikach używają fontu BoldPixels (YukiPixels, CC BY-SA 4.0).
