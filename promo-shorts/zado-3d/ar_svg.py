"""Arabic text -> SVG outlines (HarfBuzz shaping), for 3D extrusion in Blender.

Blender's text object can't join/RTL Arabic, so we shape here and import curves.
usage: python ar_svg.py "بيت واحد" out.svg [--wght 900]
"""
import sys
import uharfbuzz as hb
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.varLib.instancer import instantiateVariableFont, OverlapMode

FONT = __file__.rsplit("/", 1)[0] + "/fonts/cairo.ttf"


def svg(text, wght=900):
    data = open(FONT, "rb").read()
    face = hb.Face(data)
    font = hb.Font(face)
    font.set_variations({"wght": wght})
    buf = hb.Buffer()
    buf.add_str(text)
    buf.guess_segment_properties()
    hb.shape(font, buf)
    tt = instantiateVariableFont(TTFont(FONT), {"wght": wght, "slnt": 0}, overlap=OverlapMode.REMOVE)  # needs skia-pathops; overlapping contours punch holes in SVG fill
    gs = tt.getGlyphSet()
    order = tt.getGlyphOrder()
    pen = SVGPathPen(gs)
    x = 0
    for info, pos in zip(buf.glyph_infos, buf.glyph_positions):
        g = order[info.codepoint]
        # flip y (font units are y-up, SVG is y-down)
        gs[g].draw(TransformPen(pen, (1, 0, 0, -1, x + pos.x_offset, -pos.y_offset)))
        x += pos.x_advance
    upm = tt["head"].unitsPerEm
    asc, desc = tt["hhea"].ascent, tt["hhea"].descent
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 {-asc} {x} {asc - desc}" '
            f'width="{x / upm}in" height="{(asc - desc) / upm}in">'
            f'<path d="{pen.getCommands()}"/></svg>')


if __name__ == "__main__":
    a = sys.argv[1:]
    w = int(a[a.index("--wght") + 1]) if "--wght" in a else 900
    out = svg(a[0], w)
    assert "<path d=\"M" in out, "no outlines produced"
    open(a[1], "w").write(out)
