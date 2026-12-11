import unittest
import build
import hashlib, tempfile, zipfile
from pathlib import Path
from verify_webp import verify

class BuilderTests(unittest.TestCase):
    def fixture(self):
        # Synthetic non-Scripture records; exercise full chapter coverage and Unicode.
        return "\n".join(f"{code} {chapter}:{verse}" + (" " if (code,chapter,verse)==("LUK",17,26) else " synthetic café") for code, _, n in build.BOOKS
                        for chapter in range(1,n+1) for verse in range(1,27)).encode()
    def test_canon(self):
        raw=self.fixture()
        data, count=build.parse(raw)
        self.assertEqual(len(build.BOOKS),66)
        self.assertEqual(len(data),1189)
        self.assertEqual(count,1189*26)
        self.assertEqual(data["GEN",1][0],("1","synthetic café"))
        self.assertEqual(data["LUK",17][-1],("26",""))
    def test_candidate_round_trip_and_mutation(self):
        with tempfile.TemporaryDirectory() as d:
            archive, candidate, altered = (Path(d)/name for name in ("source.zip","candidate.zip","altered.zip"))
            with zipfile.ZipFile(archive,"w") as z:
                z.writestr("engwebp_vpl.txt",self.fixture())
            sha=hashlib.sha256(archive.read_bytes()).hexdigest()
            build.build(archive,candidate,sha)
            with self.assertRaisesRegex(ValueError,'SHA-256'):
                build.build(archive,candidate,'0'*64)
            verify(archive,candidate,"lua5.1",sha)
            with zipfile.ZipFile(candidate) as src, zipfile.ZipFile(altered,"w") as dst:
                for n in src.namelist():
                    data=src.read(n)
                    if n.endswith("/Data.lua"):
                        data=data.replace("synthetic café".encode(),b"changed",1)
                    dst.writestr(n,data)
            with self.assertRaisesRegex(ValueError,"differ"):
                verify(archive,altered,"lua5.1",sha)
            with self.assertRaisesRegex(ValueError,"SHA-256"):
                verify(archive,candidate,"lua5.1","0"*64)
            # Reject common submission mistakes, before the package reaches CurseForge.
            for kind, pattern in (("root","structure"),("toc","load order"),("identity","persistence identity"),("icon","icon header")):
                with zipfile.ZipFile(candidate) as src, zipfile.ZipFile(altered,"w") as dst:
                    for n in src.namelist():
                        data=src.read(n)
                        if kind=="toc" and n.endswith(".toc"): data=data.replace(b"Speech.lua",b"Missing.lua")
                        if kind=="identity" and n.endswith(".toc"): data=data.replace(b"SaltAndLightRecoveryDB",b"WrongRecoveryDB")
                        if kind=="icon" and n.endswith(".tga"): data=b""
                        dst.writestr(n,data)
                    if kind=="root": dst.writestr("README.txt",b"invalid loose root file")
                with self.assertRaisesRegex(ValueError,pattern):
                    verify(archive,altered,"lua5.1",sha)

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
