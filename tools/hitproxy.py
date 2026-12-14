#!/usr/bin/env python3
"""Write the hit proxy of BattleRacer: addons/main/data/br_hitproxy.p3d.

An invisible shape that bullets hit. BattleRacer attaches it to the
invisible carrier of the RIP - Skis mod, where the AI aims at a skier with a
raised weapon, and the server counts the HitPart events on it
(fn_playerProtection.sqf, fn_moduleInit.sqf; class BattleRacer_HitProxy in
config.cpp).

The model:
  - Resolution 1: empty, no shadow (LodNoShadow = 1) -- nothing to see.
  - View Geometry: a 1 cm cube at the bottom, away from the aim point.
  - Fire Geometry: two slabs, above and below the aim point, with an open
    gap between them. One component each.
  - No Geometry LOD: no collision with the carrier it hangs on.
The proxy is centred on the origin, so attachTo puts the aim point in the
middle of the gap.

Seen in game (2026-12-14): a full box around the aim point is hit, but the
AI stops firing after a few hits -- it takes the box for an obstacle, and a
View Geometry of its own does not change that. The gap keeps the aim point
open to a shooter that fires roughly level; the bullets that scatter up or
down hit the slabs. Whether the small View Geometry is needed is not known;
it stayed in.

The file is an unbinarised MLOD (HEMTT binarises it when it packs). The
format follows the MLOD writer of Terrain_experiment (go/internal/mlod,
encode.go), where this model was first written by go/cmd/hitproxy: the same
bytes for the same model.

    python3 tools/hitproxy.py [out.p3d]
"""

import math
import os
import struct
import sys

# Half sizes of the proxy in metres (x across, y up, z along the carrier).
# The size decides how easily the hunters hit; together with
# BR_CarrierHitsLethal in fn_moduleInit.sqf it sets how long a skier lasts.
# ESTIMATE, to be tuned in game.
HALF_X = 0.5
HALF_Y = 0.75
HALF_Z = 0.5
# Half the open band around the aim point. 0.1 leaves the aim point open to
# a shooter up to about 11 degrees above or below level (atan(0.1 / 0.5)).
# ESTIMATE.
HALF_GAP = 0.1
# Edge of the View Geometry cube, at the bottom of the proxy.
VIEW_EDGE = 0.01

RES_VISUAL = 1.0
RES_VIEW_GEOMETRY = 6.0e15
RES_FIRE_GEOMETRY = 7.0e15

DEFAULT_OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                           "..", "addons", "main", "data", "br_hitproxy.p3d")


# ------------------------------------------------------------------ geometry

def face_normal(p):
    """Outward normal from the first three corners (counter-clockwise =
    outward), unit length."""
    (ax, ay, az), (bx, by, bz), (cx, cy, cz) = p[0], p[1], p[2]
    ux, uy, uz = bx - ax, by - ay, bz - az
    vx, vy, vz = cx - ax, cy - ay, cz - az
    nx = uy * vz - uz * vy
    ny = uz * vx - ux * vz
    nz = ux * vy - uy * vx
    length = math.sqrt(nx * nx + ny * ny + nz * nz) or 1.0
    return (nx / length, ny / length, nz / length)


def oriented(points, away_from):
    """The face turned so that its normal points away from away_from."""
    n = face_normal(points)
    p = points[0]
    d = (p[0] - away_from[0], p[1] - away_from[1], p[2] - away_from[2])
    if n[0] * d[0] + n[1] * d[1] + n[2] * d[2] < 0:
        return list(reversed(points))
    return list(points)


def box(x0, y0, z0, x1, y1, z1):
    """A closed box: six quads wound outward, in the order -Z, +Z, -X, +X,
    -Y, +Y."""
    x0, x1 = min(x0, x1), max(x0, x1)
    y0, y1 = min(y0, y1), max(y0, y1)
    z0, z1 = min(z0, z1), max(z0, z1)
    c = ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
    faces = [
        [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)],  # -Z
        [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)],  # +Z
        [(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)],  # -X
        [(x1, y0, z0), (x1, y0, z1), (x1, y1, z1), (x1, y1, z0)],  # +X
        [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)],  # -Y
        [(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)],  # +Y
    ]
    return [oriented(f, c) for f in faces]


# ---------------------------------------------------------------------- MLOD

def f32(x):
    return struct.pack("<f", x)


def u32(v):
    return struct.pack("<I", v)


def tagg(name, body):
    return b"\x01" + name.encode("ascii") + b"\x00" + u32(len(body)) + body


def point_key(p):
    """A point's identity: coordinates in units of 10 µm, rounded half away
    from zero. Corners on one key are one point."""
    return tuple(int(math.copysign(math.floor(abs(c) * 1e5 + 0.5), c)) for c in p)


def lod_bytes(boxes, resolution, properties=()):
    """One "P3DM" block: the faces of boxes (one component per box), no
    texture, the properties in the given order.

    As MLOD wants it: points deduplicated in first-seen order; one normal
    per face corner, NEGATED (MLOD stores the opposite of the outward
    normal); the corners of each face in REVERSE order (clockwise seen from
    the front); the vertex table four entries long."""
    quads, components = [], []
    for b in boxes:
        components.append(list(range(len(quads), len(quads) + len(b))))
        quads.extend(b)

    points, index, corners = [], {}, []
    for q in quads:
        at = []
        for p in q:
            k = point_key(p)
            if k not in index:
                index[k] = len(points)
                points.append(p)
            at.append(index[k])
        corners.append(at)

    n_normals = sum(len(q) for q in quads)
    out = bytearray(b"P3DM" + u32(28) + u32(256) + u32(len(points))
                    + u32(n_normals) + u32(len(quads)) + u32(0))
    for p in points:
        out += f32(p[0]) + f32(p[1]) + f32(p[2]) + u32(0)

    normals, faces, first = bytearray(), bytearray(), 0
    for q, at in zip(quads, corners):
        n = face_normal(q)
        for _ in q:
            normals += f32(-n[0]) + f32(-n[1]) + f32(-n[2])
        faces += u32(len(q))
        for i in reversed(range(len(q))):
            faces += u32(at[i]) + u32(first + i) + f32(0.0) + f32(0.0)
        for _ in range(len(q), 4):
            faces += u32(0) + u32(first) + f32(0.0) + f32(0.0)
        faces += u32(0) + b"\x00" + b"\x00"  # flags, texture, material
        first += len(q)
    out += normals + faces

    out += b"TAGG"
    for k, face_ids in enumerate(components):
        body = bytearray(len(points) + len(quads))
        for f in face_ids:
            body[len(points) + f] = 1
            for i in corners[f]:
                body[i] = 1
        out += tagg("Component%02d" % (k + 1), bytes(body))
    for name, value in properties:
        block = bytearray(128)
        block[:len(name[:63])] = name[:63].encode("ascii")
        block[64:64 + len(value[:63])] = value[:63].encode("ascii")
        out += tagg("#Property#", bytes(block))
    out += tagg("#EndOfFile#", b"")
    out += f32(resolution)
    return bytes(out)


def model_bytes():
    hx, hy, hz, g, e = HALF_X, HALF_Y, HALF_Z, HALF_GAP, VIEW_EDGE
    lods = [
        lod_bytes([], RES_VISUAL, [("LodNoShadow", "1")]),
        lod_bytes([box(-e / 2, -hy, -e / 2, e / 2, -hy + e, e / 2)], RES_VIEW_GEOMETRY),
        lod_bytes([box(-hx, g, -hz, hx, hy, hz),
                   box(-hx, -hy, -hz, hx, -g, hz)], RES_FIRE_GEOMETRY),
    ]
    return b"MLOD" + u32(0x101) + u32(len(lods)) + b"".join(lods)


def main():
    if len(sys.argv) > 2:
        sys.exit("usage: hitproxy.py [out.p3d]")
    path = sys.argv[1] if len(sys.argv) == 2 else DEFAULT_OUT
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "wb") as f:
        f.write(model_bytes())
    print("wrote", os.path.normpath(path))


if __name__ == "__main__":
    main()
