"""Checks the line parsing: python -m unittest tools/piper_stream/test_piper_stream.py"""

import unittest

from piper_stream import request


class RequestTest(unittest.TestCase):
    def test_plain_text(self):
        text, config = request("Sabre six, over.")
        self.assertEqual(text, "Sabre six, over.")
        self.assertIsNone(config.speaker_id)

    def test_json_speaker_and_speed(self):
        text, config = request('{"text": "Roger.", "speaker": 12, "speed": 2.0}')
        self.assertEqual(text, "Roger.")
        self.assertEqual(config.speaker_id, 12)
        self.assertEqual(config.length_scale, 0.5)

    def test_bad_values_are_ignored(self):
        _, config = request('{"text": "x", "speaker": -1, "speed": 100}')
        self.assertIsNone(config.speaker_id)
        self.assertIsNone(config.length_scale)
        self.assertEqual(request("{not json")[0], "{not json")


if __name__ == "__main__":
    unittest.main()
