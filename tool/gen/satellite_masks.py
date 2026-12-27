"""Bake the widget's 2x Web Mercator masks from pinned local archives."""

import argparse
import hashlib
import math
from pathlib import Path

from PIL import Image, ImageDraw
from shapefile import Reader
from shapely import get_parts, make_valid, union_all
from shapely.geometry import box, shape

SIDE = 1536
SUPERSAMPLE = 3
SOURCES = (
    "e547d749445eaa0964aba76738090ec88f5e63c4585122170f98c67a7ea922dc",
    "9ff4d337e03a711d7e17caaf4d0c46a0fe2c6bd3660b321a2e35123030d8491c",
)


def latitude(row):
    return math.degrees(math.atan(math.sinh(math.pi * (1 - 2 * row / 64))))


# Leave the edge of the extraction outside the canvas so it can't draw a shoreline.
REGION = box(52 / 64 * 360 - 181, latitude(29) - 1,
             55 / 64 * 360 - 179, latitude(26) + 1)


def pixels(coords):
    for lon, lat in coords:
        x = (64 * (lon + 180) / 360 - 52) * 512
        y = (32 * (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) - 26) * 512
        yield (round(x * SUPERSAMPLE), round(y * SUPERSAMPLE))


def parts(geometry, kind):
    if geometry.is_empty:
        return
    if geometry.geom_type == kind:
        yield geometry
    elif geometry.geom_type.startswith("Multi") or geometry.geom_type == "GeometryCollection":
        for child in get_parts(geometry):
            yield from parts(child, kind)


def polygons(path):
    with Reader(str(path)) as reader:
        for record in reader.iterShapes():
            yield from parts(make_valid(shape(record.__geo_interface__)), "Polygon")


def write_mask(path, areas=(), lines=None, width=1.0):
    alpha = Image.new("L", (SIDE * SUPERSAMPLE,) * 2)
    draw = ImageDraw.Draw(alpha)
    for polygon in areas:
        draw.polygon(list(pixels(polygon.exterior.coords)), fill=255)
        for hole in polygon.interiors:
            draw.polygon(list(pixels(hole.coords)), fill=0)
    if lines is not None:
        for line in parts(lines, "LineString"):
            draw.line(list(pixels(line.coords)), fill=255,
                      width=round(width * SUPERSAMPLE), joint="curve")
    alpha = alpha.resize((SIDE, SIDE), Image.Resampling.BOX)
    # Preserve alpha-based Quartz clipping while storing luminance + alpha.
    png = Image.new("LA", (SIDE, SIDE), (255, 0))
    png.putalpha(alpha)
    png.save(path, optimize=True)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("natural_earth", type=Path)
    cli.add_argument("nlsc_county", type=Path)
    cli.add_argument("output", type=Path)
    args = cli.parse_args()
    for source, digest in zip((args.natural_earth, args.nlsc_county), SOURCES):
        if hashlib.sha256(source.read_bytes()).hexdigest() != digest:
            cli.error(f"unexpected source archive: {source}")

    # TWD97 geographic coordinates align to the WGS84 map at this resolution.
    counties = [polygon.intersection(REGION) for polygon in polygons(args.nlsc_county)
                if polygon.intersects(REGION)]
    taiwan = union_all(counties)
    # Use NLSC's coastline for its islands. Keep Natural Earth's other land in
    # the surrounding region. A looser NE Taiwan outline would otherwise show
    # twice. Also filter tiny NE outlines generalized into an NLSC island.
    island_region = taiwan.buffer(0.025)
    surroundings = []
    for polygon in polygons(args.natural_earth):
        if polygon.intersects(REGION):
            clipped = polygon.intersection(REGION)
            if clipped.intersection(island_region).area < clipped.area * 0.5:
                surroundings.append(clipped)
    land = union_all([taiwan, *surroundings])
    admin = union_all([county.boundary for county in counties]).difference(taiwan.boundary)

    args.output.mkdir(parents=True, exist_ok=True)
    write_mask(args.output / "land.png", areas=parts(land, "Polygon"))
    write_mask(args.output / "coast.png", lines=land.boundary, width=2.5)
    write_mask(args.output / "county.png", lines=admin, width=1.3)


if __name__ == "__main__":
    main()
