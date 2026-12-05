"""Draws a map layout (tools/maps/*.txt) as a blueprint image for the design 2 mockup."""
import sys
from PIL import Image, ImageDraw
src, out, cell = sys.argv[1], sys.argv[2], int(sys.argv[3])
rows = [l.rstrip("\n") for l in open(src) if l.strip()]
w = max(len(r) for r in rows); h = len(rows)
im = Image.new("RGBA", (w * cell, h * cell), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
for y, r in enumerate(rows):
	for x, c in enumerate(r):
		box = [x * cell, y * cell, x * cell + cell - 1, y * cell + cell - 1]
		if c == "#":
			d.rectangle(box, fill=(150, 205, 255, 235))
		elif c == "D":
			d.rectangle(box, fill=(255, 210, 120, 255))
		elif c == "$":
			d.rectangle(box, fill=(255, 255, 255, 255))
		elif c in "0123456789":
			d.rectangle(box, fill=(110, 255, 170, 255))
		elif c == "P":
			d.rectangle(box, fill=(255, 79, 168, 255))
		elif c == "C":
			d.rectangle(box, fill=(216, 178, 110, 255))
		elif c in "hv":
			d.rectangle(box, fill=(255, 60, 60, 255))
im.save(out)
