"""Piper for the game: reads lines on stdin, writes raw 16-bit mono audio to stdout.

A line is plain text, or JSON: {"text": "...", "speaker": 12, "speed": 1.1}. "speaker"
picks the voice of a multi-speaker model per line, which the stock piper CLI cannot do
(it fixes the speaker for the whole run). Takes the stock CLI's -m/-c/--output-raw, so
the game starts it the same way.

Licence: GPL-3.0-or-later, as it uses piper-tts (GPLv3). Built into piper.exe by build.py.
"""

import argparse
import json
import sys

from piper_tts import PiperVoice, SynthesisConfig


def request(line: str) -> tuple[str, SynthesisConfig]:
    """The text and settings of one input line."""
    config = SynthesisConfig()
    if not line.startswith("{"):
        return line, config
    try:
        d = json.loads(line)
    except json.JSONDecodeError:
        return line, config
    if not isinstance(d, dict):
        return line, config
    speaker = d.get("speaker")
    if isinstance(speaker, int) and speaker >= 0:
        config.speaker_id = speaker
    speed = d.get("speed")
    if isinstance(speed, (int, float)) and 0.25 <= speed <= 4.0:
        config.length_scale = 1.0 / speed
    return str(d.get("text", "")), config


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("-m", "--model", required=True)
    parser.add_argument("-c", "--config")
    parser.add_argument("--output-raw", "--output_raw", action="store_true")
    args = parser.parse_args()
    voice = PiperVoice.load(args.model, config_path=args.config)
    speakers = voice.config.num_speakers
    sys.stdin.reconfigure(encoding="utf-8")
    for raw in sys.stdin:
        text, config = request(raw.strip())
        if not text.strip():
            continue
        if config.speaker_id is not None and config.speaker_id >= speakers:
            config.speaker_id = None
        for chunk in voice.synthesize(text, config):
            sys.stdout.buffer.write(chunk.audio_int16_bytes)
        sys.stdout.buffer.flush()


if __name__ == "__main__":
    main()
