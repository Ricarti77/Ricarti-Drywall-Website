"""Privacy Policy page + updated estimate-form notice: translations for PT (pt-BR), ES (es-419), FR (fr-CA), IT.
Keys are the English segments reported in missing_<lang>.json. Run after a build, then rebuild."""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
P71 = ''.join('<%d/>' % i for i in range(1, 42))

T = {
 '<0>Privacy Policy</0>': ('<0>Política de privacidade</0>', '<0>Política de privacidad</0>', '<0>Politique de confidentialité</0>', '<0>Informativa sulla privacy</0>'),
 'Have photos or drawings? After you send this form, simply reply to your confirmation email with them, or email <0>cris@ricartidrywall.ca</0> and mention your reference.': (
  'Tem fotos ou plantas? Depois de enviar este formulário, basta responder ao e-mail de confirmação com os arquivos, ou enviá-los para <0>cris@ricartidrywall.ca</0> mencionando a sua referência.',
  '¿Tiene fotos o planos? Después de enviar este formulario, simplemente responda a su correo de confirmación con los archivos, o envíelos a <0>cris@ricartidrywall.ca</0> mencionando su referencia.',
  'Vous avez des photos ou des plans? Après l’envoi de ce formulaire, répondez simplement à votre courriel de confirmation en les joignant, ou écrivez à <0>cris@ricartidrywall.ca</0> en indiquant votre référence.',
  'Ha foto o disegni? Dopo aver inviato questo modulo, risponda semplicemente all’email di conferma allegandoli, oppure li invii a <0>cris@ricartidrywall.ca</0> indicando il Suo riferimento.'),
 "We use the details you send only to reply to your enquiry and to prepare your estimate. Your enquiry is sent through our website's secure server and our email delivery provider (Resend, United States) to Ricarti Drywall's business email, and we email you a confirmation. We do not sell your information. See our <0>Privacy Policy</0>, or email <1>cris@ricartidrywall.ca</1> to see, correct or delete your details.": (
  'Usamos os dados que você envia apenas para responder à sua solicitação e preparar o seu orçamento. Sua solicitação é enviada pelo servidor seguro do nosso site e pelo nosso serviço de envio de e-mails (Resend, Estados Unidos) ao e-mail comercial da Ricarti Drywall, e enviamos a você uma confirmação. Não vendemos suas informações. Consulte a nossa <0>Política de privacidade</0> ou escreva para <1>cris@ricartidrywall.ca</1> para consultar, corrigir ou excluir seus dados.',
  'Usamos los datos que nos envía solo para responder a su solicitud y preparar su presupuesto. Su solicitud se envía a través del servidor seguro de nuestro sitio y de nuestro proveedor de envío de correos (Resend, Estados Unidos) al correo comercial de Ricarti Drywall, y le enviamos una confirmación. No vendemos su información. Consulte nuestra <0>Política de privacidad</0> o escriba a <1>cris@ricartidrywall.ca</1> para consultar, corregir o eliminar sus datos.',
  'Nous utilisons les renseignements que vous nous transmettez uniquement pour répondre à votre demande et préparer votre soumission. Votre demande est transmise par le serveur sécurisé de notre site et par notre service d’envoi de courriels (Resend, États-Unis) à l’adresse professionnelle de Ricarti Drywall, et nous vous envoyons une confirmation. Nous ne vendons pas vos renseignements. Consultez notre <0>Politique de confidentialité</0> ou écrivez à <1>cris@ricartidrywall.ca</1> pour consulter, corriger ou supprimer vos renseignements.',
  'Utilizziamo i dati che ci invia solo per rispondere alla Sua richiesta e preparare il Suo preventivo. La richiesta viene inviata tramite il server sicuro del nostro sito e il nostro servizio di invio email (Resend, Stati Uniti) all’indirizzo email aziendale di Ricarti Drywall, e Le inviamo una conferma. Non vendiamo i Suoi dati. Consulti la nostra <0>Informativa sulla privacy</0> o scriva a <1>cris@ricartidrywall.ca</1> per consultare, correggere o cancellare i Suoi dati.'),
 'Provider': ('Fornecedor', 'Proveedor', 'Fournisseur', 'Fornitore'),
 'What they do for us': ('O que faz para nós', 'Qué hace por nosotros', 'Ce qu’il fait pour nous', 'Cosa fa per noi'),
 'Where': ('Onde', 'Dónde', 'Où', 'Dove'),
 'Vercel': ('Vercel', 'Vercel', 'Vercel', 'Vercel'),
 'Hosts our website and runs the secure server function that receives your estimate request.': (
  'Hospeda o nosso site e executa a função de servidor segura que recebe o seu pedido de orçamento.',
  'Aloja nuestro sitio web y ejecuta la función de servidor segura que recibe su solicitud de presupuesto.',
  'Héberge notre site et exécute la fonction serveur sécurisée qui reçoit votre demande de soumission.',
  'Ospita il nostro sito e gestisce la funzione server sicura che riceve la Sua richiesta di preventivo.'),
 'United States': ('Estados Unidos', 'Estados Unidos', 'États-Unis', 'Stati Uniti'),
 'Resend': ('Resend', 'Resend', 'Resend', 'Resend'),
 'Delivers your enquiry to our business inbox and sends your confirmation email.': (
  'Entrega a sua solicitação na nossa caixa de entrada comercial e envia o seu e-mail de confirmação.',
  'Entrega su solicitud en nuestra bandeja de entrada comercial y envía su correo de confirmación.',
  'Achemine votre demande vers notre boîte de réception professionnelle et envoie votre courriel de confirmation.',
  'Recapita la Sua richiesta nella nostra casella email aziendale e invia la Sua email di conferma.'),
 'Cloudflare (Turnstile)': ('Cloudflare (Turnstile)', 'Cloudflare (Turnstile)', 'Cloudflare (Turnstile)', 'Cloudflare (Turnstile)'),
 'Security check on the estimate form that helps stop spam and automated submissions.': (
  'Verificação de segurança no formulário de orçamento que ajuda a bloquear spam e envios automáticos.',
  'Verificación de seguridad en el formulario de presupuesto que ayuda a frenar el spam y los envíos automáticos.',
  'Vérification de sécurité sur le formulaire de soumission qui aide à bloquer le pourriel et les envois automatisés.',
  'Controllo di sicurezza sul modulo di preventivo che aiuta a bloccare spam e invii automatici.'),
 'United States and other countries': ('Estados Unidos e outros países', 'Estados Unidos y otros países', 'États-Unis et autres pays', 'Stati Uniti e altri Paesi'),
 'Microsoft 365': ('Microsoft 365', 'Microsoft 365', 'Microsoft 365', 'Microsoft 365'),
 'Our business email, where your enquiry and our correspondence with you are kept.': (
  'O nosso e-mail comercial, onde ficam guardadas a sua solicitação e a nossa correspondência com você.',
  'Nuestro correo comercial, donde se guardan su solicitud y nuestra correspondencia con usted.',
  'Notre messagerie professionnelle, où sont conservées votre demande et notre correspondance avec vous.',
  'La nostra email aziendale, dove sono conservate la Sua richiesta e la nostra corrispondenza con Lei.'),
 'Microsoft data centres; may be outside Canada': ('Centros de dados da Microsoft; podem ficar fora do Canadá', 'Centros de datos de Microsoft; pueden estar fuera de Canadá', 'Centres de données de Microsoft; peuvent être situés hors du Canada', 'Data center di Microsoft; possono trovarsi fuori dal Canada'),
 'Whether you are a homeowner or a builder or contractor.': ('Se você é proprietário ou construtora/empreiteiro.', 'Si usted es propietario o constructora o contratista.', 'Si vous êtes propriétaire ou constructeur ou entrepreneur.', 'Se è un proprietario oppure un’impresa o un appaltatore.'),
 'Your name and email address, and, if you choose, your phone number and company name.': (
  'O seu nome e e-mail e, se quiser, o seu telefone e o nome da empresa.',
  'Su nombre y correo electrónico y, si lo desea, su teléfono y el nombre de su empresa.',
  'Votre nom et votre adresse courriel et, si vous le souhaitez, votre numéro de téléphone et le nom de votre entreprise.',
  'Il Suo nome e indirizzo email e, se lo desidera, il Suo numero di telefono e il nome dell’azienda.'),
 'The project location, project type, timeline, the services you are interested in and your project description.': (
  'O local da obra, o tipo de projeto, o prazo, os serviços que lhe interessam e a descrição do projeto.',
  'La ubicación del proyecto, el tipo de proyecto, el plazo, los servicios que le interesan y la descripción del proyecto.',
  'L’emplacement du projet, le type de projet, l’échéancier, les services qui vous intéressent et la description du projet.',
  'La località del progetto, il tipo di progetto, la tempistica, i servizi che Le interessano e la descrizione del progetto.'),
 'Your preferred language.': ('O seu idioma preferido.', 'Su idioma preferido.', 'Votre langue de préférence.', 'La Sua lingua preferita.'),
 'Whether you agreed to receive occasional project news by email. This box is optional and unticked by default.': (
  'Se você aceitou receber novidades ocasionais de obras por e-mail. Esta opção é opcional e vem desmarcada.',
  'Si aceptó recibir novedades ocasionales de obras por correo. Esta casilla es opcional y está desmarcada por defecto.',
  'Si vous avez accepté de recevoir à l’occasion des nouvelles de nos projets par courriel. Cette case est facultative et décochée par défaut.',
  'Se ha accettato di ricevere occasionali novità sui nostri lavori via email. Questa casella è facoltativa e non è selezionata.'),
 'To reply to your enquiry, arrange a site visit and prepare your estimate.': ('Para responder à sua solicitação, agendar uma visita técnica e preparar o seu orçamento.', 'Para responder a su solicitud, coordinar una visita técnica y preparar su presupuesto.', 'Pour répondre à votre demande, planifier une visite et préparer votre soumission.', 'Per rispondere alla Sua richiesta, organizzare un sopralluogo e preparare il Suo preventivo.'),
 'To communicate with you about your project, carry out the work and invoice it.': ('Para nos comunicarmos com você sobre o projeto, executar o serviço e faturá-lo.', 'Para comunicarnos con usted sobre su proyecto, realizar el trabajo y facturarlo.', 'Pour communiquer avec vous au sujet de votre projet, réaliser les travaux et les facturer.', 'Per comunicare con Lei sul progetto, eseguire i lavori e fatturarli.'),
 'To keep business, warranty, tax and accounting records.': ('Para manter registros comerciais, de garantia, fiscais e contábeis.', 'Para conservar registros comerciales, de garantía, fiscales y contables.', 'Pour tenir nos dossiers d’entreprise, de garantie, fiscaux et comptables.', 'Per conservare la documentazione aziendale, di garanzia, fiscale e contabile.'),
 'To protect our website and business from spam, fraud and misuse.': ('Para proteger o nosso site e a nossa empresa contra spam, fraude e uso indevido.', 'Para proteger nuestro sitio y nuestra empresa del spam, el fraude y el uso indebido.', 'Pour protéger notre site et notre entreprise contre le pourriel, la fraude et les abus.', 'Per proteggere il nostro sito e la nostra azienda da spam, frodi e usi impropri.'),
 'To send occasional project news and seasonal tips by email, only if you opted in. We keep a record of your choice, every such email includes a way to unsubscribe, and you can withdraw your consent at any time.': (
  'Para enviar por e-mail novidades ocasionais de obras e dicas sazonais, somente se você tiver aceitado. Guardamos o registro da sua escolha, cada um desses e-mails traz uma forma de cancelar a inscrição e você pode retirar o seu consentimento a qualquer momento.',
  'Para enviar por correo novedades ocasionales de obras y consejos de temporada, solo si usted lo aceptó. Guardamos un registro de su elección, cada uno de esos correos incluye una forma de darse de baja y puede retirar su consentimiento en cualquier momento.',
  'Pour vous envoyer à l’occasion, par courriel, des nouvelles de nos projets et des conseils saisonniers, seulement si vous y avez consenti. Nous conservons une trace de votre choix, chacun de ces courriels comprend un moyen de vous désabonner et vous pouvez retirer votre consentement en tout temps.',
  'Per inviarLe via email occasionali novità sui nostri lavori e consigli stagionali, solo se ha dato il consenso. Conserviamo traccia della Sua scelta, ogni email di questo tipo include un modo per disiscriversi e può revocare il consenso in qualsiasi momento.'),
 'Enquiries that do not lead to a project: up to 24 months, then deleted.': ('Solicitações que não resultam em projeto: até 24 meses, depois são excluídas.', 'Solicitudes que no se convierten en proyecto: hasta 24 meses, luego se eliminan.', 'Demandes qui ne mènent pas à un projet : jusqu’à 24 mois, puis supprimées.', 'Richieste che non portano a un progetto: fino a 24 mesi, poi vengono cancellate.'),
 'Project records, such as correspondence, estimates, contracts and invoices: up to 7 years after the project ends, to meet warranty, tax and accounting requirements.': (
  'Registros de projetos, como correspondência, orçamentos, contratos e faturas: até 7 anos após o término do projeto, para atender a requisitos de garantia, fiscais e contábeis.',
  'Registros de proyectos, como correspondencia, presupuestos, contratos y facturas: hasta 7 años después de terminado el proyecto, para cumplir requisitos de garantía, fiscales y contables.',
  'Dossiers de projet, comme la correspondance, les soumissions, les contrats et les factures : jusqu’à 7 ans après la fin du projet, pour respecter les exigences de garantie, fiscales et comptables.',
  'Documentazione di progetto, come corrispondenza, preventivi, contratti e fatture: fino a 7 anni dopo la fine del progetto, per rispettare gli obblighi di garanzia, fiscali e contabili.'),
 'Email delivery records held by our email provider: only for that provider’s limited retention period.': (
  'Registros de entrega de e-mails mantidos pelo nosso serviço de e-mail: apenas pelo período limitado de retenção desse fornecedor.',
  'Registros de entrega de correos que conserva nuestro proveedor de correo: solo durante el período limitado de conservación de ese proveedor.',
  'Registres de livraison des courriels conservés par notre fournisseur de courriel : uniquement pendant la période de conservation limitée de ce fournisseur.',
  'Registri di consegna delle email conservati dal nostro fornitore email: solo per il periodo di conservazione limitato di quel fornitore.'),
 'Tell you what personal information we hold about you and how it has been used.': ('Informar quais dados pessoais temos sobre você e como foram usados.', 'Informarle qué datos personales tenemos sobre usted y cómo se han utilizado.', 'Vous indiquer quels renseignements personnels nous détenons à votre sujet et comment ils ont été utilisés.', 'Comunicarle quali dati personali conserviamo su di Lei e come sono stati utilizzati.'),
 'Correct information that is wrong or incomplete.': ('Corrigir informações erradas ou incompletas.', 'Corregir información incorrecta o incompleta.', 'Corriger des renseignements inexacts ou incomplets.', 'Correggere informazioni errate o incomplete.'),
 'Delete your information, unless we must keep it by law or for an active project.': ('Excluir os seus dados, salvo quando a lei exigir que os mantenhamos ou houver um projeto em andamento.', 'Eliminar sus datos, salvo que la ley nos obligue a conservarlos o haya un proyecto en curso.', 'Supprimer vos renseignements, sauf si la loi nous oblige à les conserver ou si un projet est en cours.', 'Cancellare i Suoi dati, salvo che la legge ci imponga di conservarli o vi sia un progetto in corso.'),
 'Stop sending you project news.': ('Deixar de enviar novidades de obras.', 'Dejar de enviarle novedades de obras.', 'Cesser de vous envoyer des nouvelles de nos projets.', 'Smettere di inviarLe novità sui nostri lavori.'),
 '<0>Home</0> / Privacy Policy': ('<0>Início</0> / Política de privacidade', '<0>Inicio</0> / Política de privacidad', '<0>Accueil</0> / Politique de confidentialité', '<0>Home</0> / Informativa sulla privacy'),
 'Privacy Policy': ('Política de privacidade', 'Política de privacidad', 'Politique de confidentialité', 'Informativa sulla privacy'),
 'Effective on the launch of this website.': ('Em vigor a partir do lançamento deste site.', 'Vigente desde el lanzamiento de este sitio web.', 'En vigueur dès le lancement de ce site.', 'In vigore dal lancio di questo sito.'),
 'Ricarti Drywall respects your privacy. This policy explains what personal information we collect through ricartidrywall.ca and when you contact us, why we collect it, who helps us handle it, and the choices you have. We follow the principles of Canada’s Personal Information Protection and Electronic Documents Act (PIPEDA).': (
  'A Ricarti Drywall respeita a sua privacidade. Esta política explica quais dados pessoais coletamos por meio de ricartidrywall.ca e quando você entra em contato conosco, por que os coletamos, quem nos ajuda a tratá-los e quais são as suas opções. Seguimos os princípios da lei canadense de proteção de dados pessoais e documentos eletrônicos (PIPEDA).',
  'Ricarti Drywall respeta su privacidad. Esta política explica qué datos personales recopilamos a través de ricartidrywall.ca y cuando usted se comunica con nosotros, por qué los recopilamos, quién nos ayuda a tratarlos y qué opciones tiene. Seguimos los principios de la ley canadiense de protección de datos personales y documentos electrónicos (PIPEDA).',
  'Ricarti Drywall respecte votre vie privée. Cette politique explique quels renseignements personnels nous recueillons sur ricartidrywall.ca et lorsque vous communiquez avec nous, pourquoi nous les recueillons, qui nous aide à les traiter et quels sont vos choix. Nous respectons les principes de la Loi sur la protection des renseignements personnels et les documents électroniques (LPRPDE) du Canada.',
  'Ricarti Drywall rispetta la Sua privacy. Questa informativa spiega quali dati personali raccogliamo tramite ricartidrywall.ca e quando ci contatta, perché li raccogliamo, chi ci aiuta a trattarli e quali scelte ha a disposizione. Seguiamo i principi della legge canadese sulla protezione dei dati personali e dei documenti elettronici (PIPEDA).'),
 '1. Who we are': ('1. Quem somos', '1. Quiénes somos', '1. Qui nous sommes', '1. Chi siamo'),
 'Ricarti Drywall is a family-owned drywall, insulation, steel framing and architectural finishing company based in Toronto, Ontario, Canada.': (
  'A Ricarti Drywall é uma empresa familiar de drywall, isolamento, estrutura em aço e acabamentos arquitetônicos sediada em Toronto, Ontário, Canadá.',
  'Ricarti Drywall es una empresa familiar de drywall, aislamiento, estructura de acero y acabados arquitectónicos con sede en Toronto, Ontario, Canadá.',
  'Ricarti Drywall est une entreprise familiale de pose de gypse, d’isolation, d’ossature d’acier et de finition architecturale établie à Toronto, en Ontario, au Canada.',
  'Ricarti Drywall è un’azienda familiare di cartongesso, isolamento, orditure in acciaio e finiture architettoniche con sede a Toronto, Ontario, Canada.'),
 'Our privacy contact is Cris Ricarti, Founder &amp; Owner. You can reach him at <0>cris@ricartidrywall.ca</0> or (647) 482-1139.': (
  'O responsável pela privacidade é Cris Ricarti, fundador e proprietário. Você pode contatá-lo pelo e-mail <0>cris@ricartidrywall.ca</0> ou pelo telefone (647) 482-1139.',
  'El responsable de privacidad es Cris Ricarti, fundador y propietario. Puede comunicarse con él en <0>cris@ricartidrywall.ca</0> o al (647) 482-1139.',
  'Le responsable de la protection des renseignements personnels est Cris Ricarti, fondateur et propriétaire. Vous pouvez le joindre à <0>cris@ricartidrywall.ca</0> ou au 647 482-1139.',
  'Il referente per la privacy è Cris Ricarti, fondatore e titolare. Può contattarlo all’indirizzo <0>cris@ricartidrywall.ca</0> o al numero (647) 482-1139.'),
 '2. Information we collect': ('2. Dados que coletamos', '2. Información que recopilamos', '2. Renseignements que nous recueillons', '2. Dati che raccogliamo'),
 'When you request an estimate on our website, we collect what you enter in the form:': ('Quando você pede um orçamento no nosso site, coletamos o que você preenche no formulário:', 'Cuando solicita un presupuesto en nuestro sitio, recopilamos lo que usted ingresa en el formulario:', 'Lorsque vous demandez une soumission sur notre site, nous recueillons ce que vous inscrivez dans le formulaire :', 'Quando richiede un preventivo sul nostro sito, raccogliamo ciò che inserisce nel modulo:'),
 'Your enquiry also includes a few details about how you found us: the page you sent it from, the first page you visited, the website that referred you and any campaign tags in the link you followed. Your browser keeps these only for the current visit and deletes them when you close the tab.': (
  'A sua solicitação também inclui alguns detalhes sobre como você nos encontrou: a página de onde a enviou, a primeira página que visitou, o site que o indicou e eventuais marcadores de campanha no link que você seguiu. O seu navegador guarda esses dados apenas durante a visita atual e os apaga quando você fecha a aba.',
  'Su solicitud también incluye algunos detalles sobre cómo nos encontró: la página desde la que la envió, la primera página que visitó, el sitio que lo refirió y las etiquetas de campaña del enlace que siguió. Su navegador los guarda solo durante la visita actual y los elimina al cerrar la pestaña.',
  'Votre demande comprend aussi quelques détails sur la façon dont vous nous avez trouvés : la page d’où vous l’avez envoyée, la première page visitée, le site qui vous a dirigé vers nous et les éventuels paramètres de campagne du lien suivi. Votre navigateur les conserve uniquement pendant la visite en cours et les efface lorsque vous fermez l’onglet.',
  'La Sua richiesta include anche alcuni dettagli su come ci ha trovato: la pagina da cui l’ha inviata, la prima pagina visitata, il sito che L’ha indirizzata a noi e gli eventuali parametri di campagna del link seguito. Il Suo browser li conserva solo per la visita in corso e li cancella quando chiude la scheda.'),
 'The estimate form does not accept file uploads at this time. If you would like to share photos or drawings, you can email them to us after you receive your confirmation.': (
  'No momento, o formulário de orçamento não aceita o envio de arquivos. Se quiser compartilhar fotos ou plantas, você pode enviá-las por e-mail depois de receber a sua confirmação.',
  'Por ahora, el formulario de presupuesto no admite la carga de archivos. Si desea compartir fotos o planos, puede enviarlos por correo después de recibir su confirmación.',
  'Pour le moment, le formulaire de soumission n’accepte pas le téléversement de fichiers. Si vous souhaitez nous transmettre des photos ou des plans, vous pouvez nous les envoyer par courriel après avoir reçu votre confirmation.',
  'Al momento il modulo di preventivo non consente il caricamento di file. Se desidera condividere foto o disegni, può inviarceli via email dopo aver ricevuto la conferma.'),
 'When you email, call, text or message us, including on WhatsApp, Instagram, Facebook or LinkedIn, we receive the information you choose to share, including any photos, drawings or documents.': (
  'Quando você nos envia e-mail, liga, manda SMS ou mensagem, inclusive por WhatsApp, Instagram, Facebook ou LinkedIn, recebemos as informações que você decide compartilhar, incluindo fotos, plantas ou documentos.',
  'Cuando nos escribe, nos llama o nos envía un mensaje, incluso por WhatsApp, Instagram, Facebook o LinkedIn, recibimos la información que decide compartir, incluidas fotos, planos o documentos.',
  'Lorsque vous nous écrivez, nous appelez ou nous envoyez un texto ou un message, y compris sur WhatsApp, Instagram, Facebook ou LinkedIn, nous recevons les renseignements que vous choisissez de partager, y compris les photos, plans ou documents.',
  'Quando ci scrive, ci chiama o ci invia un messaggio, anche tramite WhatsApp, Instagram, Facebook o LinkedIn, riceviamo le informazioni che sceglie di condividere, compresi foto, disegni o documenti.'),
 'To protect the form from spam and abuse, we briefly use your IP address to limit repeated submissions, and we use Cloudflare Turnstile, a security check that analyses browser and device signals to tell people from automated programs. We do not keep your IP address in our enquiry records.': (
  'Para proteger o formulário contra spam e abusos, usamos brevemente o seu endereço IP para limitar envios repetidos e utilizamos o Cloudflare Turnstile, uma verificação de segurança que analisa sinais do navegador e do dispositivo para distinguir pessoas de programas automáticos. Não guardamos o seu endereço IP nos registros de solicitações.',
  'Para proteger el formulario del spam y el abuso, usamos brevemente su dirección IP para limitar los envíos repetidos y utilizamos Cloudflare Turnstile, una verificación de seguridad que analiza señales del navegador y del dispositivo para distinguir a las personas de los programas automáticos. No guardamos su dirección IP en los registros de solicitudes.',
  'Pour protéger le formulaire contre le pourriel et les abus, nous utilisons brièvement votre adresse IP afin de limiter les envois répétés, et nous utilisons Cloudflare Turnstile, une vérification de sécurité qui analyse des signaux du navigateur et de l’appareil pour distinguer les personnes des programmes automatisés. Nous ne conservons pas votre adresse IP dans nos dossiers de demandes.',
  'Per proteggere il modulo da spam e abusi, utilizziamo brevemente il Suo indirizzo IP per limitare gli invii ripetuti e usiamo Cloudflare Turnstile, un controllo di sicurezza che analizza segnali del browser e del dispositivo per distinguere le persone dai programmi automatici. Non conserviamo il Suo indirizzo IP nei registri delle richieste.'),
 'Our website does not use cookies, analytics or advertising trackers, and we never sell or rent your personal information.': (
  'O nosso site não usa cookies, ferramentas de análise nem rastreadores de publicidade, e nunca vendemos nem alugamos os seus dados pessoais.',
  'Nuestro sitio no usa cookies, herramientas de análisis ni rastreadores publicitarios, y nunca vendemos ni alquilamos sus datos personales.',
  'Notre site n’utilise ni témoins (cookies), ni outils d’analyse, ni traceurs publicitaires, et nous ne vendons ni ne louons jamais vos renseignements personnels.',
  'Il nostro sito non utilizza cookie, strumenti di analisi né tracciamenti pubblicitari, e non vendiamo né cediamo mai i Suoi dati personali.'),
 '3. How we use your information': ('3. Como usamos os seus dados', '3. Cómo usamos su información', '3. Comment nous utilisons vos renseignements', '3. Come utilizziamo i Suoi dati'),
 'We use your information only for these purposes or as required by law.': ('Usamos os seus dados apenas para essas finalidades ou quando exigido por lei.', 'Usamos su información solo para estos fines o cuando lo exige la ley.', 'Nous utilisons vos renseignements uniquement à ces fins ou lorsque la loi l’exige.', 'Utilizziamo i Suoi dati solo per queste finalità o quando richiesto dalla legge.'),
 '4. How enquiries are stored': ('4. Como as solicitações são guardadas', '4. Cómo se guardan las solicitudes', '4. Comment les demandes sont conservées', '4. Come vengono conservate le richieste'),
 'Your estimate request is not stored in a separate database. Our website’s secure server function checks it and passes it to our email provider, which delivers it to our business inbox and sends you a confirmation. Your enquiry is then kept in our business email, together with our correspondence with you. Our email provider keeps a record of delivered messages for a limited period, and our hosting provider keeps short-lived technical logs that contain only a reference number and the result, not the content of your enquiry.': (
  'O seu pedido de orçamento não é guardado em um banco de dados separado. A função de servidor segura do nosso site verifica o pedido e o repassa ao nosso serviço de e-mail, que o entrega na nossa caixa de entrada comercial e envia a você uma confirmação. A sua solicitação fica então guardada no nosso e-mail comercial, junto com a nossa correspondência com você. O nosso serviço de e-mail mantém um registro das mensagens entregues por um período limitado, e o nosso provedor de hospedagem mantém registros técnicos de curta duração que contêm apenas um número de referência e o resultado, não o conteúdo da sua solicitação.',
  'Su solicitud de presupuesto no se guarda en una base de datos separada. La función de servidor segura de nuestro sitio la verifica y la entrega a nuestro proveedor de correo, que la envía a nuestra bandeja de entrada comercial y le manda a usted una confirmación. Su solicitud queda guardada en nuestro correo comercial, junto con nuestra correspondencia con usted. Nuestro proveedor de correo conserva un registro de los mensajes entregados durante un período limitado, y nuestro proveedor de alojamiento conserva registros técnicos breves que solo contienen un número de referencia y el resultado, no el contenido de su solicitud.',
  'Votre demande de soumission n’est pas conservée dans une base de données distincte. La fonction serveur sécurisée de notre site la vérifie et la transmet à notre fournisseur de courriel, qui l’achemine vers notre boîte de réception professionnelle et vous envoie une confirmation. Votre demande est ensuite conservée dans notre messagerie professionnelle, avec notre correspondance avec vous. Notre fournisseur de courriel conserve un registre des messages livrés pendant une période limitée, et notre hébergeur conserve des journaux techniques de courte durée qui ne contiennent qu’un numéro de référence et le résultat, et non le contenu de votre demande.',
  'La Sua richiesta di preventivo non viene conservata in un database separato. La funzione server sicura del nostro sito la verifica e la trasmette al nostro fornitore email, che la recapita nella nostra casella aziendale e Le invia una conferma. La richiesta viene poi conservata nella nostra email aziendale, insieme alla nostra corrispondenza con Lei. Il nostro fornitore email conserva un registro dei messaggi consegnati per un periodo limitato e il nostro fornitore di hosting conserva registri tecnici di breve durata che contengono solo un numero di riferimento e l’esito, non il contenuto della richiesta.'),
 '5. Service providers': ('5. Fornecedores de serviços', '5. Proveedores de servicios', '5. Fournisseurs de services', '5. Fornitori di servizi'),
 'We share personal information only with companies that help us run our website and business, and only so they can provide their service to us:': (
  'Compartilhamos dados pessoais apenas com empresas que nos ajudam a operar o site e o negócio, e somente para que possam nos prestar o seu serviço:',
  'Compartimos datos personales solo con empresas que nos ayudan a operar nuestro sitio y nuestro negocio, y solo para que puedan prestarnos su servicio:',
  'Nous communiquons des renseignements personnels uniquement aux entreprises qui nous aident à exploiter notre site et notre entreprise, et seulement pour qu’elles puissent nous fournir leur service :',
  'Condividiamo dati personali solo con aziende che ci aiutano a gestire il sito e l’attività, e solo affinché possano fornirci il loro servizio:'),
 'We may also share information when required by law, or with professional advisors such as our accountant, who must keep it confidential.': (
  'Também podemos compartilhar informações quando exigido por lei, ou com consultores profissionais, como o nosso contador, que devem mantê-las em sigilo.',
  'También podemos compartir información cuando lo exige la ley, o con asesores profesionales como nuestro contador, que deben mantenerla en confidencialidad.',
  'Nous pouvons aussi communiquer des renseignements lorsque la loi l’exige, ou à des conseillers professionnels comme notre comptable, qui doivent en préserver la confidentialité.',
  'Possiamo inoltre condividere informazioni quando richiesto dalla legge, o con consulenti professionali come il nostro commercialista, tenuti alla riservatezza.'),
 'Our pages link to Instagram, Facebook, LinkedIn, WhatsApp and Google Maps. If you follow these links, those companies’ own privacy policies apply.': (
  'As nossas páginas têm links para Instagram, Facebook, LinkedIn, WhatsApp e Google Maps. Se você seguir esses links, valem as políticas de privacidade dessas empresas.',
  'Nuestras páginas enlazan a Instagram, Facebook, LinkedIn, WhatsApp y Google Maps. Si sigue esos enlaces, se aplican las políticas de privacidad de esas empresas.',
  'Nos pages contiennent des liens vers Instagram, Facebook, LinkedIn, WhatsApp et Google Maps. Si vous suivez ces liens, les politiques de confidentialité de ces entreprises s’appliquent.',
  'Le nostre pagine contengono link a Instagram, Facebook, LinkedIn, WhatsApp e Google Maps. Se segue questi link, si applicano le informative sulla privacy di tali aziende.'),
 '6. Information processed outside Canada': ('6. Dados tratados fora do Canadá', '6. Información tratada fuera de Canadá', '6. Renseignements traités à l’extérieur du Canada', '6. Dati trattati fuori dal Canada'),
 'Some of our service providers process information in the United States or in other countries. While it is there, it may be accessible to the courts, law enforcement and national security authorities of those countries. By submitting the form, you understand that your information may be processed outside Canada for the purposes described in this policy.': (
  'Alguns dos nossos fornecedores tratam dados nos Estados Unidos ou em outros países. Enquanto estiverem lá, podem ficar acessíveis aos tribunais, às autoridades policiais e de segurança nacional desses países. Ao enviar o formulário, você entende que os seus dados podem ser tratados fora do Canadá para as finalidades descritas nesta política.',
  'Algunos de nuestros proveedores tratan información en Estados Unidos o en otros países. Mientras esté allí, puede ser accesible para los tribunales y las autoridades policiales y de seguridad nacional de esos países. Al enviar el formulario, usted entiende que su información puede tratarse fuera de Canadá para los fines descritos en esta política.',
  'Certains de nos fournisseurs traitent des renseignements aux États-Unis ou dans d’autres pays. Pendant qu’ils s’y trouvent, ils peuvent être accessibles aux tribunaux, aux organismes d’application de la loi et aux autorités de sécurité nationale de ces pays. En soumettant le formulaire, vous comprenez que vos renseignements peuvent être traités à l’extérieur du Canada aux fins décrites dans la présente politique.',
  'Alcuni dei nostri fornitori trattano dati negli Stati Uniti o in altri Paesi. Mentre si trovano lì, possono essere accessibili ai tribunali, alle forze dell’ordine e alle autorità di sicurezza nazionale di tali Paesi. Inviando il modulo, prende atto che i Suoi dati possono essere trattati fuori dal Canada per le finalità descritte in questa informativa.'),
 '7. How long we keep it': ('7. Por quanto tempo guardamos', '7. Cuánto tiempo la conservamos', '7. Durée de conservation', '7. Per quanto tempo li conserviamo'),
 '8. How we protect it': ('8. Como protegemos os dados', '8. Cómo la protegemos', '8. Comment nous les protégeons', '8. Come li proteggiamo'),
 'Our website uses encrypted connections (HTTPS) throughout. Enquiries pass through our own secured server function, and our access keys are kept in encrypted settings, never in the website code. Only the owner and the people who need your enquiry to prepare your estimate can access it. No method of transmission or storage is completely secure, but we take reasonable steps to protect your information.': (
  'O nosso site usa conexões criptografadas (HTTPS) em todas as páginas. As solicitações passam pela nossa própria função de servidor protegida, e as nossas chaves de acesso ficam em configurações criptografadas, nunca no código do site. Somente o proprietário e as pessoas que precisam da sua solicitação para preparar o orçamento têm acesso a ela. Nenhum método de transmissão ou armazenamento é totalmente seguro, mas adotamos medidas razoáveis para proteger os seus dados.',
  'Nuestro sitio usa conexiones cifradas (HTTPS) en todas sus páginas. Las solicitudes pasan por nuestra propia función de servidor protegida, y nuestras claves de acceso se guardan en configuraciones cifradas, nunca en el código del sitio. Solo el propietario y las personas que necesitan su solicitud para preparar el presupuesto pueden acceder a ella. Ningún método de transmisión o almacenamiento es totalmente seguro, pero tomamos medidas razonables para proteger su información.',
  'Notre site utilise des connexions chiffrées (HTTPS) partout. Les demandes passent par notre propre fonction serveur sécurisée, et nos clés d’accès sont conservées dans des paramètres chiffrés, jamais dans le code du site. Seuls le propriétaire et les personnes qui ont besoin de votre demande pour préparer la soumission y ont accès. Aucune méthode de transmission ou de stockage n’est entièrement sûre, mais nous prenons des mesures raisonnables pour protéger vos renseignements.',
  'Il nostro sito utilizza connessioni cifrate (HTTPS) ovunque. Le richieste passano attraverso la nostra funzione server protetta e le nostre chiavi di accesso sono conservate in impostazioni cifrate, mai nel codice del sito. Solo il titolare e le persone che hanno bisogno della richiesta per preparare il preventivo possono accedervi. Nessun metodo di trasmissione o conservazione è completamente sicuro, ma adottiamo misure ragionevoli per proteggere i Suoi dati.'),
 '9. Your choices and rights': ('9. As suas escolhas e direitos', '9. Sus opciones y derechos', '9. Vos choix et vos droits', '9. Le Sue scelte e i Suoi diritti'),
 'You can ask us at any time to:': ('Você pode nos pedir, a qualquer momento, que:', 'Puede pedirnos en cualquier momento que:', 'Vous pouvez en tout temps nous demander de :', 'Può chiederci in qualsiasi momento di:'),
 'Email <0>cris@ricartidrywall.ca</0> and we will reply within 30 days. If you are not satisfied with our answer, you can contact the Office of the Privacy Commissioner of Canada at <1>priv.gc.ca</1>.': (
  'Escreva para <0>cris@ricartidrywall.ca</0> e responderemos em até 30 dias. Se não ficar satisfeito com a nossa resposta, você pode contatar o Comissariado de Privacidade do Canadá em <1>priv.gc.ca</1>.',
  'Escriba a <0>cris@ricartidrywall.ca</0> y le responderemos en un plazo de 30 días. Si no queda satisfecho con nuestra respuesta, puede comunicarse con la Oficina del Comisionado de Privacidad de Canadá en <1>priv.gc.ca</1>.',
  'Écrivez à <0>cris@ricartidrywall.ca</0> et nous vous répondrons dans un délai de 30 jours. Si notre réponse ne vous satisfait pas, vous pouvez communiquer avec le Commissariat à la protection de la vie privée du Canada à <1>priv.gc.ca</1>.',
  'Scriva a <0>cris@ricartidrywall.ca</0> e Le risponderemo entro 30 giorni. Se non è soddisfatto della nostra risposta, può rivolgersi all’Ufficio del Commissario per la privacy del Canada su <1>priv.gc.ca</1>.'),
 '10. Children': ('10. Menores de idade', '10. Menores de edad', '10. Enfants', '10. Minori'),
 'Our services are for property owners, builders and contractors. We do not knowingly collect information from anyone under 18.': (
  'Os nossos serviços se destinam a proprietários, construtoras e empreiteiros. Não coletamos intencionalmente dados de menores de 18 anos.',
  'Nuestros servicios están dirigidos a propietarios, constructoras y contratistas. No recopilamos intencionalmente información de menores de 18 años.',
  'Nos services s’adressent aux propriétaires, aux constructeurs et aux entrepreneurs. Nous ne recueillons pas sciemment de renseignements sur des personnes de moins de 18 ans.',
  'I nostri servizi sono rivolti a proprietari, imprese e appaltatori. Non raccogliamo consapevolmente dati di persone con meno di 18 anni.'),
 '11. Changes to this policy': ('11. Alterações nesta política', '11. Cambios en esta política', '11. Modifications de la présente politique', '11. Modifiche a questa informativa'),
 'We may update this policy when our website or services change. The current version is always on this page, with its effective date.': (
  'Podemos atualizar esta política quando o nosso site ou os nossos serviços mudarem. A versão atual está sempre nesta página, com a data de vigência.',
  'Podemos actualizar esta política cuando cambien nuestro sitio o nuestros servicios. La versión vigente está siempre en esta página, con su fecha de entrada en vigor.',
  'Nous pouvons mettre à jour cette politique lorsque notre site ou nos services changent. La version en vigueur figure toujours sur cette page, avec sa date d’entrée en vigueur.',
  'Possiamo aggiornare questa informativa quando il nostro sito o i nostri servizi cambiano. La versione in vigore è sempre su questa pagina, con la relativa data.'),
 '12. Contact us': ('12. Fale conosco', '12. Contáctenos', '12. Nous joindre', '12. Contatti'),
 'Ricarti Drywall<0/>56 Hartley Ave, York, ON M6E 4E8<1/><2>cris@ricartidrywall.ca</2> · (647) 482-1139': (
  'Ricarti Drywall<0/>56 Hartley Ave, York, ON M6E 4E8<1/><2>cris@ricartidrywall.ca</2> · (647) 482-1139',
  'Ricarti Drywall<0/>56 Hartley Ave, York, ON M6E 4E8<1/><2>cris@ricartidrywall.ca</2> · (647) 482-1139',
  'Ricarti Drywall<0/>56 Hartley Ave, York (Ontario) M6E 4E8<1/><2>cris@ricartidrywall.ca</2> · 647 482-1139',
  'Ricarti Drywall<0/>56 Hartley Ave, York, ON M6E 4E8<1/><2>cris@ricartidrywall.ca</2> · (647) 482-1139'),
 'Translations of this policy are provided for convenience. If a translation differs from the English version, the English version applies.': (
  'As traduções desta política são oferecidas por conveniência. Se uma tradução divergir da versão em inglês, prevalece a versão em inglês.',
  'Las traducciones de esta política se ofrecen por conveniencia. Si una traducción difiere de la versión en inglés, prevalece la versión en inglés.',
  'Les traductions de cette politique sont fournies pour plus de commodité. En cas de divergence avec la version anglaise, la version anglaise prévaut.',
  'Le traduzioni di questa informativa sono fornite per comodità. In caso di differenze rispetto alla versione inglese, prevale la versione inglese.'),
 '<0>Privacy</0>' + P71: ('<0>Privacidade</0>' + P71, '<0>Privacidad</0>' + P71, '<0>Confidentialité</0>' + P71, '<0>Privacy</0>' + P71),
 'Privacy Policy | Ricarti Drywall': ('Política de privacidade | Ricarti Drywall', 'Política de privacidad | Ricarti Drywall', 'Politique de confidentialité | Ricarti Drywall', 'Informativa sulla privacy | Ricarti Drywall'),
 'How Ricarti Drywall collects, uses and protects the personal information you share through our website and when you contact us.': (
  'Como a Ricarti Drywall coleta, usa e protege os dados pessoais que você compartilha pelo nosso site e quando entra em contato conosco.',
  'Cómo Ricarti Drywall recopila, usa y protege los datos personales que usted comparte a través de nuestro sitio y cuando se comunica con nosotros.',
  'Comment Ricarti Drywall recueille, utilise et protège les renseignements personnels que vous transmettez par notre site et lorsque vous communiquez avec nous.',
  'Come Ricarti Drywall raccoglie, utilizza e protegge i dati personali che condivide tramite il nostro sito e quando ci contatta.'),
}

def run():
    for i, l in enumerate(('pt', 'es', 'fr', 'it')):
        f = os.path.join(HERE, 'tm_%s.json' % l); t = json.load(open(f))
        for en, tr in T.items():
            t['segments'][en] = tr[i]
            if '<0>' not in en and '<0/>' not in en:
                t['attrs'][en] = tr[i]
        json.dump(t, open(f, 'w'), ensure_ascii=False, indent=1)

if __name__ == '__main__':
    run(); print(len(T), 'entries')
