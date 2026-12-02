"""Task 014: add translations for media captions/alt text and new section text to the translation memories.
Each caption is used both as visible caption (segment) and as alt text (attribute)."""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))

T = {
 'Skylight shaft boarded from scaffold, ready for taping.': ('Poço de claraboia revestido a partir do andaime, pronto para a fita.', 'Pozo de tragaluz forrado desde el andamio, listo para encintar.', 'Puits de puits de lumière posé depuis l’échafaudage, prêt pour le tirage de joints.', 'Pozzo del lucernario rivestito dal ponteggio, pronto per la stuccatura.'),
 'Barrel-vaulted dormer in moisture-resistant board.': ('Água-furtada em abóbada de berço com placa resistente à umidade.', 'Buhardilla en bóveda de cañón con placa resistente a la humedad.', 'Lucarne en voûte en berceau, en gypse résistant à l’humidité.', 'Abbaino a volta a botte in lastra resistente all’umidità.'),
 'Tile-backer board in a shower, before tile.': ('Placa de base para revestimento num chuveiro, antes do azulejo.', 'Placa base para azulejo en una ducha, antes de alicatar.', 'Panneau d’appui pour carrelage dans une douche, avant la pose.', 'Pannello di supporto per piastrelle in una doccia, prima della posa.'),
 'Installing a curved ceiling detail.': ('Instalação de um detalhe curvo no teto.', 'Instalación de un detalle curvo en el techo.', 'Pose d’un détail cintré au plafond.', 'Posa di un dettaglio curvo a soffitto.'),
 'Long vaulted ceiling with skylights, boarded.': ('Longo teto abobadado com claraboias, já revestido.', 'Largo techo abovedado con tragaluces, ya forrado.', 'Long plafond voûté avec puits de lumière, posé.', 'Lungo soffitto a volta con lucernari, rivestito.'),
 'Spray-foamed walls along a full basement run.': ('Paredes com espuma projetada ao longo de todo o porão.', 'Paredes con espuma proyectada a lo largo de todo el sótano.', 'Murs isolés à la mousse giclée sur toute la longueur du sous-sol.', 'Pareti con schiuma spruzzata lungo tutto il seminterrato.'),
 'Spray foam between studs, below open joists.': ('Espuma projetada entre montantes, sob vigas aparentes.', 'Espuma proyectada entre montantes, bajo viguetas a la vista.', 'Mousse giclée entre les montants, sous des solives apparentes.', 'Schiuma spruzzata tra i montanti, sotto travetti a vista.'),
 'A foamed room, sealed and ready for board.': ('Um cômodo com espuma, vedado e pronto para as placas.', 'Una habitación con espuma, sellada y lista para las placas.', 'Une pièce isolée à la mousse, étanche et prête pour le gypse.', 'Un locale isolato con schiuma, sigillato e pronto per le lastre.'),
 'Foamed walls under a steel ceiling grid.': ('Paredes com espuma sob uma grelha de teto em aço.', 'Paredes con espuma bajo una retícula de techo de acero.', 'Murs isolés à la mousse sous une grille de plafond en acier.', 'Pareti con schiuma sotto una griglia del soffitto in acciaio.'),
 'Vaulted ceiling with three skylights, finished smooth.': ('Teto abobadado com três claraboias, com acabamento liso.', 'Techo abovedado con tres tragaluces, con acabado liso.', 'Plafond voûté avec trois puits de lumière, fini lisse.', 'Soffitto a volta con tre lucernari, finitura liscia.'),
 'Finisher on stilts applying a skim coat.': ('Acabador sobre pernas de pau aplicando uma demão de massa.', 'Acabador sobre zancos aplicando una capa de enlucido.', 'Finisseur sur échasses appliquant un enduit pleine surface.', 'Finitore sui trampoli che applica una rasatura.'),
 'Pole sanding between coats.': ('Lixamento com haste entre as demãos.', 'Lijado con pértiga entre capas.', 'Ponçage à la perche entre les couches.', 'Carteggiatura con asta tra una mano e l’altra.'),
 'Skylight vault with crisp, finished planes.': ('Abóbada de claraboia com planos nítidos e acabados.', 'Bóveda de tragaluz con planos nítidos y acabados.', 'Voûte de puits de lumière aux plans nets et finis.', 'Volta del lucernario con piani netti e rifiniti.'),
 'Tray ceiling, smooth and ready for paint.': ('Teto rebaixado em degrau, liso e pronto para pintura.', 'Techo artesonado escalonado, liso y listo para pintar.', 'Plafond à caisson, lisse et prêt à peindre.', 'Soffitto a vassoio, liscio e pronto per la pittura.'),
 'Domed rotunda with a stained-glass oculus.': ('Rotunda com cúpula e óculo em vitral.', 'Rotonda con cúpula y óculo de vitral.', 'Rotonde à coupole avec oculus en vitrail.', 'Rotonda con cupola e oculo in vetro colorato.'),
 'Groin-vault ceiling meeting arched windows.': ('Teto em abóbada de aresta encontrando janelas em arco.', 'Techo de bóveda de arista que se une a ventanas en arco.', 'Plafond en voûte d’arêtes rejoignant des fenêtres cintrées.', 'Soffitto a crociera che incontra finestre ad arco.'),
 'Sunburst ceiling medallion, taped.': ('Medalhão de teto em raios de sol, com fita aplicada.', 'Medallón de techo en forma de sol, encintado.', 'Médaillon de plafond en soleil, joints tirés.', 'Rosone a raggiera sul soffitto, stuccato.'),
 'Curved wall following a staircase.': ('Parede curva acompanhando uma escada.', 'Pared curva que sigue una escalera.', 'Mur courbe suivant un escalier.', 'Parete curva che segue una scala.'),
 'Checking a curved detail with a tape measure.': ('Conferindo um detalhe curvo com uma trena.', 'Comprobando un detalle curvo con una cinta métrica.', 'Vérification d’un détail courbe au ruban à mesurer.', 'Verifica di un dettaglio curvo con il metro.'),
 'Crew installing sound-control board on a wall.': ('Equipe instalando placa de controle acústico numa parede.', 'Equipo instalando placa de control acústico en una pared.', 'Équipe posant un panneau acoustique sur un mur.', 'Squadra che posa un pannello fonoassorbente su una parete.'),
 'A full wall of sound-control board, before drywall.': ('Uma parede inteira com placa de controle acústico, antes do drywall.', 'Una pared completa con placa de control acústico, antes del panel de yeso.', 'Un mur complet de panneaux acoustiques, avant le gypse.', 'Un’intera parete di pannelli fonoassorbenti, prima del cartongesso.'),
 'Sound-control board along the lower wall of a long room.': ('Placa de controle acústico na parte inferior da parede de um cômodo comprido.', 'Placa de control acústico en la parte baja de la pared de una sala alargada.', 'Panneau acoustique au bas du mur d’une longue pièce.', 'Pannello fonoassorbente nella parte bassa della parete di una stanza lunga.'),
 'Steel stud framing at sunrise, behind a glass facade.': ('Estrutura de montantes de aço ao nascer do sol, atrás de uma fachada de vidro.', 'Estructura de montantes de acero al amanecer, tras una fachada de vidrio.', 'Ossature en montants d’acier au lever du soleil, derrière une façade vitrée.', 'Struttura a montanti in acciaio all’alba, dietro una facciata in vetro.'),
 'A steel-framed room, plumb and square.': ('Um cômodo estruturado em aço, no prumo e no esquadro.', 'Una habitación con estructura de acero, a plomo y a escuadra.', 'Une pièce à ossature d’acier, d’aplomb et d’équerre.', 'Un locale con struttura in acciaio, a piombo e in squadra.'),
 'Steel ceiling grid, with studs staged on site.': ('Grelha de teto em aço, com montantes organizados na obra.', 'Retícula de techo de acero, con montantes acopiados en obra.', 'Grille de plafond en acier, montants entreposés sur le chantier.', 'Griglia del soffitto in acciaio, con montanti pronti in cantiere.'),
 'Laying steel track, hard hat on.': ('Assentando guias de aço, com capacete.', 'Colocando canales de acero, con casco.', 'Pose de rails d’acier, casque sur la tête.', 'Posa delle guide in acciaio, con il casco.'),
 'Basement walls and ceiling grid in steel.': ('Paredes do porão e grelha de teto em aço.', 'Paredes del sótano y retícula de techo de acero.', 'Murs du sous-sol et grille de plafond en acier.', 'Pareti del seminterrato e griglia del soffitto in acciaio.'),
 'Open floor with a steel ceiling grid and materials staged.': ('Piso aberto com grelha de teto em aço e materiais organizados.', 'Planta abierta con retícula de techo de acero y materiales acopiados.', 'Étage ouvert avec grille de plafond en acier et matériaux entreposés.', 'Piano libero con griglia del soffitto in acciaio e materiali pronti.'),
 'Board delivered by boom truck.': ('Placas entregues por caminhão com guindaste.', 'Placas entregadas con camión grúa.', 'Livraison de gypse par camion-grue.', 'Lastre consegnate con camion gru.'),
 'Large floor boarded, with floors protected.': ('Grande pavimento revestido, com o piso protegido.', 'Gran planta forrada, con los suelos protegidos.', 'Grand étage posé, planchers protégés.', 'Ampio piano rivestito, con i pavimenti protetti.'),
 'Long tray ceiling at the finishing stage.': ('Longo teto rebaixado em degrau, na fase de acabamento.', 'Largo techo escalonado en la fase de acabado.', 'Long plafond à caisson à l’étape de la finition.', 'Lungo soffitto a vassoio in fase di finitura.'),
 'Ceilings boarded in a commercial interior.': ('Tetos revestidos num interior comercial.', 'Techos forrados en un interior comercial.', 'Plafonds posés dans un intérieur commercial.', 'Soffitti rivestiti in un interno commerciale.'),
 'Vaulted bedroom in morning light.': ('Quarto com teto abobadado na luz da manhã.', 'Dormitorio abovedado con luz de la mañana.', 'Chambre voûtée dans la lumière du matin.', 'Camera con soffitto a volta nella luce del mattino.'),
 'Finished hallway, floors still protected.': ('Corredor acabado, com o piso ainda protegido.', 'Pasillo terminado, con los suelos aún protegidos.', 'Corridor fini, planchers encore protégés.', 'Corridoio finito, pavimenti ancora protetti.'),
 'Room sealed with floor protection.': ('Cômodo vedado, com proteção no piso.', 'Habitación sellada, con protección en el suelo.', 'Pièce isolée avec protection des planchers.', 'Stanza sigillata, con protezione del pavimento.'),
 'Lit arched niches, built in drywall.': ('Nichos em arco iluminados, feitos em drywall.', 'Hornacinas en arco iluminadas, hechas en panel de yeso.', 'Niches cintrées éclairées, réalisées en gypse.', 'Nicchie ad arco illuminate, realizzate in cartongesso.'),
 'Smooth walls, ready for paint.': ('Paredes lisas, prontas para pintura.', 'Paredes lisas, listas para pintar.', 'Murs lisses, prêts à peindre.', 'Pareti lisce, pronte per la pittura.'),
 'Two finishers on stilts, taping a ceiling.': ('Dois acabadores sobre pernas de pau aplicando fita num teto.', 'Dos acabadores sobre zancos encintando un techo.', 'Deux finisseurs sur échasses posent les bandes d’un plafond.', 'Due finitori sui trampoli stuccano un soffitto.'),
 'Cutting board to size for a precise return.': ('Cortando a placa na medida para um retorno preciso.', 'Cortando la placa a medida para un retorno preciso.', 'Coupe du gypse sur mesure pour un retour précis.', 'Taglio della lastra su misura per un risvolto preciso.'),
 'Working at height, with the room sealed in plastic.': ('Trabalho em altura, com o cômodo vedado em plástico.', 'Trabajo en altura, con la habitación sellada con plástico.', 'Travail en hauteur, pièce isolée sous polyéthylène.', 'Lavoro in quota, con la stanza sigillata nella plastica.'),
 'Finisher on stilts at a door opening.': ('Acabador sobre pernas de pau junto a um vão de porta.', 'Acabador sobre zancos junto a un hueco de puerta.', 'Finisseur sur échasses près d’une ouverture de porte.', 'Finitore sui trampoli presso un vano porta.'),
 'Scaffold rising to the rotunda dome.': ('Andaime subindo até a cúpula da rotunda.', 'Andamio que sube hasta la cúpula de la rotonda.', 'Échafaudage montant jusqu’à la coupole de la rotonde.', 'Ponteggio che sale fino alla cupola della rotonda.'),
 'Rotunda with a round stained-glass window.': ('Rotunda com janela redonda em vitral.', 'Rotonda con ventana redonda de vitral.', 'Rotonde avec fenêtre ronde en vitrail.', 'Rotonda con finestra tonda in vetro colorato.'),
 'Intersecting curved ceiling.': ('Teto com curvas entrelaçadas.', 'Techo de curvas entrelazadas.', 'Plafond à courbes entrelacées.', 'Soffitto a curve intrecciate.'),
 'Coffered ceiling and arched opening.': ('Teto em caixotões e abertura em arco.', 'Techo artesonado y abertura en arco.', 'Plafond à caissons et ouverture cintrée.', 'Soffitto a cassettoni e apertura ad arco.'),
 'Tiered oval ceiling above an arched window.': ('Teto oval escalonado sobre uma janela em arco.', 'Techo ovalado escalonado sobre una ventana en arco.', 'Plafond ovale à gradins au-dessus d’une fenêtre cintrée.', 'Soffitto ovale a gradoni sopra una finestra ad arco.'),
 'Stepped tray ceiling.': ('Teto rebaixado em degraus.', 'Techo escalonado.', 'Plafond à caisson en gradins.', 'Soffitto a vassoio a gradoni.'),
 'Coffered ceiling, taped.': ('Teto em caixotões, com fita aplicada.', 'Techo artesonado, encintado.', 'Plafond à caissons, joints tirés.', 'Soffitto a cassettoni, stuccato.'),
 'Round tiered ceiling.': ('Teto redondo escalonado.', 'Techo redondo escalonado.', 'Plafond rond à gradins.', 'Soffitto tondo a gradoni.'),
 'Quatrefoil ceiling detail.': ('Detalhe de teto em quadrifólio.', 'Detalle de techo en cuadrifolio.', 'Détail de plafond en quadrilobe.', 'Dettaglio del soffitto a quadrifoglio.'),
 'Intersecting ceiling beams, seen from below.': ('Vigas de teto entrelaçadas, vistas de baixo.', 'Vigas de techo entrelazadas, vistas desde abajo.', 'Poutres de plafond entrecroisées, vues d’en bas.', 'Travi del soffitto intrecciate, viste dal basso.'),
 'Hallway beneath a skylight vault.': ('Corredor sob uma abóbada com claraboia.', 'Pasillo bajo una bóveda con tragaluz.', 'Corridor sous une voûte à puits de lumière.', 'Corridoio sotto una volta con lucernario.'),
 'Skylight well, boarded.': ('Poço de claraboia revestido.', 'Pozo de tragaluz forrado.', 'Puits de lumière posé.', 'Pozzo del lucernario rivestito.'),
 'Skylight well with finished edges.': ('Poço de claraboia com arestas acabadas.', 'Pozo de tragaluz con aristas acabadas.', 'Puits de lumière aux arêtes finies.', 'Pozzo del lucernario con spigoli rifiniti.'),
 'Vaulted room with skylights.': ('Cômodo abobadado com claraboias.', 'Habitación abovedada con tragaluces.', 'Pièce voûtée avec puits de lumière.', 'Stanza a volta con lucernari.'),
 'Steel framing beside a two-storey glass wall.': ('Estrutura de aço junto a uma parede de vidro de dois andares.', 'Estructura de acero junto a un muro de vidrio de dos plantas.', 'Ossature d’acier près d’un mur vitré sur deux étages.', 'Struttura in acciaio accanto a una parete vetrata a doppia altezza.'),
 'Ceilings boarded under the steel grid.': ('Tetos revestidos sob a grelha de aço.', 'Techos forrados bajo la retícula de acero.', 'Plafonds posés sous la grille d’acier.', 'Soffitti rivestiti sotto la griglia in acciaio.'),
 'Long steel-stud corridor.': ('Longo corredor em montantes de aço.', 'Largo pasillo de montantes de acero.', 'Long corridor en montants d’acier.', 'Lungo corridoio a montanti in acciaio.'),
 # videos
 'Boarding a tall stair shaft.': ('Revestindo um vão de escada alto.', 'Forrando un hueco de escalera alto.', 'Pose du gypse dans une haute cage d’escalier.', 'Rivestimento di un alto vano scala.'),
 'Checking a finished wall under raking light.': ('Conferindo uma parede acabada sob luz rasante.', 'Revisando una pared terminada bajo luz rasante.', 'Vérification d’un mur fini sous lumière rasante.', 'Controllo di una parete finita in luce radente.'),
 'Crew finishing a domed ceiling from scaffold.': ('Equipe fazendo o acabamento de um teto em cúpula a partir do andaime.', 'Equipo acabando un techo abovedado desde el andamio.', 'Équipe effectuant la finition d’un plafond en coupole depuis l’échafaudage.', 'Squadra che rifinisce un soffitto a cupola dal ponteggio.'),
 'Taping a ceiling joint.': ('Aplicando fita numa junta do teto.', 'Encintando una junta del techo.', 'Tirage d’un joint de plafond.', 'Stuccatura di un giunto del soffitto.'),
 # interface and section text
 'Pause video': ('Pausar vídeo', 'Pausar vídeo', 'Mettre la vidéo en pause', 'Metti in pausa il video'),
 'Play video': ('Reproduzir vídeo', 'Reproducir vídeo', 'Lire la vidéo', 'Riproduci il video'),
 'In motion': ('Em movimento', 'En movimiento', 'En mouvement', 'In movimento'),
 'See the work <0>in motion.</0>': ('Veja o trabalho <0>em movimento.</0>', 'Vea el trabajo <0>en movimiento.</0>', 'Voyez le travail <0>en mouvement.</0>', 'Guardi il lavoro <0>in movimento.</0>'),
 'A few seconds from an active Ricarti Drywall job site, filmed by our own team.': ('Alguns segundos de uma obra ativa da Ricarti Drywall, filmados pela nossa própria equipe.', 'Unos segundos de una obra activa de Ricarti Drywall, grabados por nuestro propio equipo.', 'Quelques secondes d’un chantier actif de Ricarti Drywall, filmées par notre propre équipe.', 'Pochi secondi da un cantiere attivo di Ricarti Drywall, girati dalla nostra squadra.'),
 'On site': ('Na obra', 'En obra', 'Sur le chantier', 'In cantiere'),
 'The hands behind <0>the finish.</0>': ('As mãos por trás <0>do acabamento.</0>', 'Las manos detrás <0>del acabado.</0>', 'Les mains derrière <0>la finition.</0>', 'Le mani dietro <0>la finitura.</0>'),
 'Our own crews frame, insulate, board and finish every project. These photos and this clip come from active Ricarti Drywall job sites.': ('Nossas próprias equipes estruturam, isolam, revestem e fazem o acabamento de cada projeto. Estas fotos e este vídeo são de obras ativas da Ricarti Drywall.', 'Nuestros propios equipos estructuran, aíslan, forran y dan acabado a cada proyecto. Estas fotos y este vídeo provienen de obras activas de Ricarti Drywall.', 'Nos propres équipes réalisent l’ossature, l’isolation, la pose et la finition de chaque projet. Ces photos et cette vidéo proviennent de chantiers actifs de Ricarti Drywall.', 'Le nostre squadre realizzano struttura, isolamento, rivestimento e finitura di ogni progetto. Queste foto e questo video vengono da cantieri attivi di Ricarti Drywall.'),
 'Organized sites, <0>at any scale.</0>': ('Obras organizadas, <0>em qualquer escala.</0>', 'Obras organizadas, <0>a cualquier escala.</0>', 'Des chantiers organisés, <0>à toute échelle.</0>', 'Cantieri organizzati, <0>a ogni scala.</0>'),
 'Deliveries planned, materials staged, floors protected and every stage handed over clean for the next trade.': ('Entregas planejadas, materiais organizados, pisos protegidos e cada etapa entregue limpa para o próximo ofício.', 'Entregas planificadas, materiales acopiados, suelos protegidos y cada etapa entregada limpia al siguiente oficio.', 'Livraisons planifiées, matériaux entreposés, planchers protégés et chaque étape remise propre au corps de métier suivant.', 'Consegne pianificate, materiali pronti, pavimenti protetti e ogni fase consegnata pulita alla lavorazione successiva.'),
 'Care and results': ('Cuidado e resultados', 'Cuidado y resultados', 'Soin et résultats', 'Cura e risultati'),
 'Respect for your home, <0>start to finish.</0>': ('Respeito pela sua casa, <0>do início ao fim.</0>', 'Respeto por su hogar, <0>de principio a fin.</0>', 'Le respect de votre maison, <0>du début à la fin.</0>', 'Rispetto per la Sua casa, <0>dall’inizio alla fine.</0>'),
 'Floors covered and rooms sealed while we work, and surfaces left smooth, clean and ready for your painter.': ('Pisos cobertos e cômodos vedados enquanto trabalhamos, e superfícies entregues lisas, limpas e prontas para o seu pintor.', 'Suelos cubiertos y habitaciones selladas mientras trabajamos, y superficies lisas, limpias y listas para su pintor.', 'Planchers couverts et pièces isolées pendant les travaux, et des surfaces laissées lisses, propres et prêtes pour votre peintre.', 'Pavimenti coperti e stanze sigillate mentre lavoriamo, e superfici lasciate lisce, pulite e pronte per il Suo imbianchino.'),
 'Insulated walls under open joists, before board.': ('Paredes isoladas sob as vigas abertas, antes das placas.', 'Muros aislados bajo las vigas abiertas, antes de las placas.', 'Murs isolés sous les solives ouvertes, avant les panneaux.', 'Pareti isolate sotto i travetti a vista, prima delle lastre.'),
 'Sunburst coffered ceiling, finished and ready for paint.': ('Teto em caixotão com desenho de sol, acabado e pronto para pintura.', 'Techo de casetón con diseño en sol, terminado y listo para pintar.', 'Plafond à caisson en soleil, fini et prêt à peindre.', 'Soffitto a cassettone a raggiera, finito e pronto per la pittura.'),
 'Quatrefoil ceiling coffer, coated and ready to sand.': ('Caixotão de teto em quadrifólio, com massa e pronto para lixar.', 'Casetón de techo en cuadrifolio, con masilla y listo para lijar.', 'Caisson de plafond en quadrilobe, enduit et prêt à poncer.', 'Cassettone a soffitto a quadrifoglio, stuccato e pronto per la carteggiatura.'),
 'Sanding with dust extraction, Kingsway Crescent.': ('Lixamento com extração de pó, Kingsway Crescent.', 'Lijado con extracción de polvo, Kingsway Crescent.', 'Ponçage avec aspiration des poussières, Kingsway Crescent.', 'Carteggiatura con aspirazione delle polveri, Kingsway Crescent.'),
 'Rooms sealed and floors protected during finishing, Kingsway Crescent.': ('Cômodos vedados e pisos protegidos durante o acabamento, Kingsway Crescent.', 'Habitaciones selladas y suelos protegidos durante el acabado, Kingsway Crescent.', 'Pièces isolées et planchers protégés pendant la finition, Kingsway Crescent.', 'Stanze sigillate e pavimenti protetti durante la finitura, Kingsway Crescent.'),
 'Walking a steel-framed floor, Country Heights.': ('Percorrendo um andar em estrutura de aço, Country Heights.', 'Recorriendo una planta con estructura de acero, Country Heights.', 'Visite d’un étage à ossature d’acier, Country Heights.', 'Percorrendo un piano in struttura d’acciaio, Country Heights.'),
 'Feature · Kingsway Crescent': ('Destaque · Kingsway Crescent', 'Destacado · Kingsway Crescent', 'À la une · Kingsway Crescent', 'In evidenza · Kingsway Crescent'),
 'One house, every stage, documented.': ('Uma casa, cada etapa, documentada.', 'Una casa, cada etapa, documentada.', 'Une maison, chaque étape, documentée.', 'Una casa, ogni fase, documentata.'),
 'Custom home, Kingsway Crescent': ('Casa sob medida, Kingsway Crescent', 'Casa a medida, Kingsway Crescent', 'Maison sur mesure, Kingsway Crescent', 'Casa su misura, Kingsway Crescent'),
 'Documented': ('Documentado', 'Documentado', 'Documenté', 'Documentato'),
 'Insulation, board, taping and finishing': ('Isolamento, placas, fitas e acabamento', 'Aislamiento, placas, encintado y acabado', 'Isolation, panneaux, bandes et finition', 'Isolamento, lastre, nastratura e finitura'),
 'Site care': ('Cuidado com a obra', 'Cuidado de la obra', 'Soin du chantier', 'Cura del cantiere'),
 'Floors sealed and protected while finishing': ('Pisos vedados e protegidos durante o acabamento', 'Suelos sellados y protegidos durante el acabado', 'Planchers protégés pendant la finition', 'Pavimenti sigillati e protetti durante la finitura'),
 'On Kingsway Crescent we documented the whole sequence: insulated walls under open joists, board lifted in through a window opening by boom, sheets hung and taped on stilts, and every room sealed in red floor protection while the finish coats went on. At the end each wall was checked in the window light, the way low afternoon sun will hit it, and sanded ready for primer.': ('Em Kingsway Crescent documentamos toda a sequência: paredes isoladas sob as vigas abertas, placas içadas por guindaste por uma abertura de janela, chapas instaladas e fitadas sobre pernas de pau, e cada cômodo vedado com proteção vermelha no piso enquanto as demãos de acabamento eram aplicadas. No final, cada parede foi conferida na luz da janela, do jeito que o sol baixo da tarde vai bater nela, e lixada pronta para o primer.', 'En Kingsway Crescent documentamos toda la secuencia: muros aislados bajo las vigas abiertas, placas izadas con grúa por un hueco de ventana, placas colocadas y encintadas sobre zancos, y cada habitación sellada con protección roja en el suelo mientras se aplicaban las manos de acabado. Al final, cada muro se revisó con la luz de la ventana, como la golpeará el sol bajo de la tarde, y se lijó listo para la imprimación.', 'À Kingsway Crescent, nous avons documenté toute la séquence : murs isolés sous les solives ouvertes, panneaux montés à la flèche par une ouverture de fenêtre, panneaux posés et tirés sur échasses, et chaque pièce protégée au sol en rouge pendant les couches de finition. À la fin, chaque mur a été vérifié à la lumière de la fenêtre, comme le frappera le soleil bas de l’après-midi, puis poncé, prêt pour l’apprêt.', 'A Kingsway Crescent abbiamo documentato l’intera sequenza: pareti isolate sotto i travetti a vista, lastre sollevate con la gru attraverso un’apertura di finestra, lastre posate e nastrate sui trampoli, e ogni stanza sigillata con la protezione rossa a pavimento mentre si davano le mani di finitura. Alla fine ogni parete è stata controllata alla luce della finestra, come la colpirà il sole basso del pomeriggio, e carteggiata pronta per il primer.'),
 'When the painters arrive, the walls should disappear into the rooms. Which is exactly the point.': ('Quando os pintores chegam, as paredes devem desaparecer nos ambientes. E é exatamente essa a ideia.', 'Cuando llegan los pintores, los muros deben desaparecer en las habitaciones. Y de eso se trata exactamente.', 'Quand les peintres arrivent, les murs doivent disparaître dans les pièces. C’est exactement le but.', 'Quando arrivano gli imbianchini, le pareti devono sparire nelle stanze. Ed è proprio questo il punto.'),
 'Reviewing finish coats in the window light, Kingsway Crescent.': ('Conferindo as demãos de acabamento na luz da janela, Kingsway Crescent.', 'Revisando las manos de acabado con la luz de la ventana, Kingsway Crescent.', 'Contrôle des couches de finition à la lumière de la fenêtre, Kingsway Crescent.', 'Controllo delle mani di finitura alla luce della finestra, Kingsway Crescent.'),
 'Taped and sanded walls in a sunlit room, Kingsway Crescent': ('Paredes com fita e lixadas em um ambiente ensolarado, Kingsway Crescent', 'Muros encintados y lijados en una habitación soleada, Kingsway Crescent', 'Murs tirés et poncés dans une pièce ensoleillée, Kingsway Crescent', 'Pareti nastrate e carteggiate in una stanza soleggiata, Kingsway Crescent'),
 'Finisher reviewing a wall in the window light, Kingsway Crescent': ('Acabador conferindo uma parede na luz da janela, Kingsway Crescent', 'Acabador revisando un muro con la luz de la ventana, Kingsway Crescent', 'Finisseur vérifiant un mur à la lumière de la fenêtre, Kingsway Crescent', 'Rifinitore che controlla una parete alla luce della finestra, Kingsway Crescent'),
 'Finished room, ready for paint, Elderwood': ('Cômodo acabado, pronto para pintura, Elderwood', 'Habitación terminada, lista para pintar, Elderwood', 'Pièce finie, prête à peindre, Elderwood', 'Stanza finita, pronta per la pittura, Elderwood'),
 'Open main floor with finished walls and a tray ceiling, Kingsway Crescent': ('Térreo aberto com paredes acabadas e teto rebaixado, Kingsway Crescent', 'Planta principal abierta con muros terminados y techo de bandeja, Kingsway Crescent', 'Étage principal ouvert, murs finis et plafond à caisson, Kingsway Crescent', 'Piano principale aperto con pareti finite e soffitto a vassoio, Kingsway Crescent'),
 'Mississauga Heights — round ceiling with flexible corner bead.': ('Mississauga Heights — teto redondo com cantoneira flexível.', 'Mississauga Heights — techo redondo con esquinero flexible.', 'Mississauga Heights — plafond rond avec cornière flexible.', 'Mississauga Heights — soffitto tondo con paraspigolo flessibile.'),
 'Elderwood — insulated walls before board.': ('Elderwood — paredes isoladas antes das placas.', 'Elderwood — muros aislados antes de las placas.', 'Elderwood — murs isolés avant les panneaux.', 'Elderwood — pareti isolate prima delle lastre.'),
 'Acoustic wall assembly in progress.': ('Montagem acústica de parede em andamento.', 'Montaje acústico de muro en curso.', 'Assemblage acoustique de mur en cours.', 'Sistema acustico a parete in corso d’opera.'),
 'Round ceiling edge with flexible corner bead set, Mississauga Heights': ('Borda do teto redondo com cantoneira flexível instalada, Mississauga Heights', 'Borde del techo redondo con esquinero flexible colocado, Mississauga Heights', 'Rive du plafond rond avec cornière flexible posée, Mississauga Heights', 'Bordo del soffitto tondo con paraspigolo flessibile posato, Mississauga Heights'),
 'Insulated walls under open joists and a steel ceiling grid, Elderwood': ('Paredes isoladas sob vigas abertas e grade metálica do teto, Elderwood', 'Muros aislados bajo vigas abiertas y rejilla metálica del techo, Elderwood', 'Murs isolés sous les solives ouvertes et une grille de plafond en acier, Elderwood', 'Pareti isolate sotto travetti a vista e griglia metallica del soffitto, Elderwood'),
 'Acoustic wall assembly in progress on a shared wall': ('Montagem acústica em andamento em uma parede compartilhada', 'Montaje acústico en curso en un muro medianero', 'Assemblage acoustique en cours sur un mur mitoyen', 'Sistema acustico in corso su una parete condivisa'),
 'Elderwood — insulated walls under the steel ceiling grid, before board.': ('Elderwood — paredes isoladas sob a grade metálica do teto, antes das placas.', 'Elderwood — muros aislados bajo la rejilla metálica del techo, antes de las placas.', 'Elderwood — murs isolés sous la grille de plafond en acier, avant les panneaux.', 'Elderwood — pareti isolate sotto la griglia metallica del soffitto, prima delle lastre.'),
 'On site at Mississauga Heights.': ('Na obra em Mississauga Heights.', 'En obra en Mississauga Heights.', 'Sur le chantier à Mississauga Heights.', 'In cantiere a Mississauga Heights.'),
 'Insulated walls under a steel ceiling grid, before board, Elderwood': ('Paredes isoladas sob uma grade metálica do teto, antes das placas, Elderwood', 'Muros aislados bajo una rejilla metálica del techo, antes de las placas, Elderwood', 'Murs isolés sous une grille de plafond en acier, avant les panneaux, Elderwood', 'Pareti isolate sotto una griglia metallica del soffitto, prima delle lastre, Elderwood'),
 'Finisher on stilts taping a ceiling joint, Mississauga Heights': ('Acabador sobre pernas de pau fitando uma junta do teto, Mississauga Heights', 'Acabador sobre zancos encintando una junta del techo, Mississauga Heights', 'Finisseur sur échasses posant une bande au plafond, Mississauga Heights', 'Rifinitore sui trampoli che nastra un giunto del soffitto, Mississauga Heights'),
 'Before · Elderwood — the arched window wall in framing.': ('Antes · Elderwood — a parede da janela em arco, na estrutura.', 'Antes · Elderwood — el muro de la ventana en arco, en estructura.', 'Avant · Elderwood — le mur de la fenêtre en arche, à l’étape de l’ossature.', 'Prima · Elderwood — la parete della finestra ad arco, in fase di struttura.'),
 'After · the same wall — boarded, with the arch formed and taped.': ('Depois · a mesma parede — com placas, o arco formado e com fita.', 'Después · el mismo muro — con placa, el arco formado y encintado.', 'Après · le même mur — panneaux posés, arche formée et tirée.', 'Dopo · la stessa parete — con lastre, l’arco formato e nastrato.'),
 'Sorauren — finishing under the skylights on stilts.': ('Sorauren — acabamento sob as claraboias, sobre pernas de pau.', 'Sorauren — acabado bajo las claraboyas, sobre zancos.', 'Sorauren — finition sous les lanterneaux, sur échasses.', 'Sorauren — finitura sotto i lucernari, sui trampoli.'),
 'Arched window wall in framing, Elderwood': ('Parede da janela em arco, na estrutura, Elderwood', 'Muro de ventana en arco, en estructura, Elderwood', 'Mur de fenêtre en arche, à l’étape de l’ossature, Elderwood', 'Parete finestrata ad arco, in fase di struttura, Elderwood'),
 'The same arched window wall boarded and taped, Elderwood': ('A mesma parede da janela em arco com placas e fita, Elderwood', 'El mismo muro de ventana en arco con placa y encintado, Elderwood', 'Le même mur de fenêtre en arche, panneaux posés et tirés, Elderwood', 'La stessa parete finestrata ad arco con lastre e nastratura, Elderwood'),
 'Two finishers on stilts under the skylights, Sorauren': ('Dois acabadores sobre pernas de pau sob as claraboias, Sorauren', 'Dos acabadores sobre zancos bajo las claraboyas, Sorauren', 'Deux finisseurs sur échasses sous les lanterneaux, Sorauren', 'Due rifinitori sui trampoli sotto i lucernari, Sorauren'),
 'Insulated walls under open joists, Kingsway Crescent': ('Paredes isoladas sob as vigas abertas, Kingsway Crescent', 'Muros aislados bajo las vigas abiertas, Kingsway Crescent', 'Murs isolés sous les solives ouvertes, Kingsway Crescent', 'Pareti isolate sotto i travetti a vista, Kingsway Crescent'),
 'Taping an upper wall on stilts, Mississauga Heights': ('Fitando a parte alta da parede sobre pernas de pau, Mississauga Heights', 'Encintando la parte alta del muro sobre zancos, Mississauga Heights', 'Pose de bande en haut du mur, sur échasses, Mississauga Heights', 'Nastratura della parte alta della parete sui trampoli, Mississauga Heights'),
 'Open floor with the steel ceiling grid in place, before board, Elderwood': ('Andar aberto com a grade metálica do teto instalada, antes das placas, Elderwood', 'Planta abierta con la rejilla metálica del techo colocada, antes de las placas, Elderwood', 'Étage ouvert avec la grille de plafond en acier posée, avant les panneaux, Elderwood', 'Piano aperto con la griglia metallica del soffitto posata, prima delle lastre, Elderwood'),
 'Acoustic wall assembly in progress on a shared wall.': ('Montagem acústica em andamento em uma parede compartilhada.', 'Montaje acústico en curso en un muro medianero.', 'Assemblage acoustique en cours sur un mur mitoyen.', 'Sistema acustico in corso su una parete condivisa.'),
 'Insulated wall cavities beside steel studs, Elderwood.': ('Cavidades de parede isoladas ao lado de montantes de aço, Elderwood.', 'Cavidades de muro aisladas junto a montantes de acero, Elderwood.', 'Cavités murales isolées à côté de montants d’acier, Elderwood.', 'Intercapedini isolate accanto ai montanti in acciaio, Elderwood.'),
 'Taped walls around a pair of French doors, Kingsway Crescent': ('Paredes com fita ao redor de uma porta-balcão dupla, Kingsway Crescent', 'Muros encintados alrededor de una puerta francesa doble, Kingsway Crescent', 'Murs tirés autour d’une porte-fenêtre double, Kingsway Crescent', 'Pareti nastrate attorno a una portafinestra doppia, Kingsway Crescent'),
 'Mississauga Heights — checking the tape under a headlamp.': ('Mississauga Heights — conferindo a fita com a lanterna de cabeça.', 'Mississauga Heights — revisando la cinta con la linterna frontal.', 'Mississauga Heights — contrôle des bandes à la lampe frontale.', 'Mississauga Heights — controllo del nastro con la lampada frontale.'),
 'Finisher on stilts checking ceiling tape under a headlamp, Mississauga Heights': ('Acabador sobre pernas de pau conferindo a fita do teto com lanterna de cabeça, Mississauga Heights', 'Acabador sobre zancos revisando la cinta del techo con linterna frontal, Mississauga Heights', 'Finisseur sur échasses contrôlant les bandes du plafond à la lampe frontale, Mississauga Heights', 'Rifinitore sui trampoli che controlla il nastro del soffitto con la lampada frontale, Mississauga Heights'),
 'Coating around a skylight well, Sorauren': ('Aplicando massa ao redor do poço da claraboia, Sorauren', 'Aplicando masilla alrededor del pozo de la claraboya, Sorauren', 'Enduit autour d’un puits de lanterneau, Sorauren', 'Stuccatura attorno al pozzo del lucernario, Sorauren'),
 'Elderwood — round ceiling, boarded and taped.': ('Elderwood — teto redondo, com placas e fita.', 'Elderwood — techo redondo, con placa y encintado.', 'Elderwood — plafond rond, panneaux posés et tirés.', 'Elderwood — soffitto tondo, con lastre e nastratura.'),
 'Round ceiling boarded and taped over a hallway, Elderwood': ('Teto redondo com placas e fita sobre um corredor, Elderwood', 'Techo redondo con placa y encintado sobre un pasillo, Elderwood', 'Plafond rond, panneaux posés et tirés, au-dessus d’un couloir, Elderwood', 'Soffitto tondo con lastre e nastratura sopra un corridoio, Elderwood'),
 # portfolio collection names
 'Domed Rotunda': ('Rotunda com Cúpula', 'Rotonda con Cúpula', 'Rotonde à Coupole', 'Rotonda a Cupola'),
 'Architectural Ceilings': ('Tetos Arquitetônicos', 'Techos Arquitectónicos', 'Plafonds Architecturaux', 'Soffitti Architettonici'),
 'Skylights & Vaults': ('Claraboias e Abóbadas', 'Tragaluces y Bóvedas', 'Puits de Lumière et Voûtes', 'Lucernari e Volte'),
 'Steel-Framed Interior': ('Interior em Estrutura de Aço', 'Interior con Estructura de Acero', 'Intérieur à Ossature d’Acier', 'Interno con Struttura in Acciaio'),
}

def run():
    for i, l in enumerate(('pt', 'es', 'fr', 'it')):
        f = os.path.join(HERE, 'tm_%s.json' % l); t = json.load(open(f))
        for en, tr in T.items():
            t['segments'][en] = tr[i]
            if '<0>' not in en:
                t['attrs'][en] = tr[i]
        json.dump(t, open(f, 'w'), ensure_ascii=False, indent=1)


def derived():
    """Strings whose translations follow existing patterns (counts, names, composites)."""
    import media
    for i, l in enumerate(('pt', 'es', 'fr', 'it')):
        f = os.path.join(HERE, 'tm_%s.json' % l); t = json.load(open(f)); S, A = t['segments'], t['attrs']
        for k, (fn, alt) in media.KEEP.items():
            if alt in A: S[alt] = A[alt]
        S['<0>Pause video</0><1>Play video</1>'] = '<0>%s</0><1>%s</1>' % (T['Pause video'][i], T['Play video'][i])
        import re
        def tmpl(rx):
            for k, v in list(S.items()):
                m = re.fullmatch(rx, k)
                if m and m.group(1) in v and v.count(m.group(1)) == 1:
                    return v.replace(m.group(1), '{n}')
            raise KeyError(rx)
        g = tmpl(r'View gallery · (\d+) photos'); va = tmpl(r'View all (\d+) photos')
        for n in range(2, 120):
            S['View gallery · %d photos' % n] = g.format(n=n); S['View all %d photos' % n] = va.format(n=n)
        ap = tmpl(r'All Projects<0>(\d+)</0>'); af = tmpl(r'Architectural Finishing<0>(\d+)</0>'); df = tmpl(r'Drywall &amp; Finishing<0>(\d+)</0>')
        for n in range(1, 30):
            S['All Projects<0>%d</0>' % n] = ap.format(n=n); S['Architectural Finishing<0>%d</0>' % n] = af.format(n=n); S['Drywall &amp; Finishing<0>%d</0>' % n] = df.format(n=n)
        S['Architectural Finishing · Drywall &amp; Finishing'] = af.split('<0>')[0] + ' · ' + df.split('<0>')[0]
        S['Skylights &amp; Vaults'] = T['Skylights & Vaults'][i].replace('&', '&amp;')
        og = A['Open the Mississauga Heights gallery, 13 photos']
        for name in ('Domed Rotunda', 'Architectural Ceilings', 'Skylights & Vaults', 'Steel-Framed Interior'):
            for n in range(2, 40):
                A['Open the %s gallery, %d photos' % (name, n)] = og.replace('Mississauga Heights', T[name][i]).replace('13', str(n))
        json.dump(t, open(f, 'w'), ensure_ascii=False, indent=1)


def portfolio2():
    """Task 014 final: translations for the six new projects (captions, alt, summaries, counts, categories)."""
    import html, re, curation
    e = lambda s: html.escape(s, quote=True)
    d = json.load(open(os.path.join(HERE, 'content', 'projects.json')))
    pub = [p for p in d['projects'] if p.get('published')]
    for i, l in enumerate(('pt', 'es', 'fr', 'it')):
        f = os.path.join(HERE, 'tm_%s.json' % l); t = json.load(open(f)); S, A = t['segments'], t['attrs']
        cat = {}
        for k, en in (('custom-homes', 'Custom Homes'), ('architectural', 'Architectural Finishing'), ('drywall-finishing', 'Drywall &amp; Finishing'), ('insulation', 'Insulation')):
            v = S.get(en + '<0>1</0>') or S.get(en + '<0>2</0>') or S.get(en + '<0>3</0>')
            cat[k] = v.split('<0>')[0] if v else None
        cat['custom-homes'] = cat['custom-homes'] or ('Casas sob medida', 'Casas a medida', 'Maisons sur mesure', 'Case su misura')[i]
        cat['framing'] = e(curation.CAT_FRAMING[i + 1])
        en_cat = {c['key']: e(c['en']) for c in d['categories']}
        for k in cat:
            for n in range(1, 30):
                S['%s<0>%d</0>' % (en_cat[k], n)] = '%s<0>%d</0>' % (cat[k], n)
        S[e(curation.CAT_FRAMING[0])] = cat['framing']
        og = A['Open the Mississauga Heights gallery, 13 photos']
        for p in pub:
            S[' · '.join(en_cat[k] for k in p['documented_work'])] = ' · '.join(cat[k] for k in p['documented_work'])
            S[e(p['summary']['en'])] = e(p['summary'][l])
            A[p['cover']['alt']['en']] = p['cover']['alt'][l]
            for ph in p['photos']:
                S[e(ph['caption']['en'])] = e(ph['caption'][l]); A[ph['caption']['en']] = ph['caption'][l]
            S['<0><1/><2>MISSISSAUGA HEIGHTS</2></0><3><4/><5>KINGSWAY CRESCENT</5></3><6><7/><8>ELDERWOOD</8></6><9><10/><11>COUNTRY HEIGHTS</11></9><12><13/><14>ELLIS PARK</14></12><15><16/><17>SORAUREN</17></15>'] = '<0><1/><2>MISSISSAUGA HEIGHTS</2></0><3><4/><5>KINGSWAY CRESCENT</5></3><6><7/><8>ELDERWOOD</8></6><9><10/><11>COUNTRY HEIGHTS</11></9><12><13/><14>ELLIS PARK</14></12><15><16/><17>SORAUREN</17></15>'  # album tile labels
            S[e(p['name'])] = e(p['name']); S[e(p['name']).upper()] = e(p['name']).upper()
            A['Open the %s gallery, %d photos' % (p['name'], len(p['photos']))] = og.replace('Mississauga Heights', p['name']).replace('13', str(len(p['photos'])))
        for _k in ('Coating around a skylight well, Sorauren', 'Taping an upper wall on stilts, Mississauga Heights', 'Open floor with the steel ceiling grid in place, before board, Elderwood', 'Insulated walls under open joists, Kingsway Crescent', 'Acoustic wall assembly in progress on a shared wall', 'Open main floor with finished walls and a tray ceiling, Kingsway Crescent'):
            S[_k + '.'] = A[_k] + '.'
        import hero_final
        for en, tr in hero_final.TEXT.items():
            S[e(en)] = e(tr[i]); A[en] = tr[i]
        json.dump(t, open(f, 'w'), ensure_ascii=False, indent=1)

if __name__ == '__main__':
    run(); print(len(T), 'entries')

if __name__ == '__main__':
    derived(); portfolio2(); print("derived ok")
