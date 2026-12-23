class_name CreditsText
## The in-game credits. CREDITS.md in the project root has the same list with all
## links; keep the two in step.

## Replace with your own name.
const GAME_AUTHOR := "Game by the Bomb Defusal author"

enum Style { TITLE, TEXT, LINK, GAP }

const LINES: Array[Array] = [
	[Style.TITLE, "BOMB DEFUSAL"],
	[Style.TEXT, GAME_AUTHOR],
	[Style.GAP, ""],
	[Style.TITLE, "ENGINE"],
	[Style.TEXT, "Godot Engine, MIT licence"],
	[Style.TEXT, "(c) 2014-present Godot Engine contributors"],
	[Style.TEXT, "(c) 2007-2014 Juan Linietsky, Ariel Manzur"],
	[Style.LINK, "godotengine.org/license"],
	[Style.GAP, ""],
	[Style.TITLE, "FONTS"],
	[Style.TEXT, "BoldPixels Font by Yuki (@YukiPixels)"],
	[Style.LINK, "yukipixels.itch.io/boldpixels"],
	[Style.TEXT, "CC BY-SA 4.0, used unmodified"],
	[Style.LINK, "creativecommons.org/licenses/by-sa/4.0"],
	[Style.GAP, ""],
	[Style.TEXT, "Small text: made for this game"],
	[Style.GAP, ""],
	[Style.TITLE, "MUSIC"],
	[Style.TEXT, "Menu: \"Retro Mystic\" by Kenney, CC0"],
	[Style.TEXT, "Game and credits: made for this game"],
	[Style.GAP, ""],
	[Style.TITLE, "SOUNDS"],
	[Style.TEXT, "Impact Sounds, Interface Sounds and"],
	[Style.TEXT, "Sci-Fi Sounds by Kenney, CC0"],
	[Style.LINK, "kenney.nl"],
	[Style.LINK, "creativecommons.org/publicdomain/zero/1.0"],
	[Style.TEXT, "All other sounds: made for this game"],
	[Style.GAP, ""],
	[Style.GAP, ""],
	[Style.TITLE, "THANK YOU FOR PLAYING"],
	[Style.TEXT, "Mind the fuse."],
]
