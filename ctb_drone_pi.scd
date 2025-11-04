//Means "boot the server, then once the server has booted succesfully run this function, and if it doesn't run this other function"



(
s.waitForBoot({

	MIDIClient.init;
	MIDIIn.connectAll;
	n = MIDIFunc.noteOn({arg ...args; args.postln}); // match any noteOn
	//First we define everything

	//intro soundscape (might cause an error if the path is off)
	~soundscape = Buffer.read(s, "/Users/reneeradix/General/superCollider/performance_patches/for_pi/ctb_drone/intro.wav");

	SynthDef.new(\soundscape, {
		arg amp = 0.5, out = 0;
		var sig, bufnum;
		bufnum = ~soundscape.bufnum;
		sig = PlayBuf.ar(2, bufnum, 1, loop: 0, doneAction: 0);
		Out.ar(out, sig);
	}).add;

	//The "basis" drone
	SynthDef.new(\basedrone, {
		arg freq = 42, distFact = 2, gate = 1, out = 0, amp = 0.5;
		var sineSig, rectSig, finSig, filterLFO, inEnv;
		inEnv = EnvGen.kr(
			envelope: Env.new(
				[0, 1, 0],
				[5.5, 5.5],
				[0, 0],
				1
			),
			gate: gate, doneAction: 2
		);
		sineSig = SinOsc.ar(freq, mul: 0.2) + SinOsc.ar((freq * 2), mul:0.2) + SinOsc.ar((freq + 1.5), mul: 0.2) + SinOsc.ar(((freq * 2) + 3), mul: 0.2);
		sineSig = sineSig * distFact;
		sineSig = sineSig.tanh;

		filterLFO = SinOsc.kr(0.2).range(110, 220);
		rectSig = BLowPass.ar(
			Pulse.ar((freq + 1.5), mul: 0.2) + Pulse.ar(((freq * 2) + 3), mul:0.1), filterLFO, 0.2
		);
		rectSig = rectSig * distFact;
		rectSig = rectSig.tanh;

		finSig = FreeVerb.ar(rectSig + sineSig, 0.8) * inEnv;
		finSig = finSig * amp ! 2;
		Out.ar(out, finSig ! 2);
	}).add;


	//Additional square waves that become really noisy
	SynthDef.new(\thickenDrone, {
		arg freq = 43.5, cuttoff = 300, gate = 1, out = 0, distGate = 1, amp = 0.3;
		var sig, ampEnv, distEnv;

		distEnv = EnvGen.kr(
			Env.new(
				[1, 20],
				[20],
				releaseNode: 0
			), distGate
		);

		ampEnv = EnvGen.kr(
			Env.new(
				[0, 1, 0],
				[5, 5],
				releaseNode: 1
			), gate, doneAction: 2
		);

		sig = Pulse.ar(freq, 0.5, 0.5) + Pulse.ar(freq*2, 0.5, 0.5);
		sig = BLowPass.ar(sig, cuttoff, 0.5);
		//sig = (1.5 * sig).tanh;
		sig = sig * ampEnv;
		sig = Clip.ar(sig * distEnv, -1, 1);
		sig = sig * amp;
		Out.ar(out, sig ! 2);
	}).add;

	//high pitched sine pulses: currently doesn't have reverb, probably easiest to just add inline if I want that since idk about taking a signal from Pan2

	SynthDef.new(\pulses, {
		arg freq = 2000, pulseRate = 20, panRate = 0.5,
		gate = 1, amp = 0.3, out = 0;
		var sig, ampEnv, ampLFO, panLFO;

		ampEnv = EnvGen.kr(
			Env.new(
				[0, 1, 0],
				[5, 5],
				releaseNode: 1
			), gate, doneAction: 0
		);

		ampLFO = SinOsc.kr(pulseRate).range(0, 1);
		panLFO = SinOsc.kr(panRate);

		sig = SinOsc.ar(freq, mul: 0.3) + SinOsc.ar(freq * 4, mul: 0.3) + SinOsc.ar(freq * 2, mul: 0.3);
		sig = sig * amp;
		sig = sig * ampLFO;
		sig = sig * ampEnv;
		sig = Pan2.ar(sig, panLFO);
		Out.ar(out, sig);
	}).add;

	//harsh sines

	SynthDef.new(\hiSines, {
		arg panRate = 0.4, ampRate = 0.67, distFact = 2,
		gate = 1, amp = 0.3, out = 0;

		var sig, ampEnv, ampLFO, panLFO;

		ampEnv = EnvGen.kr(
			Env.new(
				[0, 1, 0],
				[15, 5],
				releaseNode: 1
			), gate, doneAction: 0
		);

		ampLFO = SinOsc.kr(ampRate).range(0.8, 1);
		panLFO = SinOsc.kr(panRate);

		sig = Klang.ar(`[[4500, 4600, 8000, 8500, 9000, 9500, 9700, 9900, 10000, 10100] , nil, nil]) * 0.2;
		sig = (sig * distFact).tanh;
		sig = (sig * amp) * ampLFO;
		sig = sig * ampEnv;
		sig = Pan2.ar(sig, panLFO);
		Out.ar(out, sig);
	}).add;

	//FX:
	//Reverb and Delay

	SynthDef(\distortReverb, {
		arg in = 0, out = 0,
		mix = 0.5, size = 0.97, damp = 0.5;
		var sig = In.ar(in, 2);
		sig = Limiter.ar(sig);
		sig = FreeVerb2.ar(sig[0], sig[1], mix, size, damp);
		Out.ar(out, sig);
	}).add;


	SynthDef(\delay, { //delay with envelopes hard coded for feedback levels and wet levels
		arg in = 0, out = 0, delTime = 0.2, cuttoff = 803, rq = 1,
		wetLev = 1, dryLev = 1, rampTime = 10, feedback = 0.55, gate = 1;

		var sig, wet, dry, feedbackEnv, wetLevEnv;
		feedbackEnv = EnvGen.kr(
			Env.new(
				[0, feedback],
				[rampTime],
				releaseNode: 0
			), gate
		);
		wetLevEnv = EnvGen.kr(
			Env.new(
				[0, wetLev],
				[rampTime],
				releaseNode:0
			), gate
		);
		dry = In.ar(in, 2);
		wet = [dry[0], dry[1]] + (LocalIn.ar(2) * feedbackEnv);
		wet = BLowPass.ar(wet, cuttoff, rq);
		wet = DelayL.ar(wet, 5.0, delTime);
		wet = wet.tanh; //in case it clips
		LocalOut.ar(wet.reverse);
		sig = (dry * dryLev) + (wet * wetLevEnv);
		Out.ar(out, sig);
	}).add;

	//Setting up groups and busses

	s.newBusAllocators; //clears all current busses
	~genGrp = Group(); //adds to the head of the defaut group of the server, where our generation synths need to target
	~fxGrp = Group(~genGrp, \addAfter);//sticks this after the generation group
	~drySig = Bus.audio(s, 2); //gives us the next free audio bus and assigns it to variable ~drySig
	~delayedSig = Bus.audio(s, 2);

	//Defining routine for MIDI to trigger
	r = Routine({
		//Add base drone and fx synths
		~reverb = Synth(\reverb, [in: ~delayedSig], ~fxGrp);
		~delay = Synth(\delay, [in: ~drySig], ~fxGrp);
		~baseDrone = Synth(\basedrone, [\distFact: 1, \out: ~drySig], ~genGrp);
		//wait 90 seconds
		90.wait;
		~thickenDrone = Synth(\thickenDrone, [\out: ~drySig], ~genGrp);
		30.wait;
		~delay.set(\gate, 0);
		30.wait;
		//higher pitched stuff bypasses delay and reverb
		~hiSines = Synth(\hiSines, target: ~genGrp);
		~pulses = Synth(\pulses, target: ~genGrp);
		60.wait;
		~thickenDrone.set(\distGate, 0);
	});

	MIDIdef.noteOn(\midiMain, { arg vel, note;
		note.postln;

		//begin here
		if(note == 42,
			{~soundscapeSynth = Synth(\soundscape)}
		);

		if(note == 48,
			{r.play}
		);
		if(note == 49,{
			//should kill the sound
			~baseDrone.set(\gate, 0);
			~thickenDrone.set(\gate, 0);
			~pulses.set(\gate, 0);
			~hiSines.set(\gate, 0);
		}
		);
	});
}, 100, {"Server failed to boot!".postln}
);
)

(
~reverb = Synth(\reverb, [in: ~delayedSig], ~fxGrp);
~delay = Synth(\delay, [in: ~drySig], ~fxGrp);
~baseDrone = Synth(\basedrone, [\distFact: 1, \amp:0.2, \out: ~drySig], ~genGrp);
)

(
~reverb = Synth(\reverb, [in: ~delayedSig], ~fxGrp);
~delay = Synth(\delay, [in: ~drySig], ~fxGrp);
~thickenDrone = Synth(\thickenDrone, [\out: ~drySig, \amp:0.2], ~genGrp);
)

~thickenDrone = Synth(\thickenDrone, [\out: ~drySig, \amp:0.2], ~genGrp);


//for testing if you have something that can evaluate it
//routine defined outside of the midi function but doesn't start until you hit the key
// r.play;
// x = Synth(\basedrone, [distFact: 1.5]);
 y = Synth(\thickenDrone);
 y.set(\distGate, 0);
// y.set(\gate, 0);
// z = Synth(\pulses);
// w = Synth(\hiSines);
// x.free;
//


(
SynthDef(\delay, { //delay with envelopes hard coded for feedback levels and wet levels
	arg in = 0, out = 0, delTime = 0.5, cuttoff = 803, rq = 1,
	wetLev = 1, dryLev = 1, rampTime = 10, feedback = 0.55, gate = 1;

	var sig, wet, dry, feedbackEnv, wetLevEnv;
	feedbackEnv = EnvGen.kr(
		Env.new(
			[0, feedback],
			[rampTime],
			releaseNode: 0
		), gate
	);
	wetLevEnv = EnvGen.kr(
		Env.new(
			[0, wetLev],
			[rampTime],
			releaseNode:0
		), gate
	);
	dry = In.ar(in, 2);
	wet = [dry[0], dry[1]] + (LocalIn.ar(2) * feedbackEnv);
	wet = BLowPass.ar(wet, cuttoff, rq);
	wet = DelayL.ar(wet, 5.0, delTime);
	wet = wet.tanh; //in case it clips
	LocalOut.ar(wet.reverse);
	sig = (dry * dryLev) + (wet * wetLevEnv);
	Out.ar(out, sig);
}).add;
