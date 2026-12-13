class_name SpeechVocabulary
extends RefCounted
## The words the speech model can recognise (its word list, written by
## [code]python -m tools.vosk_words src/third_party/vosk/small-en-us[/code]).

## Word list of the speech model, one word per line.
const WORDS_PATH := "res://third_party/vosk/small-en-us/words.txt"


## Words of [param words] the model cannot recognise ([code][unk][/code] aside). Reads the
## list once per call and keeps only the words asked about (the full list is ~150k words).
static func missing(words: PackedStringArray) -> PackedStringArray:
	var wanted: Dictionary[String, bool] = {}
	for w in words:
		if w != "[unk]":
			wanted[w] = true
	var file := FileAccess.open(WORDS_PATH, FileAccess.READ)
	while file != null and not wanted.is_empty() and not file.eof_reached():
		wanted.erase(file.get_line())
	return PackedStringArray(wanted.keys())
