"""Build a CurseForge ZIP from the official eBible.org WEBP VPL archive."""
from pathlib import Path
from collections import defaultdict
import argparse, hashlib, json, re, zipfile
ROOT=Path(__file__).resolve().parent
BOOKS='''GEN|Genesis|50
EXO|Exodus|40
LEV|Leviticus|27
NUM|Numbers|36
DEU|Deuteronomy|34
JOS|Joshua|24
JDG|Judges|21
RUT|Ruth|4
1SA|1 Samuel|31
2SA|2 Samuel|24
1KI|1 Kings|22
2KI|2 Kings|25
1CH|1 Chronicles|29
2CH|2 Chronicles|36
EZR|Ezra|10
NEH|Nehemiah|13
EST|Esther|10
JOB|Job|42
PSA|Psalms|150
PRO|Proverbs|31
ECC|Ecclesiastes|12
SNG|Song of Solomon|8
ISA|Isaiah|66
JER|Jeremiah|52
LAM|Lamentations|5
EZK|Ezekiel|48
DAN|Daniel|12
HOS|Hosea|14
JOL|Joel|3
AMO|Amos|9
OBA|Obadiah|1
JON|Jonah|4
MIC|Micah|7
NAM|Nahum|3
HAB|Habakkuk|3
ZEP|Zephaniah|3
HAG|Haggai|2
ZEC|Zechariah|14
MAL|Malachi|4
MAT|Matthew|28
MRK|Mark|16
LUK|Luke|24
JHN|John|21
ACT|Acts|28
ROM|Romans|16
1CO|1 Corinthians|16
2CO|2 Corinthians|13
GAL|Galatians|6
EPH|Ephesians|6
PHP|Philippians|4
COL|Colossians|4
1TH|1 Thessalonians|5
2TH|2 Thessalonians|3
1TI|1 Timothy|6
2TI|2 Timothy|4
TIT|Titus|3
PHM|Philemon|1
HEB|Hebrews|13
JAS|James|5
1PE|1 Peter|5
2PE|2 Peter|3
1JN|1 John|5
2JN|2 John|1
3JN|3 John|1
JUD|Jude|1
REV|Revelation|22'''
BOOKS=[(a,b,int(c)) for a,b,c in (s.split('|') for s in BOOKS.splitlines())]
ALIASES={a:a for a,b,c in BOOKS}
ALIASES.update({'EXD':'EXO','DT':'DEU','DEUT':'DEU','JUDG':'JDG','JDG':'JDG','1SAM':'1SA','2SAM':'2SA','1KIN':'1KI','2KIN':'2KI','1KGS':'1KI','2KGS':'2KI','1CHR':'1CH','2CHR':'2CH','PS':'PSA','PSM':'PSA','PROV':'PRO','ECL':'ECC','SOL':'SNG','SOS':'SNG','SON':'SNG','EZE':'EZK','JOE':'JOL','NAH':'NAM','MAR':'MRK','LUC':'LUK','JOH':'JHN','PHI':'PHP','PHL':'PHP','PHILE':'PHM','1COR':'1CO','2COR':'2CO','1THE':'1TH','2THE':'2TH','1TIM':'1TI','2TIM':'2TI','JAM':'JAS','1PET':'1PE','2PET':'2PE','1JO':'1JN','2JO':'2JN','3JO':'3JN','JUDE':'JUD'})
for a,b,c in BOOKS: ALIASES[b.upper().replace(' ','')]=a
LINE=re.compile(r'^(.+?)\s+(\d+):(\d+(?:[-–]\d+)?[a-z]?)(?:[ \t](.*))?
def lua(s):
    # JSON strings with literal Unicode are valid Lua strings for these inputs.
    if any(ord(ch)<32 and ch not in '\n\r\t' for ch in s): raise ValueError('Unexpected control character')
    return json.dumps(s,ensure_ascii=False)
def parse(raw):
    chapters=defaultdict(list); seen=set()
    for i,line in enumerate(raw.decode('utf-8-sig').splitlines(),1):
        if not line.strip(): continue
        m=LINE.fullmatch(line)
        if not m: raise ValueError(f'Unrecognized source line {i}: {line[:100]}')
        code=ALIASES.get(m[1].upper().replace(' ','').replace('.',''))
        if not code: raise ValueError(f'Unrecognized book at line {i}: {m[1]}')
        ch=int(m[2]); verse=m[3]; text=m[4] or ''
        if (code,ch,verse) in seen: raise ValueError(f'Duplicate verse: {code} {ch}:{verse}')
        seen.add((code,ch,verse)); chapters[code,ch].append((verse,text))
    expected={(code,c) for code,_,count in BOOKS for c in range(1,count+1)}
    if set(chapters)!=expected: raise ValueError(f'Chapter coverage mismatch: missing {sorted(expected-set(chapters))[:12]}, extra {sorted(set(chapters)-expected)[:12]}')
    if not 30000 <= len(seen) <= 32000: raise ValueError(f'Unexpected verse count {len(seen)}')
    for key, verses in chapters.items():
        nums=[int(re.match(r'\d+',v)[0]) for v,_ in verses]
        if nums!=sorted(nums): raise ValueError(f'Verses out of order in {key}')
    return chapters,len(seen)
def build(src,out,expected_sha):
    archive_sha = hashlib.sha256(src.read_bytes()).hexdigest()
    if archive_sha != expected_sha.lower(): raise ValueError('Archive SHA-256 mismatch')
    with zipfile.ZipFile(src) as z:
        members=[n for n in z.namelist() if Path(n).name=='engwebp_vpl.txt']
        if len(members)!=1: raise ValueError('Expected exactly one engwebp_vpl.txt from the official WEBP archive')
        raw=z.read(members[0])
    chapters,verses=parse(raw)
    data=['local _, addon = ...','addon.translation = "WEBP"','addon.fullBible = true','addon.studyIDs = {["webp-mat-5"]=true,["webp-psa-23"]=true,["webp-jhn-13"]=true,["webp-gal-5"]=true,["webp-php-2"]=true,["webp-mat-11"]=true,["webp-eph-6"]=true}','addon.passages = {']
    for code,name,count in BOOKS:
        for c in range(1,count+1):
            rows=chapters[code,c]; ref=f'{name} {c}'; body='\n\n'.join(v+' '+t for v,t in rows)
            data.append('    {id='+lua(f'webp-{code.lower()}-{c}')+', ref='+lua(ref)+', title='+lua(name)+', text='+lua(body)+', prompt='+lua('What does this chapter teach, and how can I respond in faith?')+'},')
    data.append('}')
    manifest=f'World English Bible Protestant Edition (WEBP), public domain.\nSource: https://ebible.org/Scriptures/engwebp_vpl.zip\nSource archive SHA-256: {archive_sha}\nSource text SHA-256: {hashlib.sha256(raw).hexdigest()}\n66 books; {len(chapters)} chapters; {verses} verse records.\nCandidate export; Scripture fidelity must be independently verified before release.\nWorld English Bible is a trademark of eBible.org.\nhttps://ebible.org/bible/details.php?id=engwebp\n'
    with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED) as z:
        for n in ['Core.lua','SaltAndLight.toc','Icon.tga']:
            
            if n=='SaltAndLight.toc':
                toc=(ROOT/'SaltAndLight'/n).read_text().replace('0.2.1-alpha','0.2.1-webp-candidate').replace('Alpha edition.','Unverified WEBP development candidate.').replace('KJV development excerpts; rights vary by jurisdiction; not release text.','World English Bible Protestant Edition (WEBP); public domain; https://ebible.org/Scriptures/engwebp_vpl.zip')
                z.writestr('SaltAndLight/'+n,toc)
            else: z.write(ROOT/'SaltAndLight'/n,'SaltAndLight/'+n)
        z.writestr('SaltAndLight/Data.lua','\n'.join(data)+'\n')
        z.writestr('SaltAndLight/SCRIPTURE-NOTICE.txt',manifest)
        z.write(ROOT.parents[1]/'LICENSE','SaltAndLight/LICENSE')
        z.writestr('SaltAndLight/README.txt','Development candidate, not approved for distribution. World English Bible Protestant Edition (WEBP), public domain. Source: https://ebible.org/Scriptures/engwebp_vpl.zip. See SCRIPTURE-NOTICE.txt.\n')
    print(f'Built {out}: {len(chapters)} chapters, {verses} verse records. Test in WoW Forever before publishing.')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('archive',type=Path);p.add_argument('--out',type=Path,default=ROOT/'SaltAndLight-v0.2.1-webp-candidate.zip');p.add_argument('--sha256',required=True);a=p.parse_args();build(a.archive,a.out,a.sha256)
)
def lua(s):
    # JSON strings with literal Unicode are valid Lua strings for these inputs.
    if any(ord(ch)<32 and ch not in '\n\r\t' for ch in s): raise ValueError('Unexpected control character')
    return json.dumps(s,ensure_ascii=False)
def parse(raw):
    chapters=defaultdict(list); seen=set()
    for i,line in enumerate(raw.decode('utf-8-sig').splitlines(),1):
        if not line.strip(): continue
        m=LINE.fullmatch(line.strip())
        if not m: raise ValueError(f'Unrecognized source line {i}: {line[:100]}')
        code=ALIASES.get(m[1].upper().replace(' ','').replace('.',''))
        if not code: raise ValueError(f'Unrecognized book at line {i}: {m[1]}')
        ch=int(m[2]); verse=m[3]; text=m[4]
        if (code,ch,verse) in seen: raise ValueError(f'Duplicate verse: {code} {ch}:{verse}')
        seen.add((code,ch,verse)); chapters[code,ch].append((verse,text))
    expected={(code,c) for code,_,count in BOOKS for c in range(1,count+1)}
    if set(chapters)!=expected: raise ValueError(f'Chapter coverage mismatch: missing {sorted(expected-set(chapters))[:12]}, extra {sorted(set(chapters)-expected)[:12]}')
    if not 30000 <= len(seen) <= 32000: raise ValueError(f'Unexpected verse count {len(seen)}')
    for key, verses in chapters.items():
        nums=[int(re.match(r'\d+',v)[0]) for v,_ in verses]
        if nums!=sorted(nums): raise ValueError(f'Verses out of order in {key}')
    return chapters,len(seen)
def build(src,out):
    archive_sha = hashlib.sha256(src.read_bytes()).hexdigest()
    with zipfile.ZipFile(src) as z:
        members=[n for n in z.namelist() if Path(n).name=='engwebp_vpl.txt']
        if len(members)!=1: raise ValueError('Expected exactly one engwebp_vpl.txt from the official WEBP archive')
        raw=z.read(members[0])
    chapters,verses=parse(raw)
    data=['local _, addon = ...','addon.translation = "WEBP"','addon.fullBible = true','addon.studyIDs = {["webp-mat-5"]=true,["webp-psa-23"]=true,["webp-jhn-13"]=true,["webp-gal-5"]=true,["webp-php-2"]=true,["webp-mat-11"]=true,["webp-eph-6"]=true}','addon.passages = {']
    for code,name,count in BOOKS:
        for c in range(1,count+1):
            rows=chapters[code,c]; ref=f'{name} {c}'; body='\n\n'.join(v+' '+t for v,t in rows)
            data.append('    {id='+lua(f'webp-{code.lower()}-{c}')+', ref='+lua(ref)+', title='+lua(name)+', text='+lua(body)+', prompt='+lua('What does this chapter teach, and how can I respond in faith?')+'},')
    data.append('}')
    manifest=f'World English Bible Protestant Edition (WEBP), public domain.\nSource: https://ebible.org/Scriptures/engwebp_vpl.zip\nSource archive SHA-256: {archive_sha}\nSource text SHA-256: {hashlib.sha256(raw).hexdigest()}\n66 books; {len(chapters)} chapters; {verses} verse records.\nCandidate export; Scripture fidelity must be independently verified before release.\nWorld English Bible is a trademark of eBible.org.\nhttps://ebible.org/bible/details.php?id=engwebp\n'
    with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED) as z:
        for n in ['Core.lua','SaltAndLight.toc','Icon.tga']:
            
            if n=='SaltAndLight.toc':
                toc=(ROOT/'SaltAndLight'/n).read_text().replace('0.2.1-alpha','0.2.1-webp-candidate').replace('Alpha edition.','Unverified WEBP development candidate.').replace('KJV development excerpts; rights vary by jurisdiction; not release text.','World English Bible Protestant Edition (WEBP); public domain; https://ebible.org/Scriptures/engwebp_vpl.zip')
                z.writestr('SaltAndLight/'+n,toc)
            else: z.write(ROOT/'SaltAndLight'/n,'SaltAndLight/'+n)
        z.writestr('SaltAndLight/Data.lua','\n'.join(data)+'\n')
        z.writestr('SaltAndLight/SCRIPTURE-NOTICE.txt',manifest)
        z.write(ROOT.parents[1]/'LICENSE','SaltAndLight/LICENSE')
        z.writestr('SaltAndLight/README.txt','Development candidate, not approved for distribution. World English Bible Protestant Edition (WEBP), public domain. Source: https://ebible.org/Scriptures/engwebp_vpl.zip. See SCRIPTURE-NOTICE.txt.\n')
    print(f'Built {out}: {len(chapters)} chapters, {verses} verse records. Test in WoW Forever before publishing.')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('archive',type=Path);p.add_argument('--out',type=Path,default=ROOT/'SaltAndLight-v0.2.1-webp-candidate.zip');a=p.parse_args();build(a.archive,a.out)
