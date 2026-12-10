"""Task 014 (Dec 2026): Glen Park Project — owner photos of 9 Dec 2026 (IMG_0403-0406, owner folder "12 - Glen Park Project").
Owner confirmed: project name "Glen Park Project"; client permission to publish; the architectural drywall work shown is complete,
other construction is still ongoing. No city given, so none is shown. Photos are authentic: converted from HEIC (Display P3 -> sRGB),
resized only, no retouching. Idempotent: images, projects.json entry, media dims and translation memories."""
import sys, os, json, html
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, '/home/claude/lib'); sys.path.insert(0, HERE)
from pick import full
from PIL import Image
REPO = '/home/claude/ricarti-drywall-website/images'; OUT = REPO + '/m'
L = ('en', 'pt', 'es', 'fr', 'it')
NAME = 'Glen Park Project'; PID = 'glen-park'
CAPS = {
 'G12_IMG_0403': ('Curved stair wall rising to the raked soffit, with a rounded end at its base.',
                  'Parede curva da escada subindo até o forro inclinado, com a extremidade arredondada na base.',
                  'Muro curvo de la escalera que sube hasta el plafón inclinado, con el extremo redondeado en la base.',
                  'Mur d’escalier courbe montant jusqu’au soffite incliné, avec une extrémité arrondie à sa base.',
                  'Parete curva della scala che sale fino all’intradosso inclinato, con l’estremità arrotondata alla base.'),
 'G12_IMG_0404': ('Curved guard walls around the stair opening, under the raked soffit.',
                  'Paredes-guarda curvas ao redor da abertura da escada, sob o forro inclinado.',
                  'Muros de protección curvos alrededor del hueco de la escalera, bajo el plafón inclinado.',
                  'Murs-garde-corps courbes autour de la trémie d’escalier, sous le soffite incliné.',
                  'Parapetti curvi in cartongesso attorno al vano scala, sotto l’intradosso inclinato.'),
 'G12_IMG_0405': ('The staircase from the side: raked soffit, guard wall and rounded ends.',
                  'A escada vista de lado: forro inclinado, parede-guarda e extremidades arredondadas.',
                  'La escalera vista de lado: plafón inclinado, muro de protección y extremos redondeados.',
                  'L’escalier vu de côté : soffite incliné, mur-garde-corps et extrémités arrondies.',
                  'La scala vista di lato: intradosso inclinato, parapetto ed estremità arrotondate.'),
 'G12_IMG_0406': ('The curved stair wall, seen along the length of the main floor.',
                  'A parede curva da escada, vista ao longo de todo o piso principal.',
                  'El muro curvo de la escalera, visto a lo largo de toda la planta principal.',
                  'Le mur d’escalier courbe, vu sur toute la longueur de l’étage principal.',
                  'La parete curva della scala, vista lungo tutto il piano principale.'),
}
ORDER = ['G12_IMG_0403', 'G12_IMG_0404', 'G12_IMG_0405', 'G12_IMG_0406']
SUMMARY = ('A custom staircase finished in drywall: curved guard walls, rounded ends and a raked soffit that turns into the wall in one continuous curve. Our architectural drywall work is complete; other construction on the project is still under way.',
           'Uma escada sob medida com acabamento em drywall: paredes-guarda curvas, extremidades arredondadas e um forro inclinado que se une à parede em uma única curva contínua. Nosso trabalho de drywall arquitetônico está concluído; outras etapas da obra ainda estão em andamento.',
           'Una escalera a medida terminada en drywall: muros de protección curvos, extremos redondeados y un plafón inclinado que se une al muro en una sola curva continua. Nuestro trabajo de drywall arquitectónico está terminado; otras etapas de la obra siguen en curso.',
           'Un escalier sur mesure fini en gypse : murs-garde-corps courbes, extrémités arrondies et soffite incliné qui rejoint le mur en une seule courbe continue. Nos travaux de gypse architectural sont terminés; d’autres travaux se poursuivent sur le chantier.',
           'Una scala su misura rifinita in cartongesso: parapetti curvi, estremità arrotondate e un intradosso inclinato che si unisce alla parete in un’unica curva continua. Il nostro lavoro di cartongesso architettonico è concluso; altre lavorazioni del cantiere sono ancora in corso.')
COVER_ALT = ('Curved drywall stair wall with a rounded end at its base, Glen Park Project',
             'Parede curva de drywall na escada, com a extremidade arredondada na base, Glen Park Project',
             'Muro curvo de drywall en la escalera, con el extremo redondeado en la base, Glen Park Project',
             'Mur d’escalier courbe en gypse, avec une extrémité arrondie à sa base, Glen Park Project',
             'Parete curva in cartongesso della scala, con l’estremità arrotondata alla base, Glen Park Project')
SERVICES = {'en': ['Drywall installation', 'Architectural finishing'], 'pt': ['Instalação de drywall', 'Acabamentos arquitetônicos'],
            'es': ['Instalación de drywall', 'Acabados arquitectónicos'], 'fr': ['Pose de gypse', 'Finition architecturale'],
            'it': ['Posa di cartongesso', 'Finiture architettoniche']}
# media.py ids used on the Architectural Finishing and Builders pages (one photo per place; the cover 0403 stays in Selected Projects)
MEDIA = {'glen-stair-guard': 'G12_IMG_0404', 'glen-stair-side': 'G12_IMG_0405', 'glen-stair-long': 'G12_IMG_0406'}
# Page text (English source -> pt, es, fr, it); used by service_pages.py / builders_page.py
TEXT = {
 'Featured project': ('Projeto em destaque', 'Proyecto destacado', 'Projet vedette', 'Progetto in evidenza'),
 'Glen Park Project: <0>a staircase in curves.</0>': ('Glen Park Project: <0>uma escada em curvas.</0>', 'Glen Park Project: <0>una escalera en curvas.</0>', 'Glen Park Project : <0>un escalier tout en courbes.</0>', 'Glen Park Project: <0>una scala fatta di curve.</0>'),
 'A custom staircase where the drywall carries the architecture: curved guard walls, rounded ends and a raked soffit that turns into the wall in one continuous line.':
   ('Uma escada sob medida em que o drywall define a arquitetura: paredes-guarda curvas, extremidades arredondadas e um forro inclinado que se une à parede em uma linha contínua.',
    'Una escalera a medida en la que el drywall define la arquitectura: muros de protección curvos, extremos redondeados y un plafón inclinado que se une al muro en una línea continua.',
    'Un escalier sur mesure où le gypse porte l’architecture : murs-garde-corps courbes, extrémités arrondies et soffite incliné qui rejoint le mur en une ligne continue.',
    'Una scala su misura in cui il cartongesso definisce l’architettura: parapetti curvi, estremità arrotondate e un intradosso inclinato che si unisce alla parete in una linea continua.'),
 'Our architectural drywall work on this project is complete. Other construction is still under way.':
   ('Nosso trabalho de drywall arquitetônico neste projeto está concluído. Outras etapas da obra ainda estão em andamento.',
    'Nuestro trabajo de drywall arquitectónico en este proyecto está terminado. Otras etapas de la obra siguen en curso.',
    'Nos travaux de gypse architectural sur ce projet sont terminés. D’autres travaux se poursuivent sur le chantier.',
    'Il nostro lavoro di cartongesso architettonico in questo progetto è concluso. Altre lavorazioni del cantiere sono ancora in corso.'),
 'Curved drywall guard walls': ('Paredes-guarda curvas em drywall', 'Muros de protección curvos en drywall', 'Murs-garde-corps courbes en gypse', 'Parapetti curvi in cartongesso'),
 'Rounded ends and transitions': ('Extremidades e transições arredondadas', 'Extremos y transiciones redondeados', 'Extrémités et transitions arrondies', 'Estremità e transizioni arrotondate'),
 'Raked soffit with a curved return': ('Forro inclinado com retorno curvo', 'Plafón inclinado con retorno curvo', 'Soffite incliné avec retour courbe', 'Intradosso inclinato con risvolto curvo'),
 '<0>View the Glen Park Project gallery</0>': ('<0>Ver a galeria do Glen Park Project</0>', '<0>Ver la galería de Glen Park Project</0>', '<0>Voir la galerie de Glen Park Project</0>', '<0>Vedi la galleria di Glen Park Project</0>'),
 'Glen Park Project — curved stair walls with rounded ends.': ('Glen Park Project — paredes curvas da escada com extremidades arredondadas.', 'Glen Park Project — muros curvos de la escalera con extremos redondeados.', 'Glen Park Project — murs d’escalier courbes aux extrémités arrondies.', 'Glen Park Project — pareti curve della scala con estremità arrotondate.'),
}

def images():
    dims = json.load(open(os.path.join(HERE, 'content', 'media_dims.json')))
    for n, key in enumerate(ORDER, 1):
        pid = 'pj-%s-%02d' % (PID, n); im = Image.open(full(key)).convert('RGB'); W, H = im.size; dims[pid] = (W, H)
        for w in (640, 960, 1280):
            r = im.resize((w, round(H * w / W)), Image.LANCZOS)
            r.save(f'{OUT}/{pid}-{w}.jpg', quality=78, optimize=True, progressive=True)
            if w == 1280: r.save(f'{OUT}/{pid}-{w}.avif', quality=52)
    for mid, key in MEDIA.items():
        im = Image.open(full(key)).convert('RGB'); W, H = im.size; dims[mid] = (W, H)
        for w in ((640, 960, 1280, 1920) if W > H else (640, 960, 1280)):
            r = im.resize((w, round(H * w / W)), Image.LANCZOS)
            r.save(f'{OUT}/{mid}-{w}.jpg', quality=78, optimize=True, progressive=True)
            r.save(f'{OUT}/{mid}-{w}.avif', quality=52)
    im = Image.open(full(ORDER[0])).convert('RGB'); W, H = im.size
    h = int(W * 1.25); t = int(min(max(0.5 * H - h / 2, 0), H - h)); c = im.crop((0, t, W, t + h))
    for w, suf in ((1000, ''), (600, '-600')):
        c.resize((w, int(w * 1.25)), Image.LANCZOS).save(f'{REPO}/pf2-{PID}{suf}.jpg', quality=80, optimize=True, progressive=True)
    json.dump(dims, open(os.path.join(HERE, 'content', 'media_dims.json'), 'w'), indent=0)

def project():
    f = os.path.join(HERE, 'content', 'projects.json'); d = json.load(open(f))
    d['projects'] = [p for p in d['projects'] if p['id'] != PID]
    entry = {'id': PID, 'name': NAME, 'published': True,
             'location': {'street': None, 'neighbourhood': None, 'city': None, 'city_verified': False},
             'project_type': None, 'client_type': None, 'builder': None, 'year': None,
             'services_performed': SERVICES['en'], 'services_i18n': SERVICES,
             'documented_work': ['architectural', 'drywall-finishing'],
             'summary': dict(zip(L, SUMMARY)),
             'cover': {'file': 'pf2-%s.jpg' % PID, 'file_small': 'pf2-%s-600.jpg' % PID, 'src': ORDER[0], 'alt': dict(zip(L, COVER_ALT))},
             'photos': [{'file': 'm/pj-%s-%02d-1280.jpg' % (PID, n), 'src': k, 'caption': dict(zip(L, CAPS[k]))} for n, k in enumerate(ORDER, 1)],
             'notes': 'Owner photos 9 Dec 2026 (folder 12 - Glen Park Project). Owner confirmed name, client permission, and that the architectural drywall work shown is complete while other construction continues. No city provided.'}
    d['projects'].insert(1, entry)  # second in Selected Projects
    json.dump(d, open(f, 'w'), ensure_ascii=False, indent=1)

def tm():
    e = lambda s: html.escape(s, quote=True)
    for i, l in enumerate(('pt', 'es', 'fr', 'it')):
        f = os.path.join(HERE, 'tm_%s.json' % l); t = json.load(open(f)); S, A = t['segments'], t['attrs']
        j = i + 1
        for k, c in CAPS.items():
            S[e(c[0])] = e(c[j]); A[c[0]] = c[j]
        S[e(SUMMARY[0])] = e(SUMMARY[j]); A[COVER_ALT[0]] = COVER_ALT[j]
        S[e(', '.join(SERVICES['en']))] = e(', '.join(SERVICES[l]))
        S[e(NAME)] = e(NAME); S[e(NAME).upper()] = e(NAME).upper()
        og = A['Open the Mississauga Heights gallery, 13 photos']
        A['Open the %s gallery, %d photos' % (NAME, len(ORDER))] = og.replace('Mississauga Heights', NAME).replace('13', str(len(ORDER)))
        A[NAME] = NAME
        for en, tr in TEXT.items():
            S[e(en) if '<0>' not in en else en] = (e(tr[i]) if '<0>' not in tr[i] else tr[i]); A[en] = tr[i]
        json.dump(t, open(f, 'w'), ensure_ascii=False, indent=1)

if __name__ == '__main__':
    if '--no-img' not in sys.argv: images()
    project(); tm(); print('Glen Park added')
