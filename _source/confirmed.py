"""Owner-confirmed project information (2026-12-02): city, scope, client publication permission.
Texts: (en, pt, es, fr, it). Scope is per project; it does not confirm who executed individual elements
(domes, panel mouldings) — descriptions say what the photographs show, not who built each feature."""
SVC = {
 'insulation': ('Insulation', 'Isolamento', 'Aislamiento', 'Isolation', 'Isolamento'),
 'spray-foam': ('Spray foam insulation', 'Isolamento com espuma projetada', 'Aislamiento con espuma en aerosol', 'Isolation à la mousse giclée', 'Isolamento a schiuma spruzzata'),
 'framing': ('Framing', 'Estrutura', 'Estructura', 'Ossature', 'Struttura'),
 'steel-framing': ('Steel stud framing', 'Estrutura em perfis de aço', 'Estructura de perfiles de acero', 'Ossature à montants d’acier', 'Struttura a montanti in acciaio'),
 'drywall': ('Drywall installation', 'Instalação de drywall', 'Instalación de drywall', 'Pose de gypse', 'Posa del cartongesso'),
 'finishing': ('Taping and Level 4 & Level 5 finishing', 'Fitas e acabamento Nível 4 e Nível 5', 'Encintado y acabado Nivel 4 y Nivel 5', 'Bandes et finition de niveaux 4 et 5', 'Nastratura e finitura di Livello 4 e Livello 5'),
 'renovation': ('Renovation', 'Reforma', 'Renovación', 'Rénovation', 'Ristrutturazione'),
}
P = {
 'mississauga-heights': dict(city='Mississauga', svc=['insulation', 'framing', 'drywall', 'finishing'], work=['framing', 'insulation', 'architectural', 'drywall-finishing'],
  summary=('A Mississauga residence defined by its ceilings. Our scope ran from insulation and framing through drywall and Level 4 and Level 5 finishing; the photographs follow the ceilings from structure to finish: layered rings, oval, sunburst and quatrefoil coffers, and a rotunda beneath a stained-glass oculus.',
           'Uma residência em Mississauga definida pelos seus tetos. Nosso escopo foi do isolamento e da estrutura ao drywall e ao acabamento Nível 4 e Nível 5; as fotos acompanham os tetos da estrutura ao acabamento: anéis em camadas, caixotões ovais, em sol e em quadrifólio, e uma rotunda sob um óculo em vitral.',
           'Una residencia en Mississauga definida por sus techos. Nuestro alcance fue del aislamiento y la estructura al drywall y al acabado Nivel 4 y Nivel 5; las fotos siguen los techos de la estructura al acabado: anillos en capas, casetones ovalados, en sol y en cuadrifolio, y una rotonda bajo un óculo de vitral.',
           'Une résidence de Mississauga définie par ses plafonds. Notre mandat allait de l’isolation et de l’ossature à la pose de gypse et à la finition de niveaux 4 et 5 ; les photos suivent les plafonds de la structure à la finition : anneaux étagés, caissons ovales, en soleil et en quadrilobe, et une rotonde sous un oculus en vitrail.',
           'Una residenza a Mississauga definita dai suoi soffitti. Il nostro intervento è andato dall’isolamento e dalla struttura alla posa del cartongesso e alla finitura di Livello 4 e Livello 5; le foto seguono i soffitti dalla struttura alla finitura: anelli a livelli, cassettoni ovali, a raggiera e a quadrifoglio, e una rotonda sotto un oculo in vetro colorato.')),
 'kingsway-crescent': dict(city='Etobicoke', svc=['spray-foam', 'drywall', 'finishing'], work=['insulation', 'drywall-finishing'],
  summary=('An Etobicoke home taken from spray foam insulation to Level 4 and Level 5 finishing: board lifted in by boom, hung and taped on stilts, with rooms sealed and floors protected through every finishing stage.',
           'Uma casa em Etobicoke, do isolamento com espuma projetada ao acabamento Nível 4 e Nível 5: placas içadas por guindaste, instaladas e fitadas sobre pernas de pau, com os cômodos vedados e os pisos protegidos em todas as etapas de acabamento.',
           'Una casa en Etobicoke, del aislamiento con espuma en aerosol al acabado Nivel 4 y Nivel 5: placas izadas con grúa, colocadas y encintadas sobre zancos, con las habitaciones selladas y los suelos protegidos en cada etapa de acabado.',
           'Une maison d’Etobicoke, de l’isolation à la mousse giclée à la finition de niveaux 4 et 5 : panneaux montés à la flèche, posés et tirés sur échasses, pièces isolées et planchers protégés à chaque étape de finition.',
           'Una casa a Etobicoke, dall’isolamento a schiuma spruzzata alla finitura di Livello 4 e Livello 5: lastre sollevate con la gru, posate e nastrate sui trampoli, con stanze sigillate e pavimenti protetti in ogni fase di finitura.')),
 'elderwood': dict(city='Toronto', svc=['insulation', 'drywall', 'finishing'], work=['insulation', 'drywall-finishing'],
  summary=('A Toronto home where insulation, drywall and Level 4 and Level 5 finishing meet clean modern geometry: a round ceiling and an arched window wall, taped and coated to a crisp, smooth line.',
           'Uma casa em Toronto onde isolamento, drywall e acabamento Nível 4 e Nível 5 encontram uma geometria moderna e limpa: um teto redondo e uma parede de janela em arco, com fitas e massa até uma linha lisa e precisa.',
           'Una casa en Toronto donde el aislamiento, el drywall y el acabado Nivel 4 y Nivel 5 se encuentran con una geometría moderna y limpia: un techo redondo y un muro de ventana en arco, encintados y emplastecidos hasta una línea lisa y precisa.',
           'Une maison de Toronto où l’isolation, le gypse et la finition de niveaux 4 et 5 rencontrent une géométrie moderne et épurée : un plafond rond et un mur de fenêtre en arche, tirés et enduits jusqu’à une ligne nette et lisse.',
           'Una casa a Toronto dove isolamento, cartongesso e finitura di Livello 4 e Livello 5 incontrano una geometria moderna e pulita: un soffitto tondo e una parete finestrata ad arco, nastrati e stuccati fino a una linea liscia e precisa.')),
 'country-heights': dict(city='Richmond Hill', svc=['spray-foam', 'steel-framing'], work=['insulation', 'framing'],
  summary=('Spray foam insulation and light-gauge steel stud framing across a large glazed building in Richmond Hill: partition walls, ceiling grids and a two-storey glass atrium, from the first winter delivery.',
           'Isolamento com espuma projetada e estrutura em perfis de aço leve em um grande edifício envidraçado em Richmond Hill: paredes divisórias, grades de teto e um átrio de vidro de dois andares, desde a primeira entrega no inverno.',
           'Aislamiento con espuma en aerosol y estructura de perfiles de acero ligero en un gran edificio acristalado en Richmond Hill: tabiques, rejillas de techo y un atrio de vidrio de dos plantas, desde la primera entrega en invierno.',
           'Isolation à la mousse giclée et ossature à montants d’acier léger dans un grand bâtiment vitré de Richmond Hill : cloisons, grilles de plafond et un atrium vitré sur deux étages, dès la première livraison d’hiver.',
           'Isolamento a schiuma spruzzata e struttura a montanti in acciaio leggero in un grande edificio vetrato a Richmond Hill: pareti divisorie, griglie a soffitto e un atrio in vetro su due piani, dalla prima consegna d’inverno.')),
 'ellis-park': dict(city='Toronto', svc=['insulation', 'framing', 'drywall', 'finishing'], work=['framing', 'insulation', 'drywall-finishing'],
  summary=('A contemporary Toronto home with tall glazing and a lantern skylight. Our scope covered insulation, framing, drywall and Level 4 and Level 5 finishing, with board set plumb by hand and double-height walls finished from scaffold.',
           'Uma casa contemporânea em Toronto, com grandes vidraças e claraboia lanterna. Nosso escopo incluiu isolamento, estrutura, drywall e acabamento Nível 4 e Nível 5, com placas aprumadas à mão e paredes de pé-direito duplo acabadas a partir do andaime.',
           'Una casa contemporánea en Toronto, con grandes acristalamientos y una claraboya linterna. Nuestro alcance incluyó aislamiento, estructura, drywall y acabado Nivel 4 y Nivel 5, con placas aplomadas a mano y muros de doble altura terminados desde el andamio.',
           'Une maison contemporaine de Toronto, aux grandes baies et au lanterneau. Notre mandat comprenait l’isolation, l’ossature, la pose de gypse et la finition de niveaux 4 et 5, avec des panneaux posés d’aplomb à la main et des murs double hauteur finis depuis l’échafaudage.',
           'Una casa contemporanea a Toronto, con grandi vetrate e un lucernario a lanterna. Il nostro intervento ha compreso isolamento, struttura, cartongesso e finitura di Livello 4 e Livello 5, con lastre posate a piombo a mano e pareti a doppia altezza rifinite dal ponteggio.')),
 'sorauren': dict(city='Toronto', svc=['renovation', 'insulation', 'drywall', 'finishing'], work=['renovation', 'insulation', 'drywall-finishing'],
  summary=('An attic renovation in Toronto, where our part of the project covered insulation, drywall and Level 4 and Level 5 finishing: batts between the rafters, board beneath the skylights, finishing on stilts, and floors protected for the trades that followed.',
           'Uma reforma de sótão em Toronto, na qual a nossa parte do projeto incluiu isolamento, drywall e acabamento Nível 4 e Nível 5: mantas entre as tesouras, placas sob as claraboias, acabamento sobre pernas de pau e pisos protegidos para os ofícios seguintes.',
           'Una renovación de ático en Toronto, en la que nuestra parte del proyecto incluyó aislamiento, drywall y acabado Nivel 4 y Nivel 5: mantas entre las vigas, placas bajo las claraboyas, acabado sobre zancos y suelos protegidos para los oficios siguientes.',
           'Une rénovation de grenier à Toronto, où notre part du projet comprenait l’isolation, la pose de gypse et la finition de niveaux 4 et 5 : matelas entre les chevrons, panneaux sous les lanterneaux, finition sur échasses et planchers protégés pour les corps de métier suivants.',
           'Una ristrutturazione del sottotetto a Toronto, in cui la nostra parte del progetto ha compreso isolamento, cartongesso e finitura di Livello 4 e Livello 5: pannelli tra le travi, lastre sotto i lucernari, finitura sui trampoli e pavimenti protetti per le lavorazioni successive.')),
}
NOTE = ' CONFIRMED BY OWNER 2026-12-02: city, scope of work and client publication permission. Scope does not confirm who executed individual architectural elements (domes, panel mouldings). Crew consent and same-room confirmation of stage photos remain open.'

def apply(d):
    L = ('en', 'pt', 'es', 'fr', 'it')
    for p in d['projects']:
        c = P.get(p['id'])
        if not c: continue
        p['location'] = {'street': p['name'], 'neighbourhood': None, 'city': c['city'] + ', Ontario', 'city_verified': True}
        p['services_performed'] = [SVC[s][0] for s in c['svc']]
        p['services_i18n'] = {l: [SVC[s][i] for s in c['svc']] for i, l in enumerate(L)}
        p['documented_work'] = c['work']; p['summary'] = dict(zip(L, c['summary']))
        p['client_permission'] = 'approved (owner, 2026-12-02)'
        for l in L:
            if not p['cover']['alt'][l].endswith(c['city']): p['cover']['alt'][l] += ', ' + c['city']
        p['notes'] = p['notes'].split(' CONFIRMED BY OWNER')[0].replace(' PENDING OWNER CONFIRMATION before launch (Task 014 final).', '') + NOTE
    for cat in d['categories']:
        if cat['key'] == 'framing': cat['en'], cat['pt'] = 'Framing', 'Estrutura'
    return d
