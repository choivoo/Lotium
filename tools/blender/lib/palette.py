"""Lotium shared color palette (linear-ish sRGB hex). Keep in sync with game/shaders docs."""

PALETTE: dict[str, str] = {
	# foliage
	"leaf_light": "#9CC46A",
	"leaf_mid": "#6E9E4B",
	"leaf_dark": "#4A7340",
	"leaf_autumn": "#D9934A",
	"grass": "#86B35A",
	# wood / earth
	"bark": "#6B4A35",
	"bark_dark": "#4E3528",
	"soil": "#8A6A4A",
	"rock_light": "#A9A392",
	"rock": "#827C6E",
	"rock_dark": "#5E5A52",
	# ruins
	"bronze": "#A0763E",
	"bronze_rust": "#6F8F7A",
	"stone_ruin": "#C2B8A0",
	# elements (reserved)
	"fire": "#E8623A",
	"lightning": "#F2D45C",
	"ice": "#7FD3E6",
	"wind": "#B8E6A8",
}


def hex_to_rgba(hex_color: str) -> tuple[float, float, float, float]:
	h = hex_color.lstrip("#")
	srgb = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
	# convert sRGB -> linear for Blender material base color
	lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb]
	return (lin[0], lin[1], lin[2], 1.0)


def color(name: str) -> tuple[float, float, float, float]:
	return hex_to_rgba(PALETTE[name])
