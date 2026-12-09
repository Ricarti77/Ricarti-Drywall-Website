"""Owner final approval 2026-12-08: public location (no street address), legal name, Waterloo Region / Simcoe County,
before/after captions reworded as independent photos."""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
T = {
 'Toronto, Ontario, Canada<0/><1>(647) 482-1139</1><2/><3>cris@ricartidrywall.ca</3>': (
  'Toronto, Ontário, Canadá<0/><1>(647) 482-1139</1><2/><3>cris@ricartidrywall.ca</3>',
  'Toronto, Ontario, Canadá<0/><1>(647) 482-1139</1><2/><3>cris@ricartidrywall.ca</3>',
  'Toronto (Ontario) Canada<0/><1>647 482-1139</1><2/><3>cris@ricartidrywall.ca</3>',
  'Toronto, Ontario, Canada<0/><1>(647) 482-1139</1><2/><3>cris@ricartidrywall.ca</3>'),
 'Waterloo Region': ('Região de Waterloo', 'Región de Waterloo', 'Région de Waterloo', 'Regione di Waterloo'),
 'Simcoe County': ('Condado de Simcoe', 'Condado de Simcoe', 'Comté de Simcoe', 'Contea di Simcoe'),
 'Ricarti Drywall works across the whole Greater Toronto Area, plus Hamilton, Waterloo Region, Simcoe County and the Muskoka region, for homeowners and for builders. We are based in Toronto, Ontario.': (
  'A Ricarti Drywall atende toda a Grande Toronto (GTA), além de Hamilton, a região de Waterloo, o condado de Simcoe e a região de Muskoka, tanto proprietários quanto construtoras. Estamos sediados em Toronto, Ontário.',
  'Ricarti Drywall trabaja en todo el Gran Toronto (GTA), además de Hamilton, la región de Waterloo, el condado de Simcoe y la región de Muskoka, para propietarios y constructoras. Tenemos nuestra sede en Toronto, Ontario.',
  'Ricarti Drywall travaille dans toute la région du Grand Toronto, ainsi qu’à Hamilton, dans la région de Waterloo, dans le comté de Simcoe et dans la région de Muskoka, pour les propriétaires comme pour les constructeurs. Nous sommes établis à Toronto, en Ontario.',
  'Ricarti Drywall lavora in tutta la Greater Toronto Area, oltre che a Hamilton, nella regione di Waterloo, nella contea di Simcoe e nella regione di Muskoka, per proprietari e imprese edili. Abbiamo sede a Toronto, in Ontario.'),
 'Serving Barrie, Innisfil, Bradford, Orillia and Collingwood with drywall, insulation, framing and architectural finishing for custom homes, cottages, renovations and new construction.': (
  'Atendemos Barrie, Innisfil, Bradford, Orillia e Collingwood com drywall, isolamento, estrutura e acabamentos arquitetônicos para casas sob medida, chalés, reformas e construções novas.',
  'Atendemos Barrie, Innisfil, Bradford, Orillia y Collingwood con drywall, aislamiento, estructura y acabados arquitectónicos para casas a medida, cabañas, renovaciones y obra nueva.',
  'Nous desservons Barrie, Innisfil, Bradford, Orillia et Collingwood : pose de gypse, isolation, ossature et finition architecturale pour maisons sur mesure, chalets, rénovations et constructions neuves.',
  'Serviamo Barrie, Innisfil, Bradford, Orillia e Collingwood con cartongesso, isolamento, orditure e finiture architettoniche per case su misura, cottage, ristrutturazioni e nuove costruzioni.'),
 '17252790 Canada Inc, operating as Ricarti Drywall, is a family-owned drywall, insulation, steel framing and architectural finishing company based in Toronto, Ontario, Canada.': (
  'A 17252790 Canada Inc, que opera como Ricarti Drywall, é uma empresa familiar de drywall, isolamento, estrutura em aço e acabamentos arquitetônicos sediada em Toronto, Ontário, Canadá.',
  '17252790 Canada Inc, que opera como Ricarti Drywall, es una empresa familiar de drywall, aislamiento, estructura de acero y acabados arquitectónicos con sede en Toronto, Ontario, Canadá.',
  '17252790 Canada Inc, exerçant ses activités sous le nom de Ricarti Drywall, est une entreprise familiale de pose de gypse, d’isolation, d’ossature d’acier et de finition architecturale établie à Toronto, en Ontario, au Canada.',
  '17252790 Canada Inc, che opera come Ricarti Drywall, è un’azienda familiare di cartongesso, isolamento, orditure in acciaio e finiture architettoniche con sede a Toronto, Ontario, Canada.'),
 '17252790 Canada Inc, operating as Ricarti Drywall<0/>Toronto, Ontario, Canada<1/><2>cris@ricartidrywall.ca</2> · (647) 482-1139': (
  '17252790 Canada Inc, que opera como Ricarti Drywall<0/>Toronto, Ontário, Canadá<1/><2>cris@ricartidrywall.ca</2> · (647) 482-1139',
  '17252790 Canada Inc, que opera como Ricarti Drywall<0/>Toronto, Ontario, Canadá<1/><2>cris@ricartidrywall.ca</2> · (647) 482-1139',
  '17252790 Canada Inc, exerçant sous le nom de Ricarti Drywall<0/>Toronto (Ontario) Canada<1/><2>cris@ricartidrywall.ca</2> · 647 482-1139',
  '17252790 Canada Inc, che opera come Ricarti Drywall<0/>Toronto, Ontario, Canada<1/><2>cris@ricartidrywall.ca</2> · (647) 482-1139'),
 'Elderwood — an arched window wall in framing.': ('Elderwood — uma parede com janela em arco, na fase de estrutura.', 'Elderwood — una pared con ventana en arco, en fase de estructura.', 'Elderwood — un mur à fenêtre cintrée, à l’étape de l’ossature.', 'Elderwood — una parete con finestra ad arco, in fase di orditura.'),
 'Elderwood — an arch formed, boarded and taped.': ('Elderwood — um arco formado, revestido e com fita aplicada.', 'Elderwood — un arco formado, forrado y encintado.', 'Elderwood — une arche formée, posée et jointée.', 'Elderwood — un arco formato, rivestito e stuccato.'),
 'Arched window wall boarded and taped, Elderwood': ('Parede com janela em arco revestida e com fita, Elderwood', 'Pared con ventana en arco forrada y encintada, Elderwood', 'Mur à fenêtre cintrée posé et jointé, Elderwood', 'Parete con finestra ad arco rivestita e stuccata, Elderwood'),
}
def run():
    for i, l in enumerate(('pt', 'es', 'fr', 'it')):
        f = os.path.join(HERE, 'tm_%s.json' % l); t = json.load(open(f))
        for en, tr in T.items():
            t['segments'][en] = tr[i]
            if '<0' not in en: t['attrs'][en] = tr[i]
        json.dump(t, open(f, 'w'), ensure_ascii=False, indent=1)
if __name__ == '__main__':
    run(); print(len(T))
