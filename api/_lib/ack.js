// Customer acknowledgement email in the visitor's language (EN, PT, ES, FR, IT).
// Task 010 (deliverability): brand in the subject, a personalised summary of what the customer asked for, an invitation
// to reply with more details, a discreet safe-sender note and a company identification footer. Still lightweight:
// no images (HTML wordmark unless RD_EMAIL_LOGO_URL is set), no tracking, no hidden preheader, no links, and a
// plain-text alternative. Free text typed by the visitor (project notes) is NOT echoed back, so the form cannot be
// used to send arbitrary content to third parties; the location is echoed only when short and link-free.
// The slogan stays in English in every language. Replies go to the office mailbox (Reply-To).
import { C, SANS, SERIF, esc, layout, paragraph, sectionTitle, rows } from './brand.js';

export const COMPANY = {
  name: 'Ricarti Drywall',
  line: 'Drywall · Insulation · Steel Framing · Architectural Finishing',
  city: 'Toronto, Ontario, Canada',
  phone: '(647) 482-1139',
  email: 'cris@ricartidrywall.ca',
  web: 'ricartidrywall.ca',
};

const SVC = {
  'en-CA': { insulation: 'Insulation & spray foam', 'drywall-installation': 'Drywall installation', 'taping-finishing': 'Taping & finishing (Level 4 / Level 5)',
    'architectural-finishing': 'Architectural details', soundproofing: 'Soundproofing', 'metal-stud-framing': 'Metal stud framing',
    'popcorn-ceiling': 'Popcorn ceiling removal', repairs: 'Repairs & plaster' },
  'pt-BR': { insulation: 'Isolamento e espuma projetada', 'drywall-installation': 'Instalação de drywall', 'taping-finishing': 'Tratamento de juntas e acabamento (Nível 4 / Nível 5)',
    'architectural-finishing': 'Detalhes arquitetônicos', soundproofing: 'Isolamento acústico', 'metal-stud-framing': 'Estrutura em perfis de aço',
    'popcorn-ceiling': 'Remoção de teto texturizado (popcorn)', repairs: 'Reparos e reboco' },
  'es-419': { insulation: 'Aislamiento y espuma en aerosol', 'drywall-installation': 'Instalación de drywall', 'taping-finishing': 'Encintado y acabado (Nivel 4 / Nivel 5)',
    'architectural-finishing': 'Detalles arquitectónicos', soundproofing: 'Insonorización', 'metal-stud-framing': 'Estructura de perfiles metálicos',
    'popcorn-ceiling': 'Retiro de techos de popcorn', repairs: 'Reparaciones y yeso' },
  'fr-CA': { insulation: 'Isolation et mousse giclée', 'drywall-installation': 'Pose de gypse', 'taping-finishing': 'Joints et finition (niveau 4 / niveau 5)',
    'architectural-finishing': 'Détails architecturaux', soundproofing: 'Insonorisation', 'metal-stud-framing': 'Colombages métalliques',
    'popcorn-ceiling': 'Enlèvement de plafonds à « pop corn »', repairs: 'Réparations et plâtre' },
  'it-IT': { insulation: 'Isolamento e schiuma a spruzzo', 'drywall-installation': 'Installazione di cartongesso', 'taping-finishing': 'Stuccatura e finitura (Livello 4 / Livello 5)',
    'architectural-finishing': 'Dettagli architettonici', soundproofing: 'Insonorizzazione', 'metal-stud-framing': 'Orditure metalliche',
    'popcorn-ceiling': 'Rimozione di soffitti a "popcorn"', repairs: 'Riparazioni e intonaco' },
};

const TL = {
  'en-CA': { asap: 'As soon as possible', '1-3-months': 'In 1–3 months', '3-6-months': 'In 3–6 months', flexible: 'Flexible', 'not-sure': 'Not sure yet',
    'under-1-month': 'Board-ready within a month', '6-12-months': 'In 6–12 months', tender: 'Pricing for a tender', 'not-scheduled': 'Not scheduled yet' },
  'pt-BR': { asap: 'O quanto antes', '1-3-months': 'Em 1 a 3 meses', '3-6-months': 'Em 3 a 6 meses', flexible: 'Flexível', 'not-sure': 'Ainda não sei',
    'under-1-month': 'Pronto para drywall em até um mês', '6-12-months': 'Em 6 a 12 meses', tender: 'Orçamento para concorrência', 'not-scheduled': 'Ainda sem data' },
  'es-419': { asap: 'Lo antes posible', '1-3-months': 'En 1–3 meses', '3-6-months': 'En 3–6 meses', flexible: 'Flexible', 'not-sure': 'Aún no lo sé',
    'under-1-month': 'Listo para placas en menos de un mes', '6-12-months': 'En 6–12 meses', tender: 'Cotización para una licitación', 'not-scheduled': 'Aún sin fecha' },
  'fr-CA': { asap: 'Dès que possible', '1-3-months': 'Dans 1 à 3 mois', '3-6-months': 'Dans 3 à 6 mois', flexible: 'Flexible', 'not-sure': 'Je ne sais pas encore',
    'under-1-month': 'Prêt-au-gypse d’ici un mois', '6-12-months': 'Dans 6 à 12 mois', tender: 'Prix pour un appel d’offres', 'not-scheduled': 'Pas encore planifié' },
  'it-IT': { asap: 'Il prima possibile', '1-3-months': 'Tra 1–3 mesi', '3-6-months': 'Tra 3–6 mesi', flexible: 'Flessibile', 'not-sure': 'Non lo so ancora',
    'under-1-month': 'Pronto per le lastre entro un mese', '6-12-months': 'Tra 6–12 mesi', tender: 'Prezzi per una gara d’appalto', 'not-scheduled': 'Non ancora programmato' },
};

const PT = {
  'en-CA': { 'custom-home': 'Custom home', 'detached-homes': 'Detached homes', 'semi-detached': 'Semi-detached homes', 'townhouse-block': 'Townhouse block',
    'low-rise-multi': 'Low-rise multi-unit', 'addition-renovation': 'Addition or renovation', 'commercial-interior': 'Commercial interior', other: 'Other' },
  'pt-BR': { 'custom-home': 'Casa sob medida', 'detached-homes': 'Casas isoladas', 'semi-detached': 'Casas geminadas', 'townhouse-block': 'Bloco de townhouses',
    'low-rise-multi': 'Multifamiliar de baixa altura', 'addition-renovation': 'Ampliação ou reforma', 'commercial-interior': 'Interior comercial', other: 'Outro' },
  'es-419': { 'custom-home': 'Casa a medida', 'detached-homes': 'Casas unifamiliares', 'semi-detached': 'Casas dúplex (pareadas)', 'townhouse-block': 'Bloque de townhouses',
    'low-rise-multi': 'Multifamiliar de baja altura', 'addition-renovation': 'Ampliación o renovación', 'commercial-interior': 'Interior comercial', other: 'Otro' },
  'fr-CA': { 'custom-home': 'Maison sur mesure', 'detached-homes': 'Maisons individuelles', 'semi-detached': 'Maisons jumelées', 'townhouse-block': 'Bloc de maisons en rangée',
    'low-rise-multi': 'Multilogement de faible hauteur', 'addition-renovation': 'Agrandissement ou rénovation', 'commercial-interior': 'Intérieur commercial', other: 'Autre' },
  'it-IT': { 'custom-home': 'Casa su misura', 'detached-homes': 'Case unifamiliari', 'semi-detached': 'Case bifamiliari', 'townhouse-block': 'Blocco di villette a schiera',
    'low-rise-multi': 'Edificio plurifamiliare basso', 'addition-renovation': 'Ampliamento o ristrutturazione', 'commercial-interior': 'Interno commerciale', other: 'Altro' },
};

const T = {
  'en-CA': {
    subject: 'Ricarti Drywall — we received your estimate request ({ref})',
    hello: 'Hello {name},',
    thanks: 'Thank you for contacting Ricarti Drywall. Your estimate request has arrived safely and is now with our team.',
    refLabel: 'Your reference',
    summary: 'Your request',
    k: { type: 'Enquiry', company: 'Company', ptype: 'Project type', location: 'Location', timeline: 'Timeline', services: 'Services', files: 'Files received' },
    who: { homeowner: 'Homeowner', builder: 'Builder or contractor' },
    noSvc: 'To be discussed',
    next: 'We will review the details and reply personally to this email address.',
    reply: 'Have measurements, drawings or photos to add? Simply reply to this email and keep the reference in the subject line. Your reply comes straight to our office.',
    safe: 'To make sure our reply reaches your inbox, you may add {email} to your contacts.',
    auto: 'This automatic confirmation was sent because a request was submitted on ricartidrywall.ca with this email address. If it was not you, no action is needed.',
    insured: 'WSIB registered · $5M commercial general liability',
  },
  'pt-BR': {
    subject: 'Ricarti Drywall — recebemos seu pedido de orçamento ({ref})',
    hello: 'Olá, {name},',
    thanks: 'Obrigado por entrar em contato com a Ricarti Drywall. Seu pedido de orçamento chegou com segurança e já está com a nossa equipe.',
    refLabel: 'Sua referência',
    summary: 'Seu pedido',
    k: { type: 'Solicitação', company: 'Empresa', ptype: 'Tipo de projeto', location: 'Local', timeline: 'Prazo', services: 'Serviços', files: 'Arquivos recebidos' },
    who: { homeowner: 'Proprietário', builder: 'Construtora ou empreiteiro' },
    noSvc: 'A definir',
    next: 'Vamos analisar os detalhes e responder pessoalmente para este endereço de e-mail.',
    reply: 'Tem medidas, plantas ou fotos para acrescentar? Basta responder a este e-mail mantendo a referência no assunto. Sua resposta chega diretamente ao nosso escritório.',
    safe: 'Para garantir que nossa resposta chegue à sua caixa de entrada, você pode adicionar {email} aos seus contatos.',
    auto: 'Esta confirmação automática foi enviada porque um pedido foi feito em ricartidrywall.ca com este endereço de e-mail. Se não foi você, nenhuma ação é necessária.',
    insured: 'Registrada no WSIB · seguro de responsabilidade civil geral de CAD $5 milhões',
  },
  'es-419': {
    subject: 'Ricarti Drywall — recibimos su solicitud de presupuesto ({ref})',
    hello: 'Hola, {name}:',
    thanks: 'Gracias por comunicarse con Ricarti Drywall. Su solicitud de presupuesto llegó correctamente y ya está con nuestro equipo.',
    refLabel: 'Su referencia',
    summary: 'Su solicitud',
    k: { type: 'Solicitud', company: 'Empresa', ptype: 'Tipo de proyecto', location: 'Ubicación', timeline: 'Plazo', services: 'Servicios', files: 'Archivos recibidos' },
    who: { homeowner: 'Propietario', builder: 'Constructora o contratista' },
    noSvc: 'Por definir',
    next: 'Revisaremos los detalles y le responderemos personalmente a esta dirección de correo electrónico.',
    reply: '¿Tiene medidas, planos o fotos para agregar? Simplemente responda a este correo y conserve la referencia en el asunto. Su respuesta llega directamente a nuestra oficina.',
    safe: 'Para asegurarse de que nuestra respuesta llegue a su bandeja de entrada, puede agregar {email} a sus contactos.',
    auto: 'Esta confirmación automática se envió porque se presentó una solicitud en ricartidrywall.ca con esta dirección de correo. Si no fue usted, no necesita hacer nada.',
    insured: 'Registrada en el WSIB · seguro de responsabilidad civil general de CAD $5 millones',
  },
  'fr-CA': {
    subject: 'Ricarti Drywall — nous avons reçu votre demande de soumission ({ref})',
    hello: 'Bonjour {name},',
    thanks: 'Merci d’avoir communiqué avec Ricarti Drywall. Votre demande de soumission nous est bien parvenue et a été transmise à notre équipe.',
    refLabel: 'Votre référence',
    summary: 'Votre demande',
    k: { type: 'Demande', company: 'Entreprise', ptype: 'Type de projet', location: 'Emplacement', timeline: 'Échéancier', services: 'Services', files: 'Fichiers reçus' },
    who: { homeowner: 'Propriétaire', builder: 'Constructeur ou entrepreneur' },
    noSvc: 'À préciser',
    next: 'Nous examinerons les détails et vous répondrons personnellement à cette adresse courriel.',
    reply: 'Vous avez des mesures, des plans ou des photos à ajouter? Répondez simplement à ce courriel en conservant la référence dans l’objet. Votre réponse arrive directement à notre bureau.',
    safe: 'Pour que notre réponse arrive bien dans votre boîte de réception, vous pouvez ajouter {email} à vos contacts.',
    auto: 'Cette confirmation automatique a été envoyée parce qu’une demande a été soumise sur ricartidrywall.ca avec cette adresse courriel. Si ce n’était pas vous, aucune action n’est requise.',
    insured: 'Inscrite à la CSPAAT (WSIB) · assurance responsabilité civile générale de 5 M$ CA',
  },
  'it-IT': {
    subject: 'Ricarti Drywall — abbiamo ricevuto la Sua richiesta di preventivo ({ref})',
    hello: 'Gentile {name},',
    thanks: 'grazie per aver contattato Ricarti Drywall. La Sua richiesta di preventivo è arrivata correttamente ed è ora presso il nostro team.',
    refLabel: 'Il Suo riferimento',
    summary: 'La Sua richiesta',
    k: { type: 'Richiesta', company: 'Azienda', ptype: 'Tipo di progetto', location: 'Località', timeline: 'Tempistica', services: 'Servizi', files: 'File ricevuti' },
    who: { homeowner: 'Proprietario', builder: 'Impresa o appaltatore' },
    noSvc: 'Da definire',
    next: 'Esamineremo i dettagli e Le risponderemo personalmente a questo indirizzo email.',
    reply: 'Ha misure, disegni o foto da aggiungere? Risponda semplicemente a questa email mantenendo il riferimento nell’oggetto. La Sua risposta arriva direttamente al nostro ufficio.',
    safe: 'Per essere certo che la nostra risposta arrivi nella posta in arrivo, può aggiungere {email} ai Suoi contatti.',
    auto: 'Questa conferma automatica è stata inviata perché su ricartidrywall.ca è stata inviata una richiesta con questo indirizzo email. Se non è stato Lei, non è necessaria alcuna azione.',
    insured: 'Iscritta al WSIB · assicurazione di responsabilità civile generale di CAD $5 milioni',
  },
};

// Location text is visitor-typed: echo it only when short and free of links/markup, otherwise leave it out.
function safeLocation(raw) {
  const s = String(raw || '').replace(/\s+/g, ' ').trim();
  if (!s || s.length > 80) return '';
  if (/https?:|www\.|\.(com|net|org|ru|xyz|info|io|co)\b|[<>@]/i.test(s)) return '';
  return s;
}

export function buildAck(rec) {
  const L = T[rec.preferred_language] ? rec.preferred_language : 'en-CA';
  const t = T[L];
  const name = String(rec.contact.name || '').trim().split(/\s+/)[0].slice(0, 40);
  const fill = (s) => s.replace('{ref}', rec.id).replace('{name}', name).replace('{email}', COMPANY.email);
  const hello = fill(t.hello);
  const lang = L.slice(0, 2);
  const builder = rec.customer_type === 'builder';
  const services = (rec.services || []).map((s) => SVC[L][s]).filter(Boolean);
  const loc = safeLocation(rec.project && rec.project.location && (rec.project.location.raw != null ? rec.project.location.raw : rec.project.location));
  const files = Array.isArray(rec.attachments) ? rec.attachments.length : 0;
  const summary = [
    [t.k.type, t.who[builder ? 'builder' : 'homeowner']],
    builder && rec.contact.company ? [t.k.company, String(rec.contact.company).slice(0, 80)] : null,
    builder && rec.project.type ? [t.k.ptype, PT[L][rec.project.type] || ''] : null,
    loc ? [t.k.location, loc] : null,
    rec.project.timeline ? [t.k.timeline, TL[L][rec.project.timeline] || ''] : null,
    [t.k.services, services.length ? services.join('\n') : t.noSvc],
    files ? [t.k.files, String(files)] : null,
  ].filter(Boolean);

  let h = '<tr><td style="padding:34px 32px 0 32px"><p style="margin:0;font-family:' + SERIF + ';font-size:24px;line-height:30px;color:' + C.ink + '">' + esc(hello) + '</p></td></tr>';
  h += paragraph(esc(fill(t.thanks)), { pad: '16px 32px 0 32px' });
  h += '<tr><td style="padding:22px 32px 0 32px"><table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr>'
    + '<td bgcolor="#FFFFFF" style="background:#FFFFFF;border:1px solid ' + C.line + ';border-left:3px solid ' + C.bronze + ';padding:14px 20px">'
    + '<p style="margin:0 0 4px 0;font-family:' + SANS + ';font-size:11px;letter-spacing:2px;text-transform:uppercase;color:' + C.bronze + ';font-weight:bold">' + esc(t.refLabel) + '</p>'
    + '<p class="rd-ref" style="margin:0;font-family:' + SERIF + ';font-size:22px;line-height:28px;color:' + C.ink + '">' + esc(rec.id) + '</p></td></tr></table></td></tr>';
  h += sectionTitle(t.summary);
  h += rows(summary);
  h += paragraph(esc(t.next), { pad: '24px 32px 0 32px' });
  h += paragraph(esc(t.reply));
  h += paragraph(esc(fill(t.safe)), { pad: '18px 32px 0 32px', size: 13, lh: 19, color: C.stone });

  const contact = [COMPANY.line, COMPANY.city, COMPANY.phone + ' · ' + COMPANY.email + ' · ' + COMPANY.web, t.insured];
  const html = layout({ lang, title: fill(t.subject), preheader: '', body: h, contact, footerNote: esc(t.auto) });

  const text = [
    hello, '', fill(t.thanks), '',
    t.refLabel.toUpperCase() + ': ' + rec.id, '',
    t.summary.toUpperCase(),
    ...summary.map(([k, v]) => k + ': ' + String(v).replace(/\n/g, ', ')), '',
    t.next, '', t.reply, '', fill(t.safe), '',
    '—', 'RICARTI DRYWALL', 'Perfection Starts Here!', ...contact, '', t.auto,
  ].join('\n');
  return { subject: fill(t.subject), html, text };
}
