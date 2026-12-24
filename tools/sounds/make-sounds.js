// -----------------------------------------------------------------------
// Makes the roguelike's 8-bit sound effects (the synth is in synth.js; the
// map and shop music is make-music.js). Writes Sounds/Roguelike *.wav
// (16-bit mono, 22050 Hz), which THEME:GetPathS("Roguelike", name) finds.
//
//   node tools/sounds/make-sounds.js
//
// Every sound is a list of notes, so a sound is tuned by editing numbers
// below and running the script again. No packages needed.
// -----------------------------------------------------------------------

const path = require("path");

const { render, writeWav, seq, rand } = require("./synth");

const OUT = path.join(__dirname, "..", "..", "Sounds");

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
	// boss HP (docs/boss-hp.md), during a song and as soft: a counter hit's
	// thump, a parry's ping, and a knockout's stinger
	hit: [
		{ at: 0, len: 0.08, freq: 900, wave: "noise", vol: 0.12, decay: 1 },
		{ at: 0, len: 0.1, note: "A3", to: "E3", duty: 0.5, vol: 0.12, decay: 0.8 },
	],
	parry: seq(0, [["B6", 0.04], ["E7", 0.14]], { wave: "triangle", vol: 0.3, decay: 0.8 }),
	ko: [
		{ at: 0, len: 0.18, freq: 1400, wave: "noise", vol: 0.14, decay: 1 },
		{ at: 0, len: 0.18, note: "E3", to: "A2", duty: 0.5, vol: 0.14, decay: 0.7 },
		...seq(0.2, [["E5", 0.06], ["G5", 0.06], ["B5", 0.06], ["E6", 0.3]], { duty: 0.25, vol: 0.15, decay: 0.8 }),
	],
};

for (const [name, notes] of Object.entries(SOUNDS)) {
	const file = path.join(OUT, "Roguelike " + name + ".wav");
	writeWav(file, render(notes));
	console.log("wrote " + path.relative(process.cwd(), file));
}
