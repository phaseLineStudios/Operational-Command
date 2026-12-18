"""Make the game versions of downloaded sounds: trim, distance filter, loudness, 44.1 kHz WAV.

Run from the repo root: python tools/audio/make_sfx.py. Originals in extras/assets/sounds/sfx,
results in src/audio/sfx. Sources and licences: CREDITS.md.
"""

import json, subprocess, sys
SRC = "extras/assets/sounds/sfx/"
OUT = "src/audio/sfx/"
# name: (source, start s, length s, filter before levelling, target LUFS, fade in, fade out)
far = "lowpass=f=2500,highpass=f=120,aecho=0.8:0.6:120|260:0.25|0.15"
JOBS = {
    "sfx_jets_low_pass": ("447632__bluedelta__fighter-jets-overflight-quadro.wav", 1.5, 40,
        "pan=stereo|c0=c0+0.5*c1|c1=c3+0.5*c2", -16, 1.0, 8.0),
    "sfx_jet_flyby": ("189446__qubodup__jet-plane-flyby.flac", 0, 17.6, "anull", -16, 0.3, 2.0),
    "sfx_helicopter_flyby": ("156906__rmutt__uh-1-helicopter.wav", 0, 28, "anull", -20, 1.0, 4.0),
    "sfx_distant_helicopter": ("156906__rmutt__uh-1-helicopter.wav", 0, 28,
        "lowpass=f=900,highpass=f=60", -30, 2.0, 5.0),
    "sfx_distant_siren_nbc_alarm": (
        "533588__breviceps__siren-warning-nbc-alarm-nuclear-biological-chemical-threat.wav",
        0, 79.4, far, -26, 0.5, 3.0),
    "sfx_distant_siren_all_clear": ("533589__breviceps__siren-warning-all-clear-signal.wav",
        0, 83.4, far, -26, 0.5, 3.0),
    "sfx_distant_emergency_sirens": (
        "535776__breviceps__distant-ambulance-fire-truck-sirens-germany.wav", 0, 18.6,
        "highpass=f=80", -28, 0.5, 2.0),
}
def run(args):
    return subprocess.run(["ffmpeg", "-hide_banner", "-v", "info", "-nostats", "-y"] + args,
                          capture_output=True, text=True)
for name, (src, start, length, filt, lufs, fin, fout) in JOBS.items():
    pre = (f"{filt},aformat=channel_layouts=stereo,afade=t=in:d={fin},"
           f"afade=t=out:st={length - fout}:d={fout}")
    common = ["-ss", str(start), "-t", str(length), "-i", SRC + src]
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
