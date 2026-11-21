.pragma library
// Pure logic for the storage card: the spec's timeline/state machine, the
// ordered-Bayer dither and the canvas drawing for the bar and its effects.
// Everything is in the card's design units (1168 x 686); callers scale.

var P = { lit: 5.6, litA: 1.05, dotSize: 2.4, dotA: 0.6, bgScale: 1.4, glowIdle: 0.5, glowHover: 0.38, glowClip: true, glowScan: 0.25, litDim: 0.26, bgDim: 0.03, rimDim: 0.64, toneDim: 0.58, hoverBg: 0.16, dotDim: 0.4, hoverA: 0.55, hoverB: 0.26, scanShadow: 1.0, scanBlur: 26, glowScanBlur: 38, pRate: 620, pAlpha: 0.8, pSpread: 110, pBias: 0.62, headRange: 100, headPow: 1.3, wmRange: 350, wmPow: 0.75, wmMix: 1.0, headLine: 0.55 }
var BW = 1078, BH = 160, CELL = 7.2
var COLS = Math.ceil(BW / CELL), ROWS = Math.round(BH / CELL)
var CARD_W = 1168, CARD_H = 686
var BAR_X = 45, BAR_Y = 179
var LOOP = 18.67

var CATS = [
  { k: "apps",   n: "Apps",        c: [59, 130, 246],  tone: 0.42 },
  { k: "dev",    n: "Developer",   c: [34, 197, 94],   tone: 0.44 },
  { k: "photos", n: "Photos",      c: [236, 72, 153],  tone: 0.5 },
  { k: "movies", n: "Movies",      c: [139, 92, 246],  tone: 0.46 },
  { k: "docs",   n: "Documents",   c: [6, 182, 212],   tone: 0.44 },
  { k: "music",  n: "Music",       c: [234, 179, 8],   tone: 0.6 },
  { k: "sys",    n: "System data", c: [209, 213, 219], tone: 0.5 },
  { k: "caches", n: "Caches",      c: [249, 115, 22],  tone: 0.42 },
  { k: "trash",  n: "Trash",       c: [239, 68, 68],   tone: 0.34 }
]

// The reference's own numbers, used by the debug/demo mode.
// Bayer phase of each segment, as measured from the reference
var OFFS = [[0, 0], [3, 4], [0, 2], [1, 2], [3, 4], [0, 0], [3, 0], [1, 4], [0, 2]]
var PROFILE = {
  apps: [1.0, 0.438, 0.438, 0.438, 0.438, 0.438, 0.375, 0.375, 0.172, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.188, 1.0],
  dev: [1.0, 0.438, 0.375, 0.375, 0.359, 0.359, 0.359, 0.359, 0.188, 0.078, 0.078, 0.078, 0.141, 0.078, 0.078, 0.016, 0.016, 0.016, 0.016, 0.016, 0.172, 1.0],
  photos: [1.0, 0.453, 0.312, 0.312, 0.25, 0.125, 0.125, 0.125, 0.125, 0.125, 0.125, 0.125, 0.219, 0.219, 0.219, 0.219, 0.219, 0.219, 0.219, 0.219, 0.25, 1.0],
  movies: [1.0, 0.484, 0.391, 0.391, 0.391, 0.469, 0.375, 0.375, 0.375, 0.375, 0.375, 0.375, 0.375, 0.375, 0.266, 0.266, 0.266, 0.266, 0.266, 0.266, 0.266, 1.0],
  docs: [1.0, 0.406, 0.344, 0.344, 0.312, 0.312, 0.312, 0.312, 0.312, 0.312, 0.25, 0.141, 0.141, 0.094, 0.094, 0.094, 0.094, 0.094, 0.125, 0.125, 0.141, 1.0],
  music: [1.0, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 1.0],
  sys: [1.0, 0.266, 0.219, 0.219, 0.219, 0.312, 0.312, 0.375, 0.359, 0.359, 0.359, 0.359, 0.156, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.188, 1.0],
  caches: [1.0, 0.312, 0.125, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.047, 0.047, 0.203, 0.141, 0.141, 0.141, 0.141, 0.141, 0.172, 1.0],
  trash: [1.0, 0.453, 0.031, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.125, 0.125, 0.141, 0.141, 0.234, 0.234, 0.234, 0.234, 0.234, 1.0]
}

var TRASH_ARMED = (function () { var a = []; for (var i = 0; i < 22; i++) a.push(i === 0 || i === 21 ? 1 : 0.62); return a })()

var DEMO = {
  total: 512, used: 357.8,
  sizes: [52.6, 36.3, 58.6, 44.1, 41.7, 12.1, 34.2, 46.8, 31.4],
  descs: [
    "142 apps. Penrose Studio is the largest at 12.4 GB.",
    "Old simulators take 17.2 GB. Build output takes 8.1 GB.",
    "14,870 photos and 402 videos, all kept on this device.",
    "Screen recordings take 24.6 GB, most from this autumn.",
    "Your largest file is Northwind lookbook.psd at 3.8 GB.",
    "1,920 songs. Downloaded albums take 9.4 GB.",
    "Logs, local snapshots and swap. The system manages these.",
    "Apps rebuild these when they need them again.",
    "Things you already deleted. Empty it to free the space."
  ],
  cacheFreed: 45.6, trashFreed: 31.4,
  scanPaths: [[0, "/Applications/Northwind Mail.app"], [0.6, "/Applications/Utilities"], [0.95, "/Applications/Penrose Studio.app"], [1.5, "~/Code/sundial/.next/cache"], [2.0, "~/Movies/Penrose Library.prlib/Render files"], [2.4, "~/Movies/Exports"], [2.75, "~/Music/Library/Artwork"], [3.25, "~/Library/Caches/com.penrose.studio"], [3.75, "~/.Trash/Old exports"], [4.4, "/Library/Logs"]],
  clearPaths: ["~/Library/Caches/pnpm", "~/Library/Caches/Halftone/previews", "~/Library/Caches/com.penrose.studio", "~/Library/Caches/Halftone/previews", "~/Library/Caches/pnpm", "~/Library/Caches/Northwind Mail", "~/Library/Caches/com.penrose.studio", "~/Library/Caches/pnpm", "~/Library/Caches/com.apple.Safari", "~/Library/Caches/pnpm"],
  trashPaths: ["~/.Trash/Old exports", "~/.Trash/Screen recording 2026-08-14.mov", "~/.Trash/Screen recording 2026-08-14.mov", "~/.Trash/Screen recording 2026-08-14.mov", "~/.Trash/Screen recording 2026-08-14.mov", "~/.Trash/Screen recording 2026-08-14.mov", "~/.Trash/Old exports", "~/.Trash/Screen recording 2026-08-14.mov", "~/.Trash/atlas-backup.zip", "~/.Trash/atlas-backup.zip"]
}

var clamp = function (x, a, b) { a = a === undefined ? 0 : a; b = b === undefined ? 1 : b; return Math.min(b, Math.max(a, x)) }
var lerp = function (a, b, t) { return a + (b - a) * t }
var sstep = function (x) { x = clamp(x); return x * x * (3 - 2 * x) }
var pw = function (pts, t) {
  if (t <= pts[0][0]) return pts[0][1]
  for (var i = 1; i < pts.length; i++) {
    if (t <= pts[i][0]) { var a = pts[i - 1], b = pts[i]; return lerp(a[1], b[1], (t - a[0]) / (b[0] - a[0])) }
  }
  return pts[pts.length - 1][1]
}
var hash = function (n) { n = Math.sin(n * 127.1 + 311.7) * 43758.5453; return n - Math.floor(n) }

var SCAN_S = [[0,357.8],[0.25,137],[0.5,33.7],[0.62,4],[0.75,14.4],[1.0,30.3],[1.25,51.5],[1.5,69.7],[1.75,93.9],[2.0,125.4],[2.25,164.2],[2.5,206.1],[2.75,258.4],[3.0,291.9],[3.25,310.7],[3.5,319.3],[3.75,324.5],[4.0,337.2],[4.25,353.2],[4.5,357.3],[4.75,357.8]]
var CLEAR_S = [[11.9,357.8],[12.0,354.8],[12.25,348.8],[12.5,342.2],[12.75,336.4],[13.0,330.9],[13.25,325.8],[13.5,321.4],[13.75,317.7],[14.0,314.8],[14.25,313.0],[14.5,312.2]]
var TRASH_S = [[14.95,312.2],[15.0,312.2],[15.25,308.5],[15.5,303.4],[15.75,298.1],[16.0,293.8],[16.25,289.9],[16.5,286.3],[16.75,283.7],[17.0,281.6],[17.25,280.9],[17.5,280.8]]
var KEYS = [
  [0,     [0,0,0,0,0,0,0,0,0]],
  [28.9,  [26.9,.9,.1,.1,.4,0,.4,.1,0]],
  [88,    [52.6,11,11,4,7,0,2,.4,0]],
  [125.4, [52.6,31.2,15.2,6,8,.2,4,8.2,0]],
  [206.1, [52.6,36.1,43.9,15.3,25.9,.6,14.1,17.6,0]],
  [290.3, [52.6,36.3,56.9,38.1,35.7,10.9,24.1,35.8,0]],
  [357.8, [52.6,36.3,58.6,44.1,41.7,12.1,34.2,46.8,31.4]]
]
var HOVER = [[5.60,6.10,"apps"],[6.20,6.65,"movies"],[6.70,7.20,"sys"],[7.40,7.65,"dev"],[7.85,8.20,"docs"],[8.20,8.60,"caches"],[8.70,9.10,"photos"],[9.15,9.45,"caches"],[9.50,9.90,"docs"],[9.95,10.20,"photos"],[11.40,11.68,"caches"]]
var FADE = 0.12
// How dense the reference's dither is over its last seconds (measured from the video): the bar
// thins out as the clearing goes on. Only the still frames of the reference timeline use it.
var THIN = [[11.8, 1.0], [12.5, 0.97], [13.0, 0.94], [13.5, 0.89], [14.0, 0.83], [14.5, 0.72], [15.0, 0.69], [15.5, 0.58], [16.0, 0.5], [16.5, 0.44], [17.0, 0.36], [17.5, 0.33], [18.5, 0.33]]
var HOV_END = 10.45, BTN_HOV0 = 11.4, BTN_HOV1 = 11.8

// Category values at a given counter value (demo scale), as the reference shows them.
function keyValues(S) {
  var i = 1
  while (i < KEYS.length - 1 && S > KEYS[i][0]) i++
  var a = KEYS[i - 1], b = KEYS[i], k = clamp((S - a[0]) / (b[0] - a[0]))
  var v = [], sum = 0, j
  for (j = 0; j < 9; j++) { v.push(lerp(a[1][j], b[1][j], k)); sum += v[j] }
  if (sum === 0) sum = 1
  return { v: v, sum: sum }
}
function scanValues(S) {
  var kv = keyValues(S), out = []
  for (var j = 0; j < 9; j++) out.push(kv.v[j] * S / kv.sum)
  return out
}
// How far along each category is (0..1) at scan progress r (0..1), the reference's shape.
function scanShape(r) {
  var S = r * 357.8, kv = keyValues(S), out = []
  for (var j = 0; j < 9; j++) out.push(clamp(kv.v[j] * S / kv.sum / KEYS[KEYS.length - 1][1][j]))
  return out
}
// The reference's scan progress (counter as a share of the final) at T.
function scanProgress(T) { return clamp(pw(SCAN_S, T) / 357.8) }

function hoverW(T) {
  var w = {}
  for (var c = 0; c < CATS.length; c++) w[CATS[c].k] = 0
  for (var i = 0; i < HOVER.length; i++) {
    var h = HOVER[i]
    w[h[2]] = Math.max(w[h[2]], clamp((T - h[0]) / FADE) * clamp((h[1] + FADE - T) / FADE))
  }
  return w
}

// ctx: { sizes[9], total, used, cacheFreed, trashFreed }, scan: { vals[9] } for a real scan
function stateAt(T, D, scan, hover, clk) {
  T = ((T % LOOP) + LOOP) % LOOP
  var st = { T: T, vals: D.sizes.slice(), phase: "idle" }
  var S = D.used
  var fCache = D.cacheFreed, fTrash = D.trashFreed
  if (T < 4.75) {
    st.phase = "scan"
    if (scan) { st.vals = scan.vals.slice(); S = 0; for (var q = 0; q < 9; q++) S += st.vals[q] }
    else { S = pw(SCAN_S, T); st.vals = scanValues(S) }
  }
  if (T >= 11.9) {
    st.phase = "clear"
    var fc = fCache > 0 ? clamp((357.8 - pw(CLEAR_S, T)) / 45.6) : 1
    S = D.used - fCache * fc
    st.vals[7] = D.sizes[7] - fCache * fc
  }
  if (T >= 14.95) {
    st.phase = "trash"
    var ft = fTrash > 0 ? clamp((312.2 - pw(TRASH_S, T)) / 31.4) : 1
    S = D.used - fCache - fTrash * ft
    st.vals[7] = D.sizes[7] - fCache
    st.vals[8] = Math.max(0, D.sizes[8] - fTrash * ft)
  }
  st.S = S
  st.hover = hover; st.clk = clk
  var hm = 0
  for (var k in hover) hm = Math.max(hm, hover[k])
  st.hmax = hm
  return st
}
// Just the category values at T, for particles that spawn along the shrinking edge.
function valsAt(T, D) {
  T = ((T % LOOP) + LOOP) % LOOP
  var v = D.sizes.slice()
  if (T >= 11.9) { var fc = D.cacheFreed > 0 ? clamp((357.8 - pw(CLEAR_S, T)) / 45.6) : 1; v[7] = D.sizes[7] - D.cacheFreed * fc }
  if (T >= 14.95) { var ft = D.trashFreed > 0 ? clamp((312.2 - pw(TRASH_S, T)) / 31.4) : 1; v[7] = D.sizes[7] - D.cacheFreed; v[8] = Math.max(0, D.sizes[8] - D.trashFreed * ft) }
  return v
}

/* ---------- ordered Bayer 8x8 (dithercn dither-core) ---------- */
var B8 = (function () {
  var size = 8, r = []
  for (var y = 0; y < size; y++) for (var x = 0; x < size; x++) {
    var rank = 0
    for (var bit = 1; bit < size; bit *= 2) {
      var xb = Math.floor(x / bit) % 2, yb = Math.floor(y / bit) % 2
      rank = rank * 4 + 2 * ((xb + yb) % 2) + yb
    }
    r[y * size + x] = rank
  }
  return r
})()
function thr(x, y) { return (B8[(((y % 8) + 8) % 8) * 8 + (((x % 8) + 8) % 8)] + 0.5) / 64 }

// Tone (0..1) of row r in a segment: the category's own vertical profile, measured from the
// reference, times f (breathing, dimming, scan boost); solid first and last rows.
function toneAt(r, prof, f, h) {
  if (r === 0) return 1
  if (r >= ROWS - 1) return 1
  var fromBottom = ROWS - 1 - r
  var t = prof[r] * f
  t = t * (1 + h * P.hoverA) + h * P.hoverB
  if (fromBottom === 1) t = Math.max(t, 0.6)
  if (fromBottom === 2) t = Math.max(t, 0.28)
  if (r === 1) t = Math.max(t, 0.4 * Math.min(1, f))
  return t
}
var mix = function (a, b, t) { return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t] }
var qc = function (c, a) { return Qt.rgba(c[0] / 255, c[1] / 255, c[2] / 255, a) }
var hex2 = function (v) { v = Math.max(0, Math.min(255, v | 0)); return (v < 16 ? "0" : "") + v.toString(16) }
var hexc = function (r, g, b) { return "#" + hex2(r) + hex2(g) + hex2(b) }
var rgba = function (c, a) { return "rgba(" + (c[0] | 0) + "," + (c[1] | 0) + "," + (c[2] | 0) + "," + a + ")" }

function rrect(ctx, x, y, w, h, r) { // r: [tl, tr, br, bl]
  var tl = r[0], tr = r[1], br = r[2], bl = r[3]
  ctx.beginPath()
  ctx.moveTo(x + tl, y)
  ctx.lineTo(x + w - tr, y)
  if (tr) ctx.arcTo(x + w, y, x + w, y + tr, tr)
  ctx.lineTo(x + w, y + h - br)
  if (br) ctx.arcTo(x + w, y + h, x + w - br, y + h, br)
  ctx.lineTo(x + bl, y + h)
  if (bl) ctx.arcTo(x, y + h, x, y + h - bl, bl)
  ctx.lineTo(x, y + tl)
  if (tl) ctx.arcTo(x, y, x + tl, y, tl)
  ctx.closePath()
}

/* ---------- the static track: dark well with the faint sub-grid ---------- */
function drawTrack(ctx, k) {
  ctx.setTransform(k, 0, 0, k, 0, 0)
  ctx.clearRect(0, 0, BW, BH)
  ctx.fillStyle = "#18191c"
  rrect(ctx, 0, 0, BW, BH, [22, 22, 22, 22]); ctx.fill()
  ctx.save(); rrect(ctx, 0, 0, BW, BH, [22, 22, 22, 22]); ctx.clip()
  ctx.fillStyle = "rgba(255,255,255,0.075)"
  for (var y = 1.8; y < BH; y += 3.6) for (var x = 1.8; x < BW; x += 3.6) ctx.fillRect(x - 0.7, y - 0.7, 1.4, 1.4)
  ctx.restore()
  ctx.strokeStyle = "#212225"; ctx.lineWidth = 1
  rrect(ctx, 0.5, 0.5, BW - 1, BH - 1, [22, 22, 22, 22]); ctx.stroke()
}

/* ---------- the coloured fill ---------- */
// returns the segment layout { segs, front } so hit-testing can use it
function drawBar(ctx, k, st, D) {
  var T = st.T
  ctx.setTransform(k, 0, 0, k, 0, 0)
  ctx.clearRect(0, 0, BW, BH)
  var pxPerGB = BW / D.total
  var x = 0, segs = []
  for (var i = 0; i < 9; i++) { var w = st.vals[i] * pxPerGB; segs.push({ c: CATS[i], i: i, x0: x, x1: x + w, w: w }); x += w }
  var fillW = x
  if (fillW < 1) { st.front = 0; return segs }
  var hov = st.hover, dimAmt = st.dimAmt || 0
  var scanning = st.phase === "scan"
  var headX = null, headKind = null
  if (scanning) { headX = fillW; headKind = "scan" }
  else if (st.phase === "clear" && T < 14.45) { headX = segs[7].x1; headKind = "caches" }
  else if (st.phase === "trash" && T < 17.35) { headX = segs[8].x1; headKind = "trash" }
  st.front = headX
  var scanFade = scanning ? 1 - sstep((T - 4.1) / 0.65) : 0
  var headAmt = headKind === "scan" ? scanFade : 1
  var R_L = 22, R_R = 9

  ctx.save()
  if (headKind === "scan") glowRect(ctx, k, 0, 0, fillW, BH, "rgba(255,255,255," + (P.scanShadow * headAmt) + ")", P.scanBlur, true)
  ctx.fillStyle = "#14151a"; rrect(ctx, 0, 0, fillW, BH, [R_L, R_R, R_R, R_L]); ctx.fill()
  rrect(ctx, 0, 0, fillW, BH, [R_L, R_R, R_R, R_L]); ctx.clip()

  for (var si = 0; si < segs.length; si++) {
    var s = segs[si]
    if (s.w < 0.6) continue
    var col = s.c.c
    var h = hov[s.c.k] || 0
    var lit = 0.86, bgA = 0.11, rimA = 0.9
    if (dimAmt > 0) {
      var d = dimAmt
      lit = lerp(0.86, P.litDim, d); lit = lerp(lit, 1.0, h)
      bgA = lerp(0.11, P.bgDim, d); bgA = lerp(bgA, P.hoverBg, h)
      rimA = lerp(0.9, P.rimDim, d); rimA = lerp(rimA, 1, h)
    }
    var g = ctx.createLinearGradient(0, 0, 0, BH)
    g.addColorStop(0, qc(col, bgA * 1.5 * P.bgScale)); g.addColorStop(0.55, qc(col, bgA * 0.8 * P.bgScale)); g.addColorStop(1, qc(col, bgA * 0.35 * P.bgScale))
    ctx.fillStyle = g; ctx.fillRect(s.x0, 0, s.w, BH)

    var breath = st.clk > 0 ? (0.8 + 0.2 * Math.sin(6.283 * (st.clk / 6.5 + s.i * 0.37))) / 0.8 : (T >= 11.8 ? pw(THIN, T) : 1)
    var baseTone = breath * lerp(1, P.toneDim, dimAmt * (1 - h)) * (1 + 0.4 * (1 - sstep((T - 4.2) / 1.1)) * (T < 5.4 ? 1 : 0))
    var prof = PROFILE[s.c.k]
    if (s.i === 8 && T >= 14.3 && T < 17.5) prof = TRASH_ARMED   // offered for emptying: the segment lights up
    var segHeadBoost = (headKind === "caches" || headKind === "trash") && (s.i === 7 || s.i === 8)
    var white = [255, 255, 255]
    var LIT = P.lit
    var yOff = (BH - ROWS * CELL) / 2 + (CELL - LIT) / 2
    var xOff = (CELL - LIT) / 2
    var styleNorm = rgba(col, lit * P.litA), styleRim = rgba(col, lit * Math.min(1, P.litA * 1.08))
    var dotMul = Math.min(1, Math.max(0, (breath - 0.2) / 0.8))
    var styleDot = rgba(mix(col, [255, 255, 255], 0.55), lerp(P.dotA, P.dotDim, dimAmt * (1 - h)) * dotMul)
    var dOff = (CELL - P.dotSize) / 2, dyOff = (BH - ROWS * CELL) / 2 + dOff
    var dsz = P.dotSize
    var offx = OFFS[s.i][0], offy = OFFS[s.i][1]
    var white = [255, 255, 255]
    var ncols = Math.ceil((s.x1 - s.x0) / CELL)
    // rows' lit masks over the 8 Bayer phases (tone only depends on the row, away from the head)
    var masks = []
    for (var r0 = 0; r0 < ROWS; r0++) {
      var t0 = toneAt(r0, prof, baseTone, h), m = 0
      for (var ph = 0; ph < 8; ph++) if (t0 > thr(ph, r0 + offy)) m |= (1 << ph)
      masks.push(m)
    }
    var headNear = headKind === "scan" ? (headX - s.x0 + P.wmRange > 0) : (segHeadBoost ? true : false)
    var litPath = [], rimPath = [], dotPath = []
    for (var ci = 0; ci < ncols; ci++) {
      var cx = s.x0 + ci * CELL
      var cw = Math.min(CELL, s.x1 - cx)
      var mid = cx + cw / 2
      var near = false, wmc = 0, kk0 = 0
      if (headKind === "scan") { var d0 = headX - mid; near = d0 < P.wmRange; if (near) wmc = Math.pow(clamp(1 - d0 / P.wmRange), P.wmPow) * headAmt }
      else if (segHeadBoost) { var d1 = Math.abs(headX - mid) * (mid > headX ? 1.4 : 1); kk0 = clamp(1 - d1 / P.headRange); near = kk0 > 0; if (near) wmc = Math.pow(kk0, P.headPow) }
      var bit = 1 << ((ci + offx) & 7)
      var lw = Math.min(LIT, cw)
      for (var r = 0; r < ROWS; r++) {
        var edge = (r === 0 || r === ROWS - 1)
        var uy = r * CELL + yOff
        if (!near || wmc <= 0) {
          if (masks[r] & bit) (edge ? rimPath : litPath).push(cx + xOff, uy, lw)
          else if (!edge && dotPath !== null && P.dotA > 0) dotPath.push(cx + dOff, r * CELL + dyOff, Math.min(dsz, cw))
        } else {
          var tone = toneAt(r, prof, baseTone, h)
          var tt = headKind === "scan" ? lerp(tone, 1, wmc) : lerp(tone, 1, kk0 * 0.75)
          var on = tt > thr(ci + offx, r + offy)
          if (wmc > 0.05 && !on) { ctx.fillStyle = rgba(mix(col, white, 0.7), wmc * 0.28); ctx.fillRect(cx + xOff, uy, lw, LIT) }
          if (on) {
            var cc = mix(col, white, Math.min(1, wmc * P.wmMix)), a = lerp(lit, 1, wmc)
            ctx.fillStyle = rgba(cc, a * (edge ? 0.95 : 0.88)); ctx.fillRect(cx + xOff, uy, lw, LIT)
          } else if (!edge && P.dotA > 0) dotPath.push(cx + dOff, r * CELL + dyOff, Math.min(dsz, cw))
        }
      }
    }
    var drawAll = function (list, style, size) {
      if (!list.length) return
      ctx.fillStyle = style; ctx.beginPath()
      for (var q = 0; q < list.length; q += 3) ctx.rect(list[q], list[q + 1], list[q + 2], size)
      ctx.fill()
    }
    drawAll(dotPath, styleDot, dsz)
    drawAll(litPath, styleNorm, LIT)
    drawAll(rimPath, styleRim, LIT)
    ctx.fillStyle = rgba(col, rimA); ctx.fillRect(s.x0, 0, s.w, 2); ctx.fillRect(s.x0, BH - 2, s.w, 2)
    if (h > 0.05 && s.c.k === "sys") { ctx.fillStyle = rgba([255, 255, 255], 0.5 * h); ctx.fillRect(s.x0, 0, s.w, 2); ctx.fillRect(s.x0, BH - 2, s.w, 2) }
  }
  for (var j = 1; j < segs.length; j++) {
    var sj = segs[j]
    if (sj.w > 0.6 && segs[j - 1].w > 0.6) {
      var hh = Math.max(hov[sj.c.k] || 0, hov[segs[j - 1].c.k] || 0)
      ctx.fillStyle = "rgba(255,255,255," + (0.30 + hh * 0.25) + ")"; ctx.fillRect(sj.x0 - 0.5, 0, 1, BH)
    }
  }
  if (headKind && headKind !== "scan") {
    var gg = ctx.createLinearGradient(headX - 14, 0, headX, 0)
    gg.addColorStop(0, "rgba(255,255,255,0)"); gg.addColorStop(1, "rgba(255,255,255,.28)")
    ctx.fillStyle = gg; ctx.fillRect(headX - 14, 0, 14, BH)
  }
  ctx.restore()

  var first = null, last = null
  for (var f = 0; f < segs.length; f++) if (segs[f].w > 0.6) { first = segs[f]; break }
  for (var l = segs.length - 1; l >= 0; l--) if (segs[l].w > 0.6) { last = segs[l]; break }
  ctx.save()
  ctx.lineWidth = 2
  var a1 = dimAmt > 0 ? lerp(0.9, 0.3, dimAmt) : 0.9
  ctx.strokeStyle = rgba(first.c.c, lerp(a1, 1, hov[first.c.k] || 0))
  ctx.beginPath(); ctx.moveTo(first.w > R_L ? R_L : 0, 1); ctx.arcTo(1, 1, 1, R_L, R_L - 1); ctx.arcTo(1, BH - 1, R_L, BH - 1, R_L - 1); ctx.lineTo(first.w > R_L ? R_L : first.w, BH - 1); ctx.stroke()
  ctx.strokeStyle = rgba(last.c.c, lerp(a1, 1, hov[last.c.k] || 0))
  var rx = fillW - 1
  ctx.beginPath(); ctx.moveTo(Math.max(rx - R_R, last.x0), 1); ctx.arcTo(rx, 1, rx, R_R, R_R - 1); ctx.arcTo(rx, BH - 1, rx - R_R, BH - 1, R_R - 1); ctx.lineTo(Math.max(rx - R_R, last.x0), BH - 1); ctx.stroke()
  ctx.restore()

  if (headKind === "scan" && headAmt > 0.02) {
    var g3 = ctx.createLinearGradient(headX - 8, 0, headX, 0)
    g3.addColorStop(0, "rgba(255,255,255,0)"); g3.addColorStop(1, "rgba(255,250,245," + (P.headLine * headAmt) + ")")
    ctx.fillStyle = g3; ctx.fillRect(headX - 8, 2, 8, BH - 4)
  }
  return segs
}

/* ---------- glows and particles, on a canvas that bleeds past the bar ---------- */
// ox, oy: where the card's origin sits on this canvas (design units).
function drawFx(ctx, k, ox, oy, fw, fh, st, D, glowRect) {
  ctx.setTransform(k, 0, 0, k, 0, 0)
  var T = st.T
  var bx = ox + BAR_X, by = oy + BAR_Y
  var ppg = BW / D.total
  var gx = 0, i, fillW = 0
  for (i = 0; i < 9; i++) fillW += st.vals[i] * ppg
  // the glows light the air around the bar, never its inside
  ctx.save()
  ctx.beginPath()
  ctx.moveTo(0, 0); ctx.lineTo(fw, 0); ctx.lineTo(fw, fh); ctx.lineTo(0, fh); ctx.closePath()
  if (P.glowClip && fillW > 1) { ctx.moveTo(bx, by); ctx.lineTo(bx, by + BH); ctx.lineTo(bx + fillW, by + BH); ctx.lineTo(bx + fillW, by); ctx.closePath() }
  ctx.clip()
  for (i = 0; i < 9; i++) {
    var w = st.vals[i] * ppg, h = st.hover[CATS[i].k] || 0
    if (h > 0.03 && st.dimAmt > 0 && w > 1) glowRect(ctx, k, bx + gx, by, w, BH, rgba(CATS[i].c, (CATS[i].k === "sys" ? 0.55 : 1) * P.glowHover * h), 34)
    gx += w
  }
  if (!(st.dimAmt > 0) && st.phase !== "scan") {
    var gx2 = 0
    for (i = 0; i < 9; i++) {
      var w2 = st.vals[i] * ppg
      if (w2 > 1) glowRect(ctx, k, bx + gx2, by + 1, w2, BH - 2, rgba(CATS[i].c, P.glowIdle), 16)
      gx2 += w2
    }
  }
  if (st.phase === "scan" && fillW > 1) {
    var kk = 1 - sstep((T - 4.1) / 0.65)
    glowRect(ctx, k, bx, by, fillW, BH, "rgba(255,255,255," + (P.glowScan * kk) + ")", P.glowScanBlur)
  }
  ctx.restore()
  var kinds = [
    { t0: 11.9, t1: 14.3, pal: [[255,166,92],[255,214,170],[255,255,255],[249,115,22]], seed: 1, seg: 7, on: D.cacheFreed > 0 },
    { t0: 15.0, t1: 17.3, pal: [[255,120,130],[255,200,205],[255,255,255],[239,68,68]], seed: 7, seg: 8, on: D.trashFreed > 0 }
  ]
  var life = 0.9, rate = P.pRate
  for (var q = 0; q < 2; q++) {
    var kd = kinds[q]
    if (!kd.on) continue
    var kmin = Math.floor(Math.max(kd.t0, T - life) * rate), kmax = Math.floor(Math.min(kd.t1, T) * rate)
    for (var n = kmin; n <= kmax; n++) {
      var ts = n / rate
      if (ts < kd.t0 || ts > kd.t1) continue
      var age = T - ts
      if (age < 0 || age > life) continue
      var r1 = hash(n + kd.seed * 1000), r2 = hash(n * 1.7 + kd.seed * 13), r3 = hash(n * 2.3 + 5 + kd.seed), r4 = hash(n * 3.1 + 9), r5 = hash(n * 0.7 + kd.seed * 3)
      var vals = valsAt(ts, D), xf = 0
      for (var m = 0; m <= kd.seg; m++) xf += vals[m] * ppg
      var fadeIn = clamp((ts - kd.t0) / 0.25), fadeOut = clamp((kd.t1 - ts) / 0.7)
      var amp = Math.min(fadeIn, fadeOut)
      if (r5 > amp) continue
      var px0 = xf + (r1 - P.pBias) * P.pSpread - 5, py0 = r2 * BH
      var vy = -(50 + r3 * 240 * (0.4 + 0.6 * r4)), vx = (r1 - 0.5) * 36 - 8
      var px = px0 + vx * age, py = py0 + vy * age + 260 * age * age * 0.18
      var a = Math.pow(1 - age / life, 0.85) * (0.7 + 0.3 * r4) * P.pAlpha
      var sz = (r3 < 0.7 ? 3.6 : r3 < 0.95 ? 5.4 : 7.2) * (1 - 0.2 * age)
      var col = kd.pal[Math.floor(r4 * kd.pal.length) % kd.pal.length]
      ctx.fillStyle = rgba(col, a)
      ctx.fillRect(bx + Math.round(px / 3.6) * 3.6, by + Math.round(py / 3.6) * 3.6, sz, sz)
    }
  }
}

// A soft coloured glow around a rect, drawn as nested translucent rounded rects whose summed
// alpha follows a Gaussian edge (a real shadowBlur costs a CPU blur on every repaint).
// color is "rgba(r,g,b,a)" with a the peak alpha (the glow's strength at the rect's edge is a/2).
var ERFC_X = [0, 0.35, 0.7, 1.05, 1.4, 1.75, 2.1, 2.5, 3]
function erfc(x) { // Abramowitz-Stegun 7.1.26
  var t = 1 / (1 + 0.3275911 * Math.abs(x))
  var y = 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * Math.exp(-x * x)
  return x >= 0 ? 1 - y : 1 + y
}
function glowRect(ctx, k, x, y, w, h, color, blur, plain) {
  var m = /rgba\((\d+),(\d+),(\d+),([0-9.]+)\)/.exec(color)
  if (!m) return
  var a = parseFloat(m[4]), sigma = blur / 2, n = ERFC_X.length
  ctx.save()
  if (!plain) ctx.globalCompositeOperation = "lighter"
  for (var i = n - 1; i >= 0; i--) {
    var e = ERFC_X[i] * sigma * 1.4142
    var g0 = 0.5 * erfc(ERFC_X[i]), g1 = i + 1 < n ? 0.5 * erfc(ERFC_X[i + 1]) : 0
    var alpha = a * (g0 - g1)
    if (alpha < 0.002) continue
    ctx.fillStyle = "rgba(" + m[1] + "," + m[2] + "," + m[3] + "," + alpha.toFixed(4) + ")"
    rrect(ctx, x - e, y - e, w + 2 * e, h + 2 * e, [e, e, e, e])
    ctx.fill()
  }
  ctx.restore()
}

/* ---------- what the card shows at a given moment (everything but the canvases) ---------- */
// live: { on, dim, stage, hover } ; returns plain numbers/strings for the QML bindings.
function view(st, D, live, cats, ctxs) {
  var T = st.T, v = {}
  var hovering = live.on ? live.dim > 0.01 : ((T >= 5.4 && T < HOV_END) || (T >= BTN_HOV0 && T < BTN_HOV1))
  var dimmed = live.on ? live.dim : Math.max(clamp((T - 5.4) / 0.15) * (1 - clamp((T - 10.2) / 0.3)), clamp((T - 11.4) / 0.12) * (1 - clamp((T - 11.75) / 0.15)))
  st.dimAmt = dimmed
  v.hovering = hovering
  v.rows = []
  for (var i = 0; i < 9; i++) {
    var hv = hovering ? (st.hover[CATS[i].k] || 0) : 0
    var rd = dimmed * (1 - hv)      // how far this row is pushed back while another is lit
    v.rows.push({
      hv: hv,
      nameCol: hexc(lerp(lerp(223, 138, rd), 255, hv), lerp(lerp(224, 139, rd), 255, hv), lerp(lerp(227, 142, rd), 255, hv)),
      valCol: hexc(lerp(lerp(130, 86, rd), 139, hv), lerp(lerp(130, 87, rd), 140, hv), lerp(lerp(133, 90, rd), 143, hv)),
      icon: lerp(lerp(0.75, 0.41, rd), 1, hv), info: hv
    })
  }
  var busy = live.on ? (live.stage === "scan" || live.stage === "settle" || live.stage === "clear" || live.stage === "trash") : ((T < 4.75) || (T >= 11.9 && T < 14.5) || (T >= 14.95 && T < 17.5))
  v.busy = busy
  v.rescanO = busy ? 0.42 : 0.82
  v.rescanRot = busy ? (T * 360) % 360 : 0

  var idleO = 0
  if (T >= 4.85 && T < 5.35) idleO = 0.55 * sstep((T - 4.85) / 0.15) * (1 - sstep((T - 5.1) / 0.2))
  if (T >= 10.4 && T < 11.45) idleO = sstep((T - 10.4) / 0.15) * (1 - sstep((T - 11.2) / 0.2))
  if (live.on) idleO = live.stage === "idle1" ? (1 - Math.min(1, live.dim)) : 0
  v.idleO = idleO

  var scanO = 0, label = "Calculating", path = ""
  var sp = D.scanPaths, cp = D.clearPaths, tp = D.trashPaths
  if (T < 4.75) {
    scanO = 1 - sstep((T - 4.6) / 0.15)
    if (live.scanPath !== undefined && live.scanPath !== null) path = live.scanPath
    else for (var q = 0; q < sp.length; q++) if (T >= sp[q][0]) path = sp[q][1]
  } else if (T >= 11.8 && T < 14.5) {
    label = "Clearing caches"
    var ci = Math.min(9, Math.floor((T - 12.0) / 0.25)); if (ci < 0) ci = 0
    path = cp.length ? cp[ci % cp.length] : ""
    scanO = sstep((T - 11.8) / 0.2) * (1 - sstep((T - 14.4) / 0.1))
  } else if (T >= 14.95 && T < 17.45) {
    label = "Emptying the Trash"
    var ti = Math.max(0, Math.min(9, Math.floor((T - 15.0) / 0.25)))
    path = tp.length ? tp[ti % tp.length] : ""
    scanO = (0.45 + 0.55 * sstep((T - 14.95) / 0.2)) * (1 - sstep((T - 17.35) / 0.12))
  }
  v.scanO = scanO; v.scanLabel = label; v.scanPath = path

  var fo = 0, fa = "", fb = ""
  var availNow = D.total - D.used
  if (T >= 14.45 && T < 14.95) { fo = sstep((T - 14.45) / 0.2) * (1 - sstep((T - 14.85) / 0.1)); fa = "Freed " + D.cacheFreed.toFixed(1) + " GB."; fb = (availNow + D.cacheFreed).toFixed(1) + " GB available" }
  else if (T >= 17.45) { fo = sstep((T - 17.45) / 0.12); fa = "Freed " + D.trashFreed.toFixed(1) + " GB."; fb = (availNow + D.cacheFreed + D.trashFreed).toFixed(1) + " GB available" }
  if (live.on) {
    var free = 1 - Math.min(1, live.dim)
    if (live.stage === "idle2") { fo = free; fa = "Freed " + D.cacheFreed.toFixed(1) + " GB."; fb = (availNow + D.cacheFreed).toFixed(1) + " GB available" }
    else if (live.stage === "done") { fo = free; fa = "Freed " + D.trashFreed.toFixed(1) + " GB."; fb = (availNow + D.cacheFreed + D.trashFreed).toFixed(1) + " GB available" }
    else fo = 0
  }
  v.freedO = fo; v.freedA = fa; v.freedB = fb
  v.availIdle = availNow.toFixed(1) + " GB available"

  var ms = 0, mc = 0, mt = 0, md = 0, bc = 0, bt = 0
  if (T < 4.2) ms = 1
  else if (T < 4.7) { var k1 = sstep((T - 4.2) / 0.5); ms = 1 - k1; mc = k1; bc = k1 }
  else if (T < 11.85) { mc = 1; bc = 1 }
  else if (T < 14.45) { mc = 1; bc = lerp(1, 0.38, sstep((T - 11.85) / 0.15)) }
  else if (T < 14.8) { var k2 = sstep((T - 14.45) / 0.3); mc = 1 - k2; bc = (1 - k2) * 0.38; mt = k2; bt = k2 }
  else if (T < 15.0) { mt = 1; bt = lerp(1, 0.38, sstep((T - 14.95) / 0.05)) }
  else if (T < 17.4) { mt = 1; bt = 0.38 }
  else { var k3 = sstep((T - 17.4) / 0.2); mt = 1 - k3; bt = 0.38 * (1 - k3); md = k3 }
  v.ms = ms; v.mc = mc; v.mt = mt; v.md = md; v.bc = bc; v.bt = bt
  v.counter = st.S.toFixed(1) + " GB"
  return v
}
