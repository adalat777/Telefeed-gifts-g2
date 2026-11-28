import lottie from 'lottie-web/build/player/lottie_light_canvas'
const API = (import.meta.env.VITE_API as string | undefined) || 'http://localhost:8090'
type Var = { sharp: number; edge: number; edgeK: number; curve: (t: number) => number; dither: boolean }
const VARS: Var[] = [
  { sharp: 1.1, edge: 0, edgeK: 1, curve: (t) => 14 + 225 * t * t, dither: false },            // A — as now
  { sharp: 0, edge: 0, edgeK: 0, curve: (t) => 10 + 245 * Math.pow(t, 1.25), dither: false },   // B — light and shade only
  { sharp: 0, edge: 0, edgeK: 0, curve: (t) => 10 + 245 * Math.pow(t, 1.25), dither: true },    // C — 16 grey levels, dithered
  { sharp: 0.45, edge: 0, edgeK: 0.35, curve: (t) => 12 + 240 * Math.pow(t, 1.5), dither: false }, // D — in between
]
// 16 grey levels (the lens), Floyd–Steinberg — smooth gradients instead of bands
function dither(d: Uint8ClampedArray, size: number) {
  const g = new Float32Array(size * size); for (let p = 0; p < g.length; p++) g[p] = d[p * 4]
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    const p = y * size + x, o = g[p], q = Math.round(o / 17) * 17, e = o - q; g[p] = q
    if (x + 1 < size) g[p + 1] += e * 7 / 16
    if (y + 1 < size) { if (x > 0) g[p + size - 1] += e * 3 / 16; g[p + size] += e * 5 / 16; if (x + 1 < size) g[p + size + 1] += e / 16 }
  }
  for (let p = 0; p < g.length; p++) { const v = Math.max(0, Math.min(255, g[p])); d[p * 4] = d[p * 4 + 1] = d[p * 4 + 2] = v }
}
function lensify(bmp: CanvasImageSource & { width: number; height: number }, size: number, range: [number, number] | undefined, V: Var) {
      const LENS_SHARP = V.sharp, LENS_EDGE = V.edge, LENS_LEVELS = 0
      const c = document.createElement('canvas'); c.width = c.height = size
      const ctx = c.getContext('2d')!
      const k = Math.min(size / bmp.width, size / bmp.height)
      const w = Math.round(bmp.width * k), h = Math.round(bmp.height * k)
      // shrink in halves (1024 → 512 → 256 → size): much sharper than one big jump
      let src: CanvasImageSource = bmp, sw = bmp.width, sh = bmp.height
      while (sw / 2 > w) {
        const t = document.createElement('canvas'); t.width = Math.round(sw / 2); t.height = Math.round(sh / 2)
        const tc = t.getContext('2d')!; tc.imageSmoothingQuality = 'high'; tc.drawImage(src, 0, 0, t.width, t.height)
        src = t; sw = t.width; sh = t.height
      }
      ctx.imageSmoothingQuality = 'high'
      ctx.drawImage(src, Math.round((size - w) / 2), Math.round((size - h) / 2), w, h)
      const img = ctx.getImageData(0, 0, size, size)
      const d = img.data, N = size * size
      const lum = new Float32Array(N), alpha = new Float32Array(N), vals: number[] = []
      for (let p = 0; p < N; p++) {
        const i = p * 4
        alpha[p] = d[i + 3] / 255
        lum[p] = 0.3 * d[i] + 0.59 * d[i + 1] + 0.11 * d[i + 2]
        if (alpha[p] > 0.5) vals.push(lum[p])
      }
      vals.sort((a, b) => a - b)
      const lo = range ? range[0] : vals.length ? vals[Math.floor(vals.length * 0.04)] : 0
      const hi = range ? range[1] : vals.length ? vals[Math.floor(vals.length * 0.97)] : 255
      const span = Math.max(20, hi - lo)
      const tone = new Float32Array(N)
      for (let p = 0; p < N; p++) tone[p] = Math.min(1, Math.max(0, (lum[p] - lo) / span)) * alpha[p]
      const sharp = new Float32Array(tone)                       // unsharp mask: details and small shapes pop
      for (let y = 1; y < size - 1; y++) for (let x = 1; x < size - 1; x++) {
        const p = y * size + x
        const blur = (tone[p - 1] + tone[p + 1] + tone[p - size] + tone[p + size]) / 4
        sharp[p] = Math.min(1, Math.max(0, tone[p] + LENS_SHARP * (tone[p] - blur)))
      }
      tone.set(sharp)
      for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
        const p = y * size + x, i = p * 4
        let e = 0
        if (x > 0 && y > 0 && x < size - 1 && y < size - 1) {
          const t = tone
          const gx = t[p - size + 1] + 2 * t[p + 1] + t[p + size + 1] - t[p - size - 1] - 2 * t[p - 1] - t[p + size - 1]
          const gy = t[p + size - 1] + 2 * t[p + size] + t[p + size + 1] - t[p - size - 1] - 2 * t[p - size] - t[p - size + 1]
          e = Math.min(1, Math.hypot(gx, gy) * 0.9) * V.edgeK
          if (LENS_EDGE) e = e > LENS_EDGE ? 1 : e * 0.4               // 28.11: crisp outlines instead of soft halos
        }
        let t0 = tone[p] / Math.max(alpha[p], 0.01)
        if (LENS_LEVELS) t0 = Math.round(t0 * LENS_LEVELS) / LENS_LEVELS  // 28.11: flat tone areas — no grainy texture
        const v = V.curve(t0) * (1 - 0.85 * e)
        d[i] = d[i + 1] = d[i + 2] = v; d[i + 3] = Math.round(alpha[p] * 255)
      }
      if (V.dither) dither(d, size)
      ctx.putImageData(img, 0, 0)
      return { c, range: [lo, hi] as [number, number] }
}


function green(c: HTMLCanvasElement) {      // how the G2 shows grey: green light
  const o = document.createElement('canvas'); o.width = c.width; o.height = c.height
  const x = o.getContext('2d')!; x.drawImage(c, 0, 0); const im = x.getImageData(0, 0, o.width, o.height), d = im.data
  for (let i = 0; i < d.length; i += 4) { const v = d[i] * d[i + 3] / 255; d[i] = v * 0.22; d[i + 1] = v; d[i + 2] = v * 0.32; d[i + 3] = 255 }
  x.putImageData(im, 0, 0); return o
}
async function row(slug: string, title: string) {
  const r = await fetch(`${API}/model-anim?slug=${encodeURIComponent(slug)}`); if (!r.ok) return
  const data = await r.json()
  const box = document.createElement('div'); box.style.cssText = 'position:fixed;left:-9999px;width:512px;height:512px'; document.body.appendChild(box)
  const a = lottie.loadAnimation({ container: box, renderer: 'canvas', loop: false, autoplay: false, animationData: data })
  await new Promise((res) => a.addEventListener('DOMLoaded', res))
  a.goToAndStop(Math.round(a.totalFrames * 0.35), true)
  const cv = box.querySelector('canvas')!
  const tr = document.createElement('tr')
  const cell = (c: HTMLCanvasElement, cls = '', note = '') => { const td = document.createElement('td'); td.className = cls; const k = document.createElement('canvas'); k.width = k.height = 216; k.getContext('2d')!.drawImage(c, 0, 0, 216, 216); td.appendChild(k); if (note) { const n = document.createElement('div'); n.className = 'n'; n.textContent = note; td.appendChild(n) } tr.appendChild(td) }
  const orig = document.createElement('canvas'); orig.width = orig.height = 216; orig.getContext('2d')!.drawImage(cv, 0, 0, 216, 216)
  cell(orig, 'o', title)
  for (const V of VARS) cell(green(lensify(cv, 216, undefined, V).c))
  document.getElementById('t')!.appendChild(tr)
}
const slugs = new URLSearchParams(location.search).get('s') || 'LolPop-333712,SnoopDogg-582613,SwagBag-102092'
;(async () => { for (const s of slugs.split(',')) await row(s, s.replace(/-(\d+)$/, ' #$1')); (window as unknown as { done: boolean }).done = true })()
