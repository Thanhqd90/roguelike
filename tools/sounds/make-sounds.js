// -----------------------------------------------------------------------
// Makes the roguelike's 8-bit sound effects: square waves, a triangle and
// noise, like an old console's sound chip. Writes Sounds/Roguelike *.wav
// (16-bit mono, 22050 Hz), which THEME:GetPathS("Roguelike", name) finds.
//
//   node tools/sounds/make-sounds.js
//
// Every sound is a list of notes, so a sound is tuned by editing numbers
// below and running the script again. No packages needed.
// -----------------------------------------------------------------------

const fs = require("fs");
const path = require("path");

const RATE = 22050;
const OUT = path.join(__dirname, "..", "..", "Sounds");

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

// -----------------------------------------------------------------------
// the sounds

const SOUNDS = {
	// menus
	move: seq(0, [["A5", 0.035]], { duty: 0.25, vol: 0.18, decay: 0.8 }),
	select: seq(0, [["E5", 0.05], ["A5", 0.09]], { duty: 0.5, vol: 0.22 }),
	back: seq(0, [["A5", 0.05], ["E5", 0.09]], { duty: 0.5, vol: 0.22 }),
	deny: [
		{ at: 0, len: 0.07, freq: 110, wave: "square", duty: 0.5, vol: 0.26, decay: 0.2 },
		{ at: 0.09, len: 0.12, freq: 110, to: "G#2", wave: "square", duty: 0.5, vol: 0.26, decay: 0.5 },
	],

	// the shop and rewards
	buy: seq(0, [["B5", 0.06], ["E6", 0.24]], { duty: 0.5, vol: 0.24, decay: 0.9 }),
	sell: seq(0, [["E6", 0.05], ["B5", 0.05], ["E5", 0.14]], { duty: 0.5, vol: 0.22, decay: 0.8 }),
	heal: [
		...seq(0, [["C5", 0.06], ["E5", 0.06], ["G5", 0.06], ["C6", 0.18]], { wave: "triangle", vol: 0.4, decay: 0.7 }),
		...seq(0, [["C5", 0.06], ["E5", 0.06], ["G5", 0.06], ["C6", 0.18]], { duty: 0.125, vol: 0.08, decay: 0.7 }),
	],
	powerup: seq(0, [["C5", 0.04], ["E5", 0.04], ["G5", 0.04], ["C6", 0.04], ["E6", 0.04], ["G6", 0.16]],
		{ duty: 0.25, vol: 0.2, decay: 0.6 }),
	levelup: [
		...seq(0, [["G4", 0.1], ["C5", 0.1], ["E5", 0.1]], { duty: 0.5, vol: 0.22, decay: 0.3 }),
		{ at: 0.3, len: 0.42, note: "G5", duty: 0.5, vol: 0.22, decay: 0.8, vib: 6 },
		...seq(0, [["C4", 0.3], ["C4", 0.42]], { wave: "triangle", vol: 0.35, decay: 0.5 }),
	],
	curse: [
		{ at: 0, len: 0.16, note: "E4", to: "D4", duty: 0.5, vol: 0.22, decay: 0.3 },
		{ at: 0.16, len: 0.3, note: "Bb3", to: "F3", duty: 0.5, vol: 0.22, decay: 0.9 },
		{ at: 0.16, len: 0.22, freq: 1800, wave: "noise", vol: 0.1, decay: 1 },
	],
	reroll: (() => {
		const scale = ["C5", "D5", "E5", "G5", "A5", "C6", "D6", "E6"];
		const steps = [];
		for (let i = 0; i < 9; i++) steps.push([scale[Math.floor(rand() * scale.length)], 0.03]);
		steps.push(["G6", 0.08]);
		return seq(0, steps, { duty: 0.25, vol: 0.16, decay: 0.4 });
	})(),
	// an event opening on the map: a curious little question
	event: [
		...seq(0, [["E5", 0.07], ["G5", 0.07], ["B5", 0.07]], { wave: "triangle", vol: 0.38, decay: 0.4 }),
		{ at: 0.21, len: 0.34, note: "A#5", wave: "triangle", vol: 0.38, decay: 0.8, vib: 7 },
		...seq(0, [["E5", 0.07], ["G5", 0.07], ["B5", 0.07]], { duty: 0.125, vol: 0.07, decay: 0.4 }),
	],

	// the run
	won: [
		...seq(0, [["C5", 0.1], ["E5", 0.1], ["G5", 0.1], ["C6", 0.1]], { duty: 0.5, vol: 0.2, decay: 0.3 }),
		{ at: 0.4, len: 0.12, note: "B5", duty: 0.5, vol: 0.2, decay: 0.3 },
		{ at: 0.52, len: 0.55, note: "C6", duty: 0.5, vol: 0.2, decay: 0.8, vib: 5 },
		...seq(0, [["C4", 0.2], ["G4", 0.2], ["C4", 0.67]], { wave: "triangle", vol: 0.35, decay: 0.5 }),
	],
	over: [
		...seq(0, [["G4", 0.15], ["E4", 0.15], ["C4", 0.15]], { duty: 0.5, vol: 0.22, decay: 0.4 }),
		{ at: 0.45, len: 0.5, note: "A3", to: "E3", duty: 0.5, vol: 0.22, decay: 0.9 },
		{ at: 0.45, len: 0.5, note: "A2", to: "E2", wave: "triangle", vol: 0.35, decay: 0.9 },
	],
	trophy: [
		...seq(0, [["E6", 0.04], ["G6", 0.04], ["B6", 0.04], ["E7", 0.1]], { wave: "triangle", vol: 0.4, decay: 0.6 }),
		...seq(0.22, [["E6", 0.04], ["G6", 0.04], ["B6", 0.04], ["E7", 0.16]], { wave: "triangle", vol: 0.25, decay: 0.8 }),
	],

	// during a song: an attack's warning, soft so it doesn't cover the music
	attack: seq(0, [["D6", 0.05], [null, 0.06], ["D6", 0.07]], { duty: 0.5, vol: 0.12, decay: 0.5 }),
};

for (const [name, notes] of Object.entries(SOUNDS)) {
	const file = path.join(OUT, "Roguelike " + name + ".wav");
	writeWav(file, render(notes));
	console.log("wrote " + path.relative(process.cwd(), file));
}
