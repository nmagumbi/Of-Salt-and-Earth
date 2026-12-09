import unittest
import build

class BuilderTests(unittest.TestCase):
    def fixture(self):
        # Synthetic non-Scripture records; exercise full chapter coverage and Unicode.
        return "\n".join(f"{code} {chapter}:{verse} synthetic café" for code, _, n in build.BOOKS
                        for chapter in range(1,n+1) for verse in range(1,27)).encode()
    def test_canon(self):
        raw=self.fixture()
        data, count=build.parse(raw)
        self.assertEqual(len(build.BOOKS),66)
        self.assertEqual(len(data),1189)
        self.assertEqual(count,1189*26)
        self.assertEqual(data["GEN",1][0],("1","synthetic café"))
    def test_duplicate(self):
        with self.assertRaisesRegex(ValueError,"Duplicate"):
            build.parse(self.fixture()+b"\nGEN 1:1 duplicate")
    def test_missing_chapter(self):
        raw=b"\n".join(x for x in self.fixture().splitlines() if not x.startswith(b"GEN 1:"))
        with self.assertRaisesRegex(ValueError,"coverage"):
            build.parse(raw)
    def test_unknown_book(self):
        with self.assertRaisesRegex(ValueError,"Unrecognized book"):
            build.parse(b"UNKNOWN 1:1 synthetic")
if __name__=="__main__":
    unittest.main()
