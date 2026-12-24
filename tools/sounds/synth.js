// -----------------------------------------------------------------------
// The 8-bit synth shared by make-sounds.js (sound effects) and
// make-music.js (the map and shop music): square waves, a triangle and
// noise, like an old console's sound chip, written as 16-bit mono WAV.
// -----------------------------------------------------------------------

const fs = require("fs");

const RATE = 22050;

// note names to Hz: "C5", "F#4", "Bb3"
const SEMI = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
const hz = (name) => {
	const m = /^([A-G])([#b]?)(-?\d)$/.exec(name);
	if (!m) throw new Error("bad note " + name);
	let n = SEMI[m[1]] + (m[2] === "#" ? 1 : m[2] === "b" ? -1 : 0) + (Number(m[3]) + 1) * 12;
	return 440 * Math.pow(2, (n - 69) / 12);
};

// a small seeded random, so noise and the reroll shuffle are the same
// every time the script runs
let seed = 12345;
const rand = () => { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed / 0x7fffffff; };

// One note. n: { at (s), len (s), note or freq, to (note to slide to),
// wave: "square" | "triangle" | "noise", duty (square, 0-1), vol (0-1),
// decay: 0 keeps the volume, 1 fades to nothing by the end, vib (Hz of
// vibrato) }
const render = (notes) => {
	let end = 0;
	for (const n of notes) end = Math.max(end, n.at + n.len);
	const out = new Float32Array(Math.ceil((end + 0.02) * RATE));
	for (const n of notes) {
		const f0 = n.freq || hz(n.note);
		const f1 = n.to ? hz(n.to) : f0;
		const start = Math.floor(n.at * RATE);
		const count = Math.floor(n.len * RATE);
		const duty = n.duty == null ? 0.5 : n.duty;
		const decay = n.decay == null ? 0.6 : n.decay;
		let phase = 0, noise = 0, noiseClock = 0;
		for (let i = 0; i < count; i++) {
			const t = i / count;
			let f = f0 + (f1 - f0) * t;
			if (n.vib) f *= 1 + 0.012 * Math.sin(2 * Math.PI * n.vib * (i / RATE));
			phase = (phase + f / RATE) % 1;
			let s;
			if (n.wave === "triangle") s = 1 - 4 * Math.abs(phase - 0.5);
			else if (n.wave === "noise") {
				// a new random level at the note's frequency, like the chip's noise
				noiseClock += f / RATE;
				if (noiseClock >= 1) { noiseClock -= 1; noise = rand() * 2 - 1; }
				s = noise;
			} else s = phase < duty ? 1 : -1;
			// 3 ms in and out, so notes don't click
			const edge = Math.min(1, i / (0.003 * RATE), (count - i) / (0.003 * RATE));
			const env = (1 - decay * t) * edge;
			out[start + i] += s * (n.vol == null ? 0.3 : n.vol) * env;
		}
	}
	return out;
};

const writeWav = (file, samples) => {
	const data = Buffer.alloc(samples.length * 2);
	for (let i = 0; i < samples.length; i++) {
		const v = Math.max(-1, Math.min(1, samples[i]));
		data.writeInt16LE(Math.round(v * 32767), i * 2);
	}
	const head = Buffer.alloc(44);
	head.write("RIFF", 0); head.writeUInt32LE(36 + data.length, 4); head.write("WAVE", 8);
	head.write("fmt ", 12); head.writeUInt32LE(16, 16); head.writeUInt16LE(1, 20); head.writeUInt16LE(1, 22);
	head.writeUInt32LE(RATE, 24); head.writeUInt32LE(RATE * 2, 28); head.writeUInt16LE(2, 32); head.writeUInt16LE(16, 34);
	head.write("data", 36); head.writeUInt32LE(data.length, 40);
	fs.writeFileSync(file, Buffer.concat([head, data]));
};

// a run of notes one after another: [ [note, len], ... ] from time at
const seq = (at, steps, base) => {
	const out = [];
	for (const [note, len] of steps) {
		if (note) out.push(Object.assign({ at, len, note }, base));
		at += len;
	}
	return out;
};

module.exports = { RATE, hz, rand, render, writeWav, seq };
