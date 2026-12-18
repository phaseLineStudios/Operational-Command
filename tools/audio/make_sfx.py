"""Make the game versions of downloaded sounds: trim, distance filter, loudness, 44.1 kHz WAV.

Run from the repo root: python tools/audio/make_sfx.py. Originals in extras/assets/sounds/sfx,
results in src/audio/sfx. Sources and licences: CREDITS.md.
"""

import json, subprocess, sys, tempfile
from pathlib import Path
SRC = "extras/assets/sounds/sfx/"
OUT = "src/audio/sfx/"
WORK = Path(tempfile.mkdtemp())
# name: (source, start s, length s, filter before levelling, target LUFS, fade in, fade out)
far = "lowpass=f=2500,highpass=f=120,aecho=0.8:0.6:120|260:0.25|0.15"
JOBS = {
    "sfx_jets_low_pass": ("447632__bluedelta__fighter-jets-overflight-quadro.wav", 1.5, 40,
        "pan=stereo|c0=c0+0.5*c1|c1=c3+0.5*c2", -16, 1.0, 8.0),
    "sfx_jet_flyby": ("189446__qubodup__jet-plane-flyby.flac", 0, 17.6, "anull", -16, 0.3, 2.0),
    "sfx_helicopter_flyby": ("156906__rmutt__uh-1-helicopter.wav", 0, 28, "anull", -20, 1.0, 4.0),
    "sfx_distant_helicopter": ("156906__rmutt__uh-1-helicopter.wav", 0, 28,
        "lowpass=f=900,highpass=f=60", -30, 2.0, 5.0),
    # Luftalarm (air raid): the NBC alarm's howl without its two breaks, a minute unbroken
    "sfx_distant_siren_air_raid": (
        "533588__breviceps__siren-warning-nbc-alarm-nuclear-biological-chemical-threat.wav",
        0, 0, far, -26, 0.5, 3.0),
    "sfx_distant_siren_all_clear": ("533589__breviceps__siren-warning-all-clear-signal.wav",
        0, 83.4, far, -26, 0.5, 3.0),
    "sfx_distant_emergency_sirens": (
        "535776__breviceps__distant-ambulance-fire-truck-sirens-germany.wav", 0, 18.6,
        "highpass=f=80", -28, 0.5, 2.0),
}
# Pieces joined end to end (start s, end s), cut where the howl is at its lowest pitch.
SPLICE = {
    "sfx_distant_siren_air_raid": [
        (0, 8.03), (28.8, 36.83), (53.78, 58.0), (3.75, 8.03), (28.8, 36.83), (53.78, 58.0),
        (3.75, 8.03), (28.8, 33.0), (3.75, 8.03), (53.78, 79.4),
    ],
}
XFADE_S = 0.15


def spliced(src, pieces):
    """A WAV of src's pieces joined with short crossfades, in the scratch folder."""
    n = len(pieces)
    parts = [f"[0:a]asplit={n}" + "".join(f"[s{i}]" for i in range(n))]
    for i, (a, b) in enumerate(pieces):
        parts.append(f"[s{i}]atrim={a}:{b},asetpts=PTS-STARTPTS[p{i}]")
    last = "p0"
    for i in range(1, n):
        parts.append(f"[{last}][p{i}]acrossfade=d={XFADE_S}:c1=tri:c2=tri[x{i}]")
        last = f"x{i}"
    out = WORK / (Path(src).stem + "_spliced.wav")
    r = run(["-i", SRC + src, "-filter_complex", ";".join(parts), "-map", f"[{last}]",
             "-c:a", "pcm_s24le", str(out)])
    if r.returncode:
        sys.exit(r.stderr[-800:])
    length = sum(b - a for a, b in pieces) - XFADE_S * (n - 1)
    return str(out), length


def run(args):
    return subprocess.run(["ffmpeg", "-hide_banner", "-v", "info", "-nostats", "-y"] + args,
                          capture_output=True, text=True)
for name, (src, start, length, filt, lufs, fin, fout) in JOBS.items():
    path = SRC + src
    if name in SPLICE:
        path, length = spliced(src, SPLICE[name])
    pre = (f"{filt},aformat=channel_layouts=stereo,afade=t=in:d={fin},"
           f"afade=t=out:st={length - fout}:d={fout}")
    common = ["-ss", str(start), "-t", str(length), "-i", path]
    # two-pass loudness levelling, true peak at most -1 dBFS
    m = run(common + ["-af", f"{pre},loudnorm=I={lufs}:TP=-1:LRA=20:print_format=json",
                      "-f", "null", "-"]).stderr
    j = json.loads(m[m.rindex("{"):m.rindex("}") + 1])
    ln = (f"loudnorm=I={lufs}:TP=-1:LRA=20:linear=true:measured_I={j['input_i']}:"
          f"measured_TP={j['input_tp']}:measured_LRA={j['input_lra']}:"
          f"measured_thresh={j['input_thresh']}:offset={j['target_offset']}")
    r = run(common + ["-af", f"{pre},{ln}", "-ar", "44100", "-c:a", "pcm_s16le",
                      OUT + name + ".wav"])
    if r.returncode:
        sys.exit(r.stderr[-800:])
    print(name, "done")
