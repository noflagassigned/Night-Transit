"""Lightweight checks; actual inference needs the optional runtime and model."""
import unittest
from hymt3 import (DIGEST, MAX_TEXT, prompt_for, clean_output, validate_output,
                   EmptyOutputError, NonChineseOutputError, PromptEchoError)


class PromptTests(unittest.TestCase):
    def test_passage_preserved(self):
        source = "A quiet room.\n\nThe blue cup."
        self.assertTrue(prompt_for(source).endswith(source))

    def test_simplified_target(self):
        self.assertIn("Simplified Chinese", prompt_for("Hello"))

    def test_empty_and_large_rejected(self):
        for text in (" ", "a" * (MAX_TEXT + 1)):
            with self.assertRaises(ValueError):
                prompt_for(text)

    def test_terminal_formatting(self):
        self.assertEqual(clean_output("\x1b[33m\x1b[0m蕾米摆出了熟悉的姿势。"), "蕾米摆出了熟悉的姿势。")
        self.assertEqual(clean_output("[33m[0m你好。\r\n\r\n第二段。\x00\x07"), "你好。\n\n第二段。")
        self.assertEqual(clean_output("\x1b]0;title\x07\x9b31m你好\x1b[0m"), "你好")
        self.assertEqual(clean_output("“你好！” [1]\n\t第二段。"), "“你好！” [1]\n\t第二段。")

    def test_invalid_generation_is_diagnosed(self):
        prompt = prompt_for("The blue cup.")
        for value, error in [("[33m[0m", EmptyOutputError),
                             ("The blue cup.", NonChineseOutputError),
                             (prompt + "\n蓝色的杯子。", PromptEchoError)]:
            with self.assertRaises(error):
                validate_output(value, prompt)
        self.assertEqual(validate_output("\x1b[33m蓝色的杯子。\x1b[0m", prompt), "蓝色的杯子。")

    def test_sha_format(self):
        self.assertRegex(DIGEST, r"^[0-9a-f]{64}$")


if __name__ == "__main__":
    unittest.main()
