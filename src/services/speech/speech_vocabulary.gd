class_name SpeechVocabulary
extends RefCounted
## The words the speech model can recognise (its word list, written by
## [code]python -m tools.vosk_words src/third_party/vosk/small-en-us[/code]).

## Word list of the speech model, one word per line.
const WORDS_PATH := "res://third_party/vosk/small-en-us/words.txt"

static var _known: Dictionary[String, bool] = {}


## Words of [param words] the model cannot recognise ([code][unk][/code] aside).
static func missing(words: PackedStringArray) -> PackedStringArray:
	if _known.is_empty():
		for w in FileAccess.get_file_as_string(WORDS_PATH).split("\n", false):
			_known[w] = true
	var out := PackedStringArray()
	for w in words:
		if w != "[unk]" and not _known.has(w):
			out.append(w)
	return out
