// Stylized game-ready cottage (align review 2026-12-16). Build: node bin/kiln.js build smoke/cottage.kx.js
include("../lib/grayson/buildings.kx.js")
pal({
  stone: "#8d8a82", stoneD: "#5f5b55", plaster: "#e8dcc0", timber: "#4a3324",
  roof: "#5b3f3a", door: "#7a4b2c", glass: "#2e3c4a", iron: "#2b2b2e",
})
model("cottage", cottage())
