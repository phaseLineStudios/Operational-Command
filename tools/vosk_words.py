"""Write the word list of a Vosk model (the symbol table inside graph/Gr.fst) to words.txt.

Usage: python -m tools.vosk_words src/third_party/vosk/small-en-us
The radio's vocabulary test reads words.txt to find command words the model cannot hear.
"""

import struct
import sys
from pathlib import Path

SYMBOL_TABLE_MAGIC = 0x7EB2FB74


def read_words(fst: bytes) -> list[str]:
    start = fst.find(struct.pack("<I", SYMBOL_TABLE_MAGIC))
    if start < 0:
        raise ValueError("no symbol table in the graph")
    pos = start + 4
    (name_len,) = struct.unpack_from("<i", fst, pos)
    pos += 4 + name_len + 8  # name, available key
    (count,) = struct.unpack_from("<q", fst, pos)
    pos += 8
    words = []
    for _ in range(count):
        (n,) = struct.unpack_from("<i", fst, pos)
        words.append(fst[pos + 4 : pos + 4 + n].decode("utf-8"))
        pos += 4 + n + 8  # text, key
    return words


def main() -> None:
    model = Path(sys.argv[1])
    words = read_words((model / "graph" / "Gr.fst").read_bytes())
    real = sorted(w for w in words if not w.startswith(("<", "#")) and w != "[unk]")
    (model / "words.txt").write_text("\n".join(real) + "\n", encoding="utf-8", newline="\n")
    print(f"{len(real)} words -> {model / 'words.txt'}")


if __name__ == "__main__":
    main()
