"""Make a flat, extract-in-place update from verified private build folders."""
from argparse import ArgumentParser
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from archive_edition import editions
from package import GIT_BUDGET, VERSION, check_size, package, sha

# Only shipped program files can enter a patch. Refuse new dependencies until
# their upgrade path has been reviewed. Never scan the player's installation.
ALLOWED = {
    "LICENSE", "ASSETS.md", "NOTICE.md",
    "NightTransit.pck", "index.music-07.pck", "index.music-08.pck",
    "index.art-cabin.pck", "index.art-scenery.pck", "index.art-weather.pck",
    "Set up narration.cmd", "Narrator/setup.py", "Narrator/speak.py",
    "Narrator/Guide.md", "Narrator/system_voice.ps1",
    "CREDITS.txt", "Dictionaries/Sources.md", "Play Night Transit.cmd",
    "PLAY.txt", "README.md", "SHA256.txt",
    "Start phone pairing.cmd", "Phone pairing.md", "Phone pairing.ps1", "pairing_qr.py",
    "Set up Hy-MT3.cmd", "Translator/Sources.md", "Translator/translate.py",
    "Translator/hymt3.py", "Translator/setup_hymt3.py",
}

def inventory(base):
    sums = base / 'SHA256.txt'
    hashes = {}
    for row in sums.read_text(encoding="utf8").splitlines():
        digest, name = row.split('  ', 1)
        if name in hashes or not (base/name).resolve().is_relative_to(base.resolve()):
            raise ValueError(f"Invalid inventory entry {name}")
        if sha(base/name) != digest:
            raise ValueError(f"Bad baseline file {name}")
        hashes[name] = digest
    hashes["SHA256.txt"] = sha(sums)
    return hashes

def verify_install(old, archive, target):
    with TemporaryDirectory(prefix="night-upgrade-") as scratch:
        folder=Path(scratch)/'Night Transit 02.37'
        shutil.copytree(old,folder,ignore=shutil.ignore_patterns('.git'))
        markers=["Books/my novel.epub","Translator/models/installed.gguf",
                 "Narrator/ready.txt","Narrator/kokoro-v1/personal.test","Translator/ready.txt","Translator/hymt3.ready","NightTransit.exe",
                 "Translator/Hy-MT3-1.8B-Q4_K_M.gguf","custom/reading.cfg"]
        for name in markers:
            path=folder/name
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_bytes(b'personal data')
        with ZipFile(archive) as z:
            z.extractall(folder)
        if inventory(folder)!=target or any((folder/name).read_bytes()!=b'personal data' for name in markers):
            raise ValueError("Overlay check failed")
        print(f"PASS {old.name} overlay matches full build and leaves custom files intact")

def delta(target, fresh, baselines):
    books=editions()
    files={}
    for old in baselines:
        previous=inventory(old)
        if previous.keys()-fresh.keys():
            raise ValueError("An extract-only update cannot delete files")
        for name,digest in fresh.items():
            if previous.get(name)!=digest:
                if name not in ALLOWED and books.get(name)!=digest:
                    raise ValueError(f"Unexpected change to {name}, check manually")
                files[name]=target/name
    return files

def main():
    cli=ArgumentParser(description=__doc__)
    cli.add_argument("target",type=Path)
    cli.add_argument("output",type=Path)
    cli.add_argument("baseline",nargs='+',type=Path,help="verified 5.8 installation")
    cli.add_argument("--legacy",nargs='+',type=Path,help="verified 5.4 through 5.6 installations")
    args=cli.parse_args()
    fresh=inventory(args.target)
    files=delta(args.target, fresh, args.baseline)
    args.output.mkdir(exist_ok=True,parents=True)
    path=args.output/f'Night-Transit-{VERSION}-Update.zip'
    package(path,files)
    check_size(path.name,path.stat().st_size,GIT_BUDGET)
    for old in args.baseline:
        verify_install(old,path,fresh)
    fingerprint=f"{sha(path)}  {path.name}"
    (args.output/'SHA256.txt').write_text(fingerprint+'\n',encoding='ascii')
    print(fingerprint, path.stat().st_size, "bytes", sorted(files))
    (args.output/'README.md').write_text(f"""# Night Transit • {VERSION} update from Windows 5.8

Use the local ZIP in this folder.

Close Night Transit. Open **{path.name}** and extract its contents directly into your 5.8 game folder, beside **NightTransit.pck**. Replace matching files. Keep your existing music packs 01 to 08, Books, Translator and Dictionaries. There should now be eight music packs, three art packs and the main NightTransit.pck. Run **Set up narration.cmd** once if you want the offline Kokoro voices. Start the game as usual.

For older versions, extract the complete game to a new folder and copy personal EPUBs into Books. Keep a backup of the previous installation.

[Upstream project](https://github.com/noflagassigned/Night-Transit)
""",encoding="utf8")

    if args.legacy:
        # The union exceeds the Git file budget as one ZIP. Stage the individual
        # files for a branch archive. Identical files reuse full build Git blobs.
        legacy=delta(args.target, fresh, args.legacy)
        destination=args.output.parent/'legacy'
        destination.mkdir()
        with TemporaryDirectory(prefix='night-legacy-') as scratch:
            path=Path(scratch)/"legacy.zip"
            package(path,legacy)
            for old in args.legacy:
                verify_install(old,path,fresh)
            with ZipFile(path) as archive:
                archive.extractall(destination)
        print("Legacy overlay",sorted(legacy))

if __name__=="__main__":
    main()
