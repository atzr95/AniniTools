"""Makes assets/fonts/ToolIcons.ttf from the drawings in this folder.

uv run --with fonttools --with skia-pathops design/assets/icons/build.py
"""
import re
from pathlib import Path

import pathops
from fontTools.fontBuilder import FontBuilder
from fontTools.misc.transform import Transform
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path

HERE = Path(__file__).parent
CODES = {"level": 0xEA01, "magnet": 0xEA02, "tuning-fork": 0xEA03}
EM = 960

glyphs = {".notdef": TTGlyphPen(None).glyph()}
for name in CODES:
    data = re.search(r'\bd="([^"]+)"', (HERE / f"{name}.svg").read_text())[1]
    path = pathops.Path(fillType=pathops.FillType.EVEN_ODD)
    # 24 units down in the drawing are one em up in the font.
    parse_path(data, TransformPen(path.getPen(), Transform(EM / 24, 0, 0, -EM / 24, 0, EM)))
    path.simplify(fix_winding=True, clockwise=True)
    pen = TTGlyphPen(None)
    path.draw(Cu2QuPen(pen, max_err=1))
    glyphs[name] = pen.glyph()

font = FontBuilder(EM, isTTF=True)
font.setupGlyphOrder(list(glyphs))
font.setupCharacterMap({code: name for name, code in CODES.items()})
font.setupGlyf(glyphs)
font.setupHorizontalMetrics({name: (EM, glyph.xMin if hasattr(glyph, "xMin") else 0) for name, glyph in glyphs.items()})
font.setupHorizontalHeader(ascent=EM, descent=0)
font.setupNameTable({"familyName": "ToolIcons", "styleName": "Regular"})
font.setupOS2(sTypoAscender=EM, sTypoDescender=0, sTypoLineGap=0, usWinAscent=EM, usWinDescent=0)
font.setupPost()
font.save(HERE.parents[2] / "assets/fonts/ToolIcons.ttf")
