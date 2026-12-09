"""Owner approval 2026-12-08: service areas become GTA (Toronto, York, Peel, Halton, Durham), Hamilton, Waterloo Region,
Simcoe County and Muskoka. Derive new translation-memory entries from existing ones by applying the same English change
to the key and the matching, language-specific change to each translation."""
import json, os, re
HERE = os.path.dirname(os.path.abspath(__file__))

def en(s):
    s = re.sub(r'Hamilton, Kitchener[–-]Cambridge,? and (the Muskoka region|Muskoka)', r'Hamilton, Waterloo Region, Simcoe County and \1', s)
    s = s.replace('Hamilton · Kitchener–Cambridge · Muskoka', 'Hamilton · Waterloo Region · Simcoe County · Muskoka')
    s = s.replace('Service areas: GTA, Hamilton, Kitchener-Cambridge, Muskoka', 'Service areas: GTA, Hamilton, Waterloo, Simcoe, Muskoka')
    return s

K = r'Kitchener[–-]Cambridge'
RULES = {
 'pt': [(r'em Hamilton, ' + K + r' e Muskoka', 'em Hamilton, na região de Waterloo, no condado de Simcoe e em Muskoka'),
        (r'Hamilton, ' + K + r' e a região de Muskoka', 'Hamilton, a região de Waterloo, o condado de Simcoe e a região de Muskoka'),
        (r'Hamilton, ' + K + r' e Muskoka', 'Hamilton, a região de Waterloo, o condado de Simcoe e Muskoka'),
        (r'Hamilton · ' + K + r' · Muskoka', 'Hamilton · Região de Waterloo · Condado de Simcoe · Muskoka'),
        (r'Hamilton, ' + K + r', Muskoka', 'Hamilton, Waterloo, Simcoe, Muskoka')],
 'es': [(r'Hamilton, ' + K + r' y la región de Muskoka', 'Hamilton, la región de Waterloo, el condado de Simcoe y la región de Muskoka'),
        (r'Hamilton, ' + K + r' y Muskoka', 'Hamilton, la región de Waterloo, el condado de Simcoe y Muskoka'),
        (r'Hamilton · ' + K + r' · Muskoka', 'Hamilton · Región de Waterloo · Condado de Simcoe · Muskoka'),
        (r'Hamilton, ' + K + r', Muskoka', 'Hamilton, Waterloo, Simcoe, Muskoka')],
 'fr': [(r'à Hamilton, à ' + K + r' et dans la région de Muskoka', 'à Hamilton, dans la région de Waterloo, dans le comté de Simcoe et dans la région de Muskoka'),
        (r'à Hamilton, à ' + K + r' et en Muskoka', 'à Hamilton, dans la région de Waterloo, dans le comté de Simcoe et en Muskoka'),
        (r'de Hamilton, de ' + K + r' et de Muskoka', 'de Hamilton, de la région de Waterloo, du comté de Simcoe et de Muskoka'),
        (r'Hamilton, ' + K + r' et la région de Muskoka', 'Hamilton, la région de Waterloo, le comté de Simcoe et la région de Muskoka'),
        (r'Hamilton · ' + K + r' · Muskoka', 'Hamilton · Région de Waterloo · Comté de Simcoe · Muskoka'),
        (r'Hamilton, ' + K + r', Muskoka', 'Hamilton, Waterloo, Simcoe, Muskoka')],
 'it': [(r'a Hamilton, ' + K + r' e nella regione di Muskoka', 'a Hamilton, nella regione di Waterloo, nella contea di Simcoe e nella regione di Muskoka'),
        (r'a Hamilton, a ' + K + r' e nella regione di Muskoka', 'a Hamilton, nella regione di Waterloo, nella contea di Simcoe e nella regione di Muskoka'),
        (r'a Hamilton, a ' + K + r' e a Muskoka', 'a Hamilton, nella regione di Waterloo, nella contea di Simcoe e a Muskoka'),
        (r'di Hamilton, di ' + K + r' e di Muskoka', 'di Hamilton, della regione di Waterloo, della contea di Simcoe e di Muskoka'),
        (r'Hamilton, ' + K + r' e la regione di Muskoka', 'Hamilton, la regione di Waterloo, la contea di Simcoe e la regione di Muskoka'),
        (r'Hamilton · ' + K + r' · Muskoka', 'Hamilton · Regione di Waterloo · Contea di Simcoe · Muskoka'),
        (r'Hamilton, ' + K + r', Muskoka', 'Hamilton, Waterloo, Simcoe, Muskoka')],
}

def run():
    for l, rules in RULES.items():
        f = os.path.join(HERE, 'tm_%s.json' % l); t = json.load(open(f)); added = 0; left = []
        for part in ('segments', 'attrs'):
            d = t[part]
            for k, v in list(d.items()):
                nk = en(k)
                if nk == k or nk in d: continue
                nv = v
                for a, b in rules: nv = re.sub(a, b, nv)
                if re.search(K, nv): left.append(nv[:120]); continue
                d[nk] = nv; added += 1
        json.dump(t, open(f, 'w'), ensure_ascii=False, indent=1)
        print(l, 'added', added, 'unresolved', len(left)); [print('   ', x) for x in left]

if __name__ == '__main__':
    run()
