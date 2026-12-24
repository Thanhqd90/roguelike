// -----------------------------------------------------------------------
// Makes the music for the run map and the shop: an original 8-bit loop in
// A minor, 24 bars at 120 BPM (48 seconds), that loops without a gap.
// Writes Sounds/Roguelike music (loop).wav (16-bit mono, 22050 Hz). The
// "(loop)" in the name makes ITGmania loop it; the map and shop screens
// point to it with Sounds/ScreenRoguelikeMap music.redir and
// Sounds/ScreenRoguelikeShop music.redir, so it keeps playing between
// them.
//
//   node tools/sounds/make-music.js
//
// The parts are lists of notes, tuned by editing them below and running
// the script again. No packages needed.
//
// Form, 8 bars each:
//   A1  the tune, over drums and bass
//   A2  the tune again with a new ending, and arpeggios join
//   B   a calmer middle: longer notes, half-time drums, then back to A1
// -----------------------------------------------------------------------

const path = require("path");
const { RATE, hz, render, writeWav } = require("./synth");

const OUT = path.join(__dirname, "..", "..", "Sounds", "Roguelike music (loop).wav");

const BPM = 120;
const BEAT = 60 / BPM;        // seconds per beat
const BAR = BEAT * 4;
const EIGHTH = BEAT / 2;
const BARS = 24;
const LENGTH = BARS * BAR;    // the loop, in seconds

// how loud each part is, and the whole mix (kept under the sound effects)
const MIX = { lead: 0.15, bass: 0.3, arp: 0.045, kick: 0.4, snare: 0.11, hat: 0.035, master: 0.6 };

// MIDI note numbers to Hz, for the bass and arpeggios
const midi = (n) => 440 * Math.pow(2, (n - 69) / 12);
const NOTE = (name) => Math.round(69 + 12 * Math.log2(hz(name) / 440));

// -----------------------------------------------------------------------
// chords, one per bar: root note and the chord's notes

const CHORD = {
	Am: ["A2", ["A4", "C5", "E5"]],
	F:  ["F2", ["F4", "A4", "C5"]],
	C:  ["C3", ["C5", "E5", "G5"]],
	G:  ["G2", ["G4", "B4", "D5"]],
	E:  ["E2", ["E4", "G#4", "B4"]],
	Em: ["E2", ["E4", "G4", "B4"]],
	Dm: ["D3", ["D4", "F4", "A4"]],
};
const A_CHORDS = ["Am", "F", "C", "G", "Am", "F", "G", "E"];
const B_CHORDS = ["F", "G", "Em", "Am", "Dm", "G", "C", "E"];
const CHORDS = [...A_CHORDS, ...A_CHORDS, ...B_CHORDS];

// -----------------------------------------------------------------------
// the tune: one list per bar of [note, eighths], null for a rest; every
// bar adds up to 8 eighths

const TUNE_A = [
	[["E5", 2], ["A5", 2], ["C6", 2], ["B5", 1], ["A5", 1]],
	[["C6", 3], ["A5", 1], ["F5", 2], ["A5", 2]],
	[["G5", 2], ["E5", 2], ["G5", 2], ["C6", 2]],
	[["B5", 4], ["D5", 2], ["G5", 2]],
	[["A5", 2], ["C6", 2], ["E6", 2], ["D6", 1], ["C6", 1]],
	[["D6", 3], ["C6", 1], ["A5", 2], ["F5", 2]],
	[["G5", 2], ["B5", 2], ["D6", 2], ["B5", 2]],
	[["G#5", 6], [null, 2]],
];
// A2: the first half again, then a new ending that leads into B
const TUNE_A2 = [
	...TUNE_A.slice(0, 4),
	[["A5", 2], ["E6", 2], ["D6", 2], ["C6", 2]],
	[["A5", 2], ["C6", 2], ["F6", 2], ["E6", 1], ["D6", 1]],
	[["D6", 2], ["B5", 2], ["G5", 2], ["B5", 2]],
	[["B5", 4], ["G#5", 2], ["E5", 2]],
];
const TUNE_B = [
	[["A5", 4], ["C6", 4]],
	[["B5", 4], ["D6", 4]],
	[["G5", 4], ["B5", 2], ["E6", 2]],
	[["C6", 6], [null, 2]],
	[["F5", 2], ["A5", 2], ["D6", 2], ["C6", 2]],
	[["B5", 2], ["D6", 2], ["G6", 2], ["F6", 2]],
	[["E6", 4], ["D6", 2], ["C6", 2]],
	[["B5", 2], ["G#5", 2], ["E5", 2], [null, 2]],
];
const TUNE = [...TUNE_A, ...TUNE_A2, ...TUNE_B];

// -----------------------------------------------------------------------
// building the parts

const notes = [];
const section = (bar) => (bar < 8 ? "A1" : bar < 16 ? "A2" : "B");

// lead: a square wave with a little vibrato on long notes
TUNE.forEach((steps, bar) => {
	let at = bar * BAR;
	let total = 0;
	for (const [note, eighths] of steps) {
		total += eighths;
		const len = eighths * EIGHTH;
		if (note) {
			notes.push({ at, len: len * 0.92, note, duty: section(bar) === "B" ? 0.5 : 0.25,
				vol: MIX.lead, decay: eighths >= 4 ? 0.5 : 0.3, vib: eighths >= 3 ? 5 : 0 });
		}
		at += len;
	}
	if (total !== 8) throw new Error("bar " + (bar + 1) + " has " + total + " eighths");
});

// bass: a triangle on eighths, root and octave; B holds longer notes
CHORDS.forEach((name, bar) => {
	const root = NOTE(CHORD[name][0]);
	const fifth = root + 7;
	const pattern = section(bar) === "B"
		? [[root, 2], [root + 12, 2], [fifth, 2], [root + 12, 2]]
		: [[root, 1], [root + 12, 1], [root, 1], [root + 12, 1], [fifth, 1], [root + 12, 1], [root, 1], [fifth, 1]];
	let at = bar * BAR;
	for (const [n, eighths] of pattern) {
		notes.push({ at, len: eighths * EIGHTH * 0.85, freq: midi(n), wave: "triangle", vol: MIX.bass, decay: 0.4 });
		at += eighths * EIGHTH;
	}
});

// arpeggios: a thin square on sixteenths, from A2 on
CHORDS.forEach((name, bar) => {
	if (section(bar) === "A1") return;
	const tones = CHORD[name][1].map(NOTE);
	const order = [0, 1, 2, 1, 0, 1, 2, 1].flatMap((i) => [tones[i], tones[i] + 12]);
	for (let i = 0; i < 16; i++) {
		notes.push({ at: bar * BAR + i * (BEAT / 4), len: BEAT / 4 * 0.8, freq: midi(order[i]),
			duty: 0.125, vol: MIX.arp, decay: 0.7 });
	}
});

// drums: kick on 1 and 3, snare on 2 and 4, hats on eighths; B is
// half-time (kick on 1, snare on 3), and the last bar before the loop
// has a short snare fill
const kick = (at) => notes.push({ at, len: 0.09, freq: 150, to: "C1", wave: "triangle", vol: MIX.kick, decay: 0.9 });
const snare = (at, vol) => notes.push({ at, len: 0.11, freq: 3200, wave: "noise", vol: vol || MIX.snare, decay: 1 });
const hat = (at) => notes.push({ at, len: 0.03, freq: 9000, wave: "noise", vol: MIX.hat, decay: 1 });
for (let bar = 0; bar < BARS; bar++) {
	const t = bar * BAR;
	if (section(bar) === "B") {
		kick(t);
		snare(t + 2 * BEAT);
		for (let i = 0; i < 4; i++) hat(t + i * BEAT);
	} else {
		kick(t); kick(t + 2 * BEAT);
		snare(t + BEAT); snare(t + 3 * BEAT);
		for (let i = 0; i < 8; i++) hat(t + i * EIGHTH);
	}
	if (bar === BARS - 1) {
		for (let i = 0; i < 4; i++) snare(t + 3 * BEAT + i * (BEAT / 4), MIX.snare * (0.6 + 0.1 * i));
	}
}

// -----------------------------------------------------------------------
// render, folding anything that rings past the end back onto the start,
// so the loop has no gap or click

const full = render(notes);
const loop = new Float32Array(Math.round(LENGTH * RATE));
for (let i = 0; i < full.length; i++) loop[i % loop.length] += full[i] * MIX.master;
let peak = 0;
for (const v of loop) peak = Math.max(peak, Math.abs(v));
writeWav(OUT, loop);
console.log(`wrote ${path.relative(process.cwd(), OUT)}: ${LENGTH.toFixed(1)} s, ${BARS} bars at ${BPM} BPM, peak ${peak.toFixed(2)}`);
