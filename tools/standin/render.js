// -----------------------------------------------------------------------
// Draws the stand-in's screen snapshots as PNGs, so screens can be looked
// at and compared with docs/ui/mockups/ without ITGmania.
//
//   set STANDIN_SNAP=<folder>   (PowerShell: $env:STANDIN_SNAP="<folder>")
//   lua5.1 tools/standin/standin.lua
//   node tools/standin/render.js <folder>
//
// Each <screen>_<n>.json in the folder becomes <screen>_<n>.png at
// 1280x720 (the mock-ups' size). Quads, pixel icons and text are drawn
// with the theme's own font textures; anything else the engine draws
// (song banners, the notefield, Simply Love's own actors) isn't there.
// No packages needed.
// -----------------------------------------------------------------------

const fs = require("fs");
const path = require("path");
const zlib = require("zlib");

const THEME = path.join(__dirname, "..", "..");
const OUT_W = 1280, OUT_H = 720;

// ----------------------------------------------------------------- PNG

const crcTable = (() => {
	const t = new Uint32Array(256);
	for (let n = 0; n < 256; n++) {
		let c = n;
		for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
		t[n] = c >>> 0;
	}
	return t;
})();
const crc32 = (buf) => {
	let c = 0xffffffff;
	for (const b of buf) c = crcTable[(c ^ b) & 0xff] ^ (c >>> 8);
	return (c ^ 0xffffffff) >>> 0;
};

const readPng = (file) => {
	const buf = fs.readFileSync(file);
	let pos = 8, w, h, type, depth, idat = [], palette, trns;
	while (pos < buf.length) {
		const len = buf.readUInt32BE(pos), name = buf.toString("ascii", pos + 4, pos + 8);
		const data = buf.subarray(pos + 8, pos + 8 + len);
		if (name === "IHDR") { w = data.readUInt32BE(0); h = data.readUInt32BE(4); depth = data[8]; type = data[9]; }
		else if (name === "PLTE") palette = data;
		else if (name === "tRNS") trns = data;
		else if (name === "IDAT") idat.push(data);
		pos += 12 + len;
	}
	if (depth !== 8) throw new Error(file + ": only 8-bit PNGs");
	const channels = { 0: 1, 2: 3, 3: 1, 4: 2, 6: 4 }[type];
	const raw = zlib.inflateSync(Buffer.concat(idat));
	const stride = w * channels, px = new Uint8Array(w * h * 4);
	const prev = new Uint8Array(stride), cur = new Uint8Array(stride);
	for (let y = 0; y < h; y++) {
		const f = raw[y * (stride + 1)];
		for (let i = 0; i < stride; i++) {
			const x = raw[y * (stride + 1) + 1 + i];
			const a = i >= channels ? cur[i - channels] : 0, b = prev[i], c = i >= channels ? prev[i - channels] : 0;
			let v;
			if (f === 0) v = x;
			else if (f === 1) v = x + a;
			else if (f === 2) v = x + b;
			else if (f === 3) v = x + ((a + b) >> 1);
			else { const p = a + b - c, pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c); v = x + (pa <= pb && pa <= pc ? a : pb <= pc ? b : c); }
			cur[i] = v & 0xff;
		}
		for (let x = 0; x < w; x++) {
			const o = (y * w + x) * 4, s = x * channels;
			if (type === 6) { px[o] = cur[s]; px[o + 1] = cur[s + 1]; px[o + 2] = cur[s + 2]; px[o + 3] = cur[s + 3]; }
			else if (type === 2) { px[o] = cur[s]; px[o + 1] = cur[s + 1]; px[o + 2] = cur[s + 2]; px[o + 3] = 255; }
			else if (type === 4) { px[o] = px[o + 1] = px[o + 2] = cur[s]; px[o + 3] = cur[s + 1]; }
			else if (type === 0) { px[o] = px[o + 1] = px[o + 2] = cur[s]; px[o + 3] = 255; }
			else { const i = cur[s]; px[o] = palette[i * 3]; px[o + 1] = palette[i * 3 + 1]; px[o + 2] = palette[i * 3 + 2]; px[o + 3] = trns && i < trns.length ? trns[i] : 255; }
		}
		prev.set(cur);
	}
	return { w, h, px };
};

const writePng = (file, w, h, px) => {
	const raw = Buffer.alloc((w * 4 + 1) * h);
	for (let y = 0; y < h; y++) {
		raw[y * (w * 4 + 1)] = 0;
		Buffer.from(px.buffer, y * w * 4, w * 4).copy(raw, y * (w * 4 + 1) + 1);
	}
	const chunk = (name, data) => {
		const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
		const body = Buffer.concat([Buffer.from(name, "ascii"), data]);
		const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(body));
		return Buffer.concat([len, body, crc]);
	};
	const ihdr = Buffer.alloc(13);
	ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 6;
	fs.writeFileSync(file, Buffer.concat([
		Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
		chunk("IHDR", ihdr), chunk("IDAT", zlib.deflateSync(raw)), chunk("IEND", Buffer.alloc(0)),
	]));
};

// --------------------------------------------------------------- fonts

const fonts = {};
const loadFont = (name) => {
	if (fonts[name] !== undefined) return fonts[name];
	const dir = path.join(THEME, "Fonts", path.dirname(name));
	const base = path.basename(name);
	const ini = path.join(dir, base + ".ini");
	const png = fs.existsSync(dir) && fs.readdirSync(dir).find((f) => f.startsWith(base + " ") && f.endsWith(".png"));
	if (!fs.existsSync(ini) || !png) return (fonts[name] = null);
	const m = /(\d+)x(\d+)(?: \(res (\d+)x(\d+)\))?\.png$/.exec(png);
	const tex = readPng(path.join(dir, png));
	const cols = +m[1], rows = +m[2];
	const resW = m[3] ? +m[3] : tex.w, resH = m[4] ? +m[4] : tex.h;
	const f = { tex, cols, rows, cellW: resW / cols, cellH: resH / rows, texScale: tex.w / resW,
		widths: {}, index: {}, ls: 20, base: 16, top: 4, exL: 0, exR: 0 };
	const idxW = {};
	for (const line of fs.readFileSync(ini, "utf8").split(/\r?\n/)) {
		let mm;
		if ((mm = /^Line (\d+)=(.*)$/.exec(line))) [...mm[2]].forEach((ch, i) => { f.index[ch] = +mm[1] * 16 + i; });
		else if ((mm = /^(\d+)=(\d+)$/.exec(line))) idxW[+mm[1]] = +mm[2];
		else if ((mm = /^LineSpacing=(\d+)/.exec(line))) f.ls = +mm[1];
		else if ((mm = /^Baseline=(\d+)/.exec(line))) f.base = +mm[1];
		else if ((mm = /^Top=(\d+)/.exec(line))) f.top = +mm[1];
		else if ((mm = /^DrawExtraPixelsLeft=(\d+)/.exec(line))) f.exL = +mm[1];
		else if ((mm = /^DrawExtraPixelsRight=(\d+)/.exec(line))) f.exR = +mm[1];
	}
	for (const [ch, i] of Object.entries(f.index)) f.widths[ch] = idxW[i] != null ? idxW[i] : f.cellW;
	f.fallback = f.widths["M"] || f.cellW;
	return (fonts[name] = f);
};
const lineWidth = (f, s) => [...s].reduce((w, ch) => w + (f.widths[ch] != null ? f.widths[ch] : f.fallback), 0);

// -------------------------------------------------------------- canvas

const render = (snap) => {
	const K = OUT_W / snap.w, KY = OUT_H / snap.h;
	const px = new Uint8Array(OUT_W * OUT_H * 4);
	for (let i = 0; i < OUT_W * OUT_H; i++) px[i * 4 + 3] = 255;
	const blend = (x, y, r, g, b, a) => {
		if (x < 0 || y < 0 || x >= OUT_W || y >= OUT_H || a <= 0) return;
		const o = (y * OUT_W + x) * 4;
		px[o] = px[o] * (1 - a) + r * 255 * a;
		px[o + 1] = px[o + 1] * (1 - a) + g * 255 * a;
		px[o + 2] = px[o + 2] * (1 - a) + b * 255 * a;
	};
	const fill = (l, t, w, h, c) => {
		const x0 = Math.round(l * K), y0 = Math.round(t * KY), x1 = Math.round((l + w) * K), y1 = Math.round((t + h) * KY);
		for (let y = Math.max(0, y0); y < Math.min(OUT_H, y1); y++)
			for (let x = Math.max(0, x0); x < Math.min(OUT_W, x1); x++) blend(x, y, c[0], c[1], c[2], c[3]);
	};
	for (const it of snap.items) {
		if (it.k === "q") fill(it.l, it.t, it.w, it.h, it.c);
		else if (it.k === "v") {
			const rad = (it.rot || 0) * Math.PI / 180, cs = Math.cos(rad), sn = Math.sin(rad);
			for (let i = 0; i + 3 < it.verts.length; i += 4) {
				const q = it.verts.slice(i, i + 4).map((v) => {
					const vx = v[0] * it.sx, vy = v[1] * it.sy;
					return [it.x + vx * cs - vy * sn, it.y + vx * sn + vy * cs];
				});
				const xs = q.map((p) => p[0]), ys = q.map((p) => p[1]);
				const c = it.verts[i];
				const l = Math.min(...xs), t = Math.min(...ys);
				// the actor's diffuse multiplies the vertex colors
				const k = it.c;
				fill(l, t, Math.max(...xs) - l, Math.max(...ys) - t, [c[2] * k[0], c[3] * k[1], c[4] * k[2], c[5] * k[3]]);
			}
		} else if (it.k === "t") {
			const f = loadFont(it.font);
			if (!f) continue;
			const vs = it.vs || 0;
			const blockH = (it.lines.length - 1) * (f.ls + vs) + (f.base - f.top);
			const widths = it.lines.map((l) => lineWidth(f, l));
			const blockW = Math.max(...widths);
			const left = it.x - it.ha * blockW * it.sx;
			const top = it.y - it.va * blockH * it.sy;
			it.lines.forEach((line, li) => {
				let pen = left + it.ha * (blockW - widths[li]) * it.sx;
				const cellTop = top + (li * (f.ls + vs) - f.top) * it.sy;
				for (const ch of line) {
					const gw = f.widths[ch] != null ? f.widths[ch] : f.fallback;
					const idx = f.index[ch];
					if (idx != null) {
						// the glyph is centered in its cell; draw its width plus the extra pixels
						const cx0 = (idx % 16) * f.cellW + (f.cellW - gw) / 2 - f.exL;
						const cy0 = Math.floor(idx / 16) * f.cellH;
						const gwDraw = gw + f.exL + f.exR;
						const sx0 = pen - f.exL * it.sx;
						const ox0 = Math.floor(sx0 * K), ox1 = Math.ceil((sx0 + gwDraw * it.sx) * K);
						const oy0 = Math.floor(cellTop * KY), oy1 = Math.ceil((cellTop + f.cellH * it.sy) * KY);
						for (let oy = oy0; oy < oy1; oy++) {
							const v = ((oy + 0.5) / KY - cellTop) / it.sy;
							if (v < 0 || v >= f.cellH) continue;
							for (let ox = ox0; ox < ox1; ox++) {
								const u = ((ox + 0.5) / K - sx0) / it.sx;
								if (u < 0 || u >= gwDraw) continue;
								const tx = Math.floor((cx0 + u) * f.texScale), ty = Math.floor((cy0 + v) * f.texScale);
								if (tx < 0 || ty < 0 || tx >= f.tex.w || ty >= f.tex.h) continue;
								const o = (ty * f.tex.w + tx) * 4;
								const a = (f.tex.px[o + 3] / 255) * it.c[3];
								blend(ox, oy, it.c[0] * f.tex.px[o] / 255, it.c[1] * f.tex.px[o + 1] / 255, it.c[2] * f.tex.px[o + 2] / 255, a);
							}
						}
					}
					pen += gw * it.sx;
				}
			});
		}
	}
	return px;
};

const dir = process.argv[2];
if (!dir) { console.log("usage: node tools/standin/render.js <snapshot folder>"); process.exit(1); }
for (const file of fs.readdirSync(dir).filter((f) => f.endsWith(".json")).sort()) {
	const snap = JSON.parse(fs.readFileSync(path.join(dir, file), "utf8"));
	writePng(path.join(dir, file.replace(/\.json$/, ".png")), OUT_W, OUT_H, render(snap));
	console.log("drew " + file.replace(/\.json$/, ".png"));
}
