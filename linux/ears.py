#!/usr/bin/env python3
"""Hears "Okay Claude", offline, with Vosk. Optional: setup-voice.sh installs it, and Norton starts this by himself when it is there.

    ears.py MODEL SURE "okay claude,hey claude"            listens, and prints "wake 0.93" for each time it hears a phrase
    ears.py MODEL SURE "okay claude,hey claude" a.wav ...  what it makes of recordings (16-bit mono WAV), no microphone

Sound goes from the microphone into the recogniser and is forgotten. Nothing is saved or sent, and no words are printed while it listens.
"""
import json
import os
import shutil
import subprocess
import sys
import threading

RATE = 16000
# Near misses the recogniser may choose instead, so they don't get squeezed into a wake phrase.
DECOYS = ['okay google', 'hey google', 'okay cloud', 'the cloud', 'okay', 'hey', 'claude', 'asked claude', 'okay so', 'okay let us', 'okay close', 'okay call', 'okay call me', 'hey call',
          'hey claudia', 'okay claudia', 'okay clear', 'okay clearly', 'okay clean', 'hey clouds', 'okay clouds']


def wake(result, phrases, sure):
    """How sure it is that this is a wake phrase, or None. The phrase has to come first, and what follows can't be a word it knows."""
    words = [(w['word'], w.get('conf', 0.0)) for w in result.get('result', [])]
    for p in phrases:
        want = p.split(); n = len(want)
        if [w for w, _ in words[:n]] == want and all(w == '[unk]' for w, _ in words[n:]):
            score = min(c for _, c in words[:n])
            if score >= sure: return score
    return None


def recorder():      # PipeWire and PulseAudio both have parec; plain ALSA has arecord
    if shutil.which('parec'): return ['parec', '--raw', '--format=s16le', f'--rate={RATE}', '--channels=1', '--latency-msec=100', '--client-name=Norton']
    if shutil.which('arecord'): return ['arecord', '-q', '-t', 'raw', '-f', 'S16_LE', '-r', str(RATE), '-c', '1']
    sys.exit('no recorder: install pulseaudio-utils or alsa-utils')


def main():
    from vosk import KaldiRecognizer, Model, SetLogLevel
    SetLogLevel(-1)
    folder, sure, phrases, files = sys.argv[1], float(sys.argv[2]), [p.strip().lower() for p in sys.argv[3].split(',') if p.strip()], sys.argv[4:]
    model = Model(folder)
    unknown = sorted({w for p in phrases for w in p.split() if model.vosk_model_find_word(w) < 0})
    if unknown: sys.exit(f"the voice model doesn't know: {', '.join(unknown)}. Choose another phrase in norton.html")
    grammar = json.dumps(phrases + [d for d in DECOYS if d not in phrases] + ['[unk]'])
    def ear(rate): k = KaldiRecognizer(model, rate, grammar); k.SetWords(True); return k
    for f in files:
        import wave
        with wave.open(f) as w: k = ear(w.getframerate()); k.AcceptWaveform(w.readframes(w.getnframes()))
        r = json.loads(k.FinalResult()); print(f, repr(r.get('text')), wake(r, phrases, sure))
    if files: return
    k, mic = ear(RATE), subprocess.Popen(recorder(), stdout=subprocess.PIPE)
    def gone():      # Norton holds the other end. However he ends, the microphone is let go at once
        sys.stdin.read(); mic.kill(); os._exit(0)
    threading.Thread(target=gone, daemon=True).start()
    print('ready', flush=True)
    try:
        while True:
            data = mic.stdout.read(RATE // 5)      # a tenth of a second
            if not data: sys.exit('the microphone stopped')
            if k.AcceptWaveform(data):
                score = wake(json.loads(k.Result()), phrases, sure)
                if score is not None: print(f'wake {score:.2f}', flush=True)
    finally: mic.kill()


if __name__ == '__main__':
    try: main()
    except (KeyboardInterrupt, BrokenPipeError): pass
