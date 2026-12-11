"""Independent comparison of candidate Lua data with the official VPL archive.
Requires Python 3 and a Lua 5.1 interpreter. This check is not publication approval.
"""
import argparse, hashlib, re, struct, subprocess, tempfile, zipfile
from collections import defaultdict
from pathlib import Path
from build import ALIASES, BOOKS

def verify(archive, candidate, lua, expected_sha):
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    if digest.lower() != expected_sha.lower():
        raise ValueError("Archive SHA-256 does not match the supplied trusted digest")
    with zipfile.ZipFile(archive) as z:
        members = [n for n in z.namelist() if Path(n).name == "engwebp_vpl.txt"]
        if len(members) != 1:
            raise ValueError("Expected one official VPL text file")
        source = z.read(members[0])
    # Independent reader of source rows; do not call the builder's parse function.
    records = defaultdict(list)
    seen = set()
    for number, row in enumerate(source.decode("utf-8-sig").splitlines(), 1):
        if not row.strip():
            continue
        match = re.fullmatch(r"(.+?)\s+([0-9]+):([0-9]+(?:[-–][0-9]+)?[a-z]?)(?:[ \t](.*))?", row)
        if not match:
            raise ValueError(f"Unrecognized source record {number}")
        book, chapter, verse, words = match.groups()
        words = words if words is not None else ''
        code = ALIASES[book.upper().replace(" ", "").replace(".", "")]
        key = (code, int(chapter), verse)
        if key in seen:
            raise ValueError(f"Duplicate verse {key}")
        seen.add(key)
        records[code, int(chapter)].append(verse + " " + words)
    expected = []
    expected_keys = {(code, n) for code, name, count in BOOKS for n in range(1, count + 1)}
    if len(BOOKS) != 66 or len(expected_keys) != 1189 or set(records) != expected_keys:
        raise ValueError("Source canon/chapter mismatch")
    for code, name, count in BOOKS:
        for chapter in range(1, count + 1):
            expected.append(f"H\twebp-{code.lower()}-{chapter}\t{name} {chapter}\t{name}\n")
            expected.extend(f"V\t{row}\n" for row in records[code, chapter])
            words = " ".join(row.split(" ", 1)[1] for row in records[code, chapter])
            normalized = " ".join(re.split(r"[ \t\r\n\v\f]+", words.strip(" \t\r\n\v\f")))
            expected.append("A\t" + normalized.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;") + "\n")
    with zipfile.ZipFile(candidate) as z:
        names = z.namelist()
        required = {"SaltAndLight/Core.lua", "SaltAndLight/Speech.lua", "SaltAndLight/Journal.lua", "SaltAndLight/Data.lua", "SaltAndLight/SaltAndLight.toc",
                    "SaltAndLight/Icon.tga", "SaltAndLight/SCRIPTURE-NOTICE.txt",
                    "SaltAndLight/README.txt", "SaltAndLight/LICENSE"}
        if set(names) != required or len(names) != len(required) or z.testzip() is not None:
            raise ValueError("Candidate ZIP structure or integrity mismatch")
        notice = z.read("SaltAndLight/SCRIPTURE-NOTICE.txt").decode()
        if digest not in notice or hashlib.sha256(source).hexdigest() not in notice:
            raise ValueError("Source digest missing in notice")
        toc = z.read("SaltAndLight/SaltAndLight.toc").decode()
        # Exact allowlist above excludes nested archives, root files, dev tools and private data.
        metadata = {}
        load_order = []
        for line in toc.splitlines():
            line = line.strip()
            if line.startswith("##"):
                key, sep, value = line[2:].partition(":")
                if not sep or key.strip() in metadata:
                    raise ValueError("Invalid or duplicate TOC metadata")
                metadata[key.strip()] = value.strip()
            elif line and not line.startswith("#"):
                load_order.append(line)
        if load_order != ["Data.lua", "Speech.lua", "Journal.lua", "Core.lua"]:
            raise ValueError("TOC load order or missing script mismatch")
        if metadata.get("Interface") != "16001" or metadata.get("SavedVariables") != "SaltAndLightDB, SaltAndLightRecoveryDB":
            raise ValueError("TOC interface or persistence identity mismatch")
        if metadata.get("Title") != "Of Salt and Earth" or not re.fullmatch(r"\d+\.\d+\.\d+-webp-candidate", metadata.get("Version", "")):
            raise ValueError("TOC branding or version mismatch")
        if metadata.get("IconTexture") != r"Interface\AddOns\SaltAndLight\Icon":
            raise ValueError("TOC icon reference mismatch")
        if "Permission is hereby granted" not in z.read("SaltAndLight/LICENSE").decode():
            raise ValueError("MIT license missing")
        icon = z.read("SaltAndLight/Icon.tga")
        if len(icon)<18:
            raise ValueError("Truncated icon header")
        _, cmap, image_type, _, _, _, _, _, width, height, depth, _ = struct.unpack("<BBBHHBHHHHBB", icon[:18])
        if cmap != 0 or image_type not in (2,10) or depth not in (24,32) or not (0<width<=1024 and 0<height<=1024) or width & (width-1) or height & (height-1):
            raise ValueError("Unsupported TGA icon structure")
        scripts = {name:z.read("SaltAndLight/"+name) for name in load_order}
        readme = z.read("SaltAndLight/README.txt").decode()
        if "## Title: Of Salt and Earth" not in toc or "KJV" in toc or "KJV" in readme or "Of Salt and Earth" not in readme:
            raise ValueError("Candidate branding or translation notice mismatch")
        if not all("WEBP" in v and "public domain" in v for v in (toc, readme, notice)):
            raise ValueError("Missing translation rights notice")
        data = z.read("SaltAndLight/Data.lua")
        narration = z.read("SaltAndLight/Speech.lua")
    script = r'''
local addon={}
assert(loadfile(arg[1]))("SaltAndLight", addon)
assert(addon.translation=="WEBP" and addon.fullBible==true)
assert(#addon.passages==1189)
assert(loadfile(arg[2]))("SaltAndLight",addon)
for _,p in ipairs(addon.passages) do
    io.write("H\t",p.id,"\t",p.ref,"\t",p.title,"\n")
    for row in (p.text.."\n"):gmatch("([^\n]*)\n") do
        if row~="" then io.write("V\t",row,"\n") end
    end
    local groups=assert(addon.speech.makeReadingSegments(p), "Cannot parse narration for "..p.id)
    local parts={}
    for _,g in ipairs(groups) do assert(#g.spoken<=500 and #g.spoken>0); parts[#parts+1]=g.spoken end
    io.write("A\t",table.concat(parts," "),"\n")
end
'''
    with tempfile.TemporaryDirectory() as d:
        reader, payload = Path(d)/"read.lua", Path(d)/"Data.lua"
        reader.write_text(script, encoding="utf-8")
        payload.write_bytes(data)
        speech = Path(d)/"Speech.lua"
        speech.write_bytes(narration)
        for name, source_bytes in scripts.items():
            script_path=Path(d)/name
            script_path.write_bytes(source_bytes)
            # Compile every packaged script without executing game APIs.
            subprocess.run([lua, "-e", "assert(loadfile(os.getenv('ADDON_SCRIPT')))",], env={**__import__("os").environ,"ADDON_SCRIPT":str(script_path)}, check=True, capture_output=True, timeout=30)
        result = subprocess.run([lua, str(reader), str(payload), str(speech)], check=True, capture_output=True, timeout=120)
    wanted = "".join(expected).encode("utf-8")
    if result.stdout != wanted:
        # Do not print Scripture or private information in CI logs.
        raise ValueError("Generated Lua chapter/verse identifiers or text differ from the official source")
    print("Verified one SaltAndLight root, exact TOC/load order, saved data identity, icon header, license and all packaged Lua syntax")
    print(f"Verified 66 books, 1189 chapters, {len(seen)} verse records; all chapter narration inputs preserve source words")
    print(f"Source archive SHA-256: {digest}")
    print(f"Candidate SHA-256: {hashlib.sha256(candidate.read_bytes()).hexdigest()}")
    print("Automated comparison passed; independent human review and live tests still required.")

if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("archive", type=Path)
    p.add_argument("candidate", type=Path)
    p.add_argument("--sha256", required=True, help="Digest of independently retrieved official archive")
    p.add_argument("--lua", default="lua5.1")
    a = p.parse_args()
    verify(a.archive, a.candidate, a.lua, a.sha256)
