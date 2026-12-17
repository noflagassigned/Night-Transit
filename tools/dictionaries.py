"""Build the three offline lexicons from the snapshots in project/DICTIONARIES.md."""
import gzip, json, re, struct, sys, zlib
from pathlib import Path
from collections import defaultdict
from shutil import copyfile

root = Path(sys.argv[1])
dest = root / 'Dictionaries'
dest.mkdir(exist_ok=True)
entries = defaultdict(list)
aliases = defaultdict(list)


def add(word, text):
    word = word.lower()
    if text and text not in entries[word] and len(entries[word]) < 8:
        entries[word].append(text[:650])


def alias(form, word):
    form, word = form.lower(), word.lower()
    if form != word and form and ' ' not in form and word not in aliases[form]:
        aliases[form].append(word)


def write(lang):
    buckets = [[] for _ in range(8192)]
    for word in sorted(entries.keys() | aliases.keys()):
        h = 0
        for ch in word:
            h = (h*31 + ord(ch)) % len(buckets)
        buckets[h].append(word)
    path = dest / (lang+'.ntd')
    with path.open('wb') as out:
        out.write(b'NTD1' + bytes(len(buckets)*12))
        pointers = []
        for group in buckets:
            data = {w:[entries.get(w,[]),aliases.get(w,[])[:4]] for w in group}
            raw = json.dumps(data,ensure_ascii=False,separators=(',',':')).encode()
            packed = zlib.compress(raw,7)
            pointers.append(struct.pack('<III',out.tell(),len(packed),len(raw)))
            out.write(packed)
        out.seek(4)
        out.writelines(pointers)
    print(lang,len(entries),'defined',sum(map(len,buckets)),'keys',path.stat().st_size,'bytes',flush=True)
    for key in 'incandescent cities habíamos pudieron caminando desaparecieron tuviese 城市'.split():
        if key in entries or key in aliases:print(key,aliases.get(key),str(entries.get(key))[:100])
    entries.clear()
    aliases.clear()


def english():
    directory = root/'wordnet'
    pron = {}
    for line in (root/'cmu').read_text().splitlines():
        word, sounds = line.split(' ',1)
        pron[word] = sounds.split('#')[0].strip()
    for pos in ['noun','verb','adj','adv']:
        senses = {}
        for line in (directory/('data.'+pos)).read_text().splitlines():
            if line.startswith(' '):continue
            head, gloss = line.split('|',1)
            f = head.split()
            words = [re.sub(r'\(.*','',w.replace('_',' ')) for w in f[4:4+2*int(f[3],16):2]]
            senses[f[0]] = (words,gloss.strip())
        for line in (directory/('index.'+pos)).read_text().splitlines():
            if line.startswith(' '):continue
            f = line.split()
            key = f[0].replace('_',' ')
            if ' ' in key:continue
            for ident in f[-int(f[2]):][:5]:
                group, gloss = senses[ident]
                synonyms = [w for w in group if w.lower()!=key][:3]
                add(key, pos+'   ·   '+gloss+('  ~  '+', '.join(synonyms) if synonyms else ''))
        for line in (directory/(pos+'.exc')).read_text().splitlines():
            form,*base = line.split()
            for lemma in base:
                if lemma in entries:alias(form,lemma)
    for key, lines in entries.items():
        if key in pron:lines.insert(0,'US   /   '+pron[key])
    write('en')


def chinese():
    for line in gzip.open(root/'ced.gz','rt'):
        if line.startswith('#'):continue
        trad, simp, rest = line.strip().split(' ',2)
        pinyin, gloss = rest.split(']',1)
        pinyin = ' '.join(accent(s) for s in pinyin[1:].split())
        for k in {trad,simp}:
            other = (trad if k==simp else simp) if trad!=simp else ''
            add(k,(other+'   ' if other else '')+pinyin+'   ·   '+gloss.strip(' /').replace('/',' • '))
    write('zh')


def accent(s):
    s = s.replace('u:','ü').replace('v','ü')
    if not s or s[-1] not in '12345':return s
    tone = int(s[-1])-1
    s = s[:-1]
    if tone==4:return s
    vowels='aeiouü'
    v = s.lower()
    i = next((v.index(x) for x in ('a','e','ou') if x in v), max((j for j,c in enumerate(v) if c in vowels), default=-1))
    if i<0:return s
    c = ['āáǎà','ēéěè','īíǐì','ōóǒò','ūúǔù','ǖǘǚǜ'][vowels.index(v[i])][tone]
    return s[:i]+(c.upper() if s[i].isupper() else c)+s[i+1:]


def spanish():
    for line in gzip.open(root/'es.gz'):
        if b'"lang_code": "es"' not in line:continue
        row = json.loads(line)
        key = row['word'].lower()
        if row['lang_code']!='es' or ' ' in key:continue
        for sense in row.get('senses',[]):
            for ref in sense.get('form_of',[]):alias(key,ref['word'])
            for gloss in sense.get('glosses',[])[:2]:
                add(key,row.get('pos_title','')+'   ·   '+gloss)
        for form in row.get('forms',[]):
            name = form['form'].strip()
            if name.isalpha():alias(name,key)
    write('es')


if __name__=='__main__':
    for name,fn in [('en',english),('zh',chinese),('es',spanish)]:
        if len(sys.argv)==2 or name in sys.argv[2:]:fn()
    for source,target in [('wordnet/LICENSE','WordNet.txt'),('cmu-license','CMU.txt'),('OFL.txt','OFL.txt'),('noto.otf','NotoSansSC-Regular.otf')]:
        copyfile(root/source,dest/target)
    copyfile(Path(__file__).resolve().parents[1]/'project/DICTIONARIES.md',dest/'Sources.md')
