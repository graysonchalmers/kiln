// Grayson building recipes for kiln: stylized, game-ready houses.
// Rules from the /align review of the blockout house (2026-12-16):
//  - bold, simple masses that read at game distance; the stone chimney is the hero shape
//  - big planes, hard edges only where forms turn; no surface noise in the mesh (detail = colour, not triangles)
//  - roof gets a thick, swept overhang past the walls; side annex stays a chunky box
// Triangle budget for one cottage: about 600-900 tris. Check with `kiln info`.

// Thick gable roof as one extruded profile (ridge along Z): eaves overhang `over`, slab thickness `t`.
// `sweep` lifts the eave tips a little, a stylized kick that reads from far away.
function gableRoof(w, h, d, { t = 0.22, over = 0.45, sweep = 0.12, mat = "roof", at = [0, 0, 0] } = {}) {
  const W = w / 2 + over, k = sweep
  return extrude([-W, -k + 0.0, 0, h, W, -k, W, -k + t, 0, h + t * 1.25, -W, -k + t], d + over * 2,
    { mat, pos: [at[0], at[1], at[2]] })
}

// Tapered square stone chimney with a chunky cap and a small finial: the hero shape.
function chimney(h, { base = 1.4, taper = 0.7, mat = "stone", cap = "stoneD", finial = "iron", at = [0, 0, 0] } = {}) {
  const [x, y, z] = at, r = base * 0.7071
  return [
    cyl(r * 1.12, 0.45, { mat: cap, sides: 4, rot: [0, 45, 0], pos: [x, y, z] }),           // footing
    cyl(r, h, { mat, sides: 4, top: r * taper, rot: [0, 45, 0], pos: [x, y + 0.45, z] }),     // tapered shaft
    box(base * taper * 1.35, 0.24, base * taper * 1.35, { mat: cap, pos: [x, y + 0.45 + h, z] }),  // cap slab
    box(base * taper * 0.8, 0.3, base * taper * 0.8, { mat, pos: [x, y + 0.69 + h, z] }),     // pot
    cone(0.18, 0.5, { mat: finial, sides: 4, pos: [x, y + 0.99 + h, z] }),                    // finial
  ]
}

// Round-topped door slab (arch = half circle in a few big segments), in X/Y, depth along Z.
function archDoor(w, h, { d = 0.12, segs = 4, mat = "door", frame = "timber", at = [0, 0, 0] } = {}) {
  const r = w / 2, pts = [-r, 0, r, 0]
  for (let i = 0; i <= segs; i++) { const a = (i / segs) * Math.PI; pts.push(Math.cos(a) * r, h - r + Math.sin(a) * r) }
  const fr = pts.map((v, i) => (i % 2 ? v * 1.05 : v * 1.12))
  return [extrude(fr, d * 0.6, { mat: frame, pos: [at[0], at[1], at[2]] }), extrude(pts, d, { mat, pos: [at[0], at[1], at[2] + 0.01] })]
}

// Stylized cottage: stone plinth, timbered upper walls, thick swept roof, front gable dormer,
// arched double door, chunky left annex, tapered stone chimney on the right (hero).
function cottage({ w = 6, h = 3.2, d = 5, roofH = 3.2, plinth = 0.9, chimH = 4.4, at = [0, 0, 0] } = {}) {
  const [x, y, z] = at, fz = z + d / 2
  const beam = (bw, bh, px, py) => box(bw, bh, 0.12, { mat: "timber", pos: [x + px, y + py, fz + 0.02] })
  return [
    // body: stone plinth proud of the plaster walls
    box(w + 0.16, plinth, d + 0.16, { mat: "stone", pos: [x, y, z] }),
    box(w, h - plinth, d, { mat: "plaster", pos: [x, y + plinth, z] }),
    // front timbers: posts at the corners and centre, one rail, two braces
    [-w / 2 + 0.1, w / 2 - 0.1].map(px => beam(0.2, h - plinth, px, plinth)),
    beam(w, 0.18, 0, h - 0.18), beam(w, 0.16, 0, plinth + 1.35),
    sym("x", box(1.7, 0.14, 0.1, { mat: "timber", pos: [x + w / 2 - 1.05, y + plinth + 1.95, fz + 0.03], rot: [0, 0, 38] })),
    // gable end infill + roof
    prism(w, roofH, d, { mat: "plaster", pos: [x, y + h, z] }),
    gableRoof(w, roofH, d, { at: [x, y + h, z] }),
    // gable window with a small timber hood
    box(1.0, 0.8, 0.06, { mat: "glass", pos: [x, y + h + 0.5, fz + 0.01] }),
    box(1.3, 0.14, 0.3, { mat: "timber", pos: [x, y + h + 1.3, fz + 0.1] }),
    // arched double door, centred under the dormer
    archDoor(1.7, 2.3, { at: [x, y + 0.05, fz] }),
    // side windows
    sym("x", box(0.7, 0.8, 0.06, { mat: "glass", pos: [x + w / 2 - 1.3, y + plinth + 0.35, fz + 0.01] })),
    // chunky left annex: one box + lean-to roof
    box(2.0, 2.3, 2.8, { mat: "plaster", pos: [x - w / 2 - 0.95, y, z + 0.4] }),
    box(2.12, 0.6, 2.92, { mat: "stone", pos: [x - w / 2 - 0.95, y, z + 0.4] }),
    wedge(2.6, 0.9, 3.4, { mat: "roof", pos: [x - w / 2 - 1.05, y + 2.3, z + 0.4], rot: [0, -90, 0] }),
    // hero chimney on the right gable wall, rising well past the ridge
    chimney(chimH + roofH * 0.35, { at: [x + w / 2 + 0.55, y, z - 0.6] }),
  ]
}
