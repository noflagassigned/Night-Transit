import tempfile
import unittest
from pathlib import Path
from pairing_qr import matrix, write_png

class QRTests(unittest.TestCase):
    def test_matrix_and_capacity(self):
        for value in ("http://192.168.31.130:8737/#" + "0123456789abcdef"*2,
                      "http://10.0.0.1:8737/#" + "f"*32, "a"*78):
            m = matrix(value)
            self.assertEqual(len(m), 33)
            self.assertTrue(all(len(row)==33 and set(row)<={0,1} for row in m))
            with tempfile.TemporaryDirectory() as temp:
                p = Path(temp)/"qr.png"
                write_png(value,p)
                self.assertEqual(p.read_bytes()[:8], b"\x89PNG\r\n\x1a\n")
        with self.assertRaises(ValueError):
            matrix("a"*79)

if __name__ == "__main__":
    unittest.main()
