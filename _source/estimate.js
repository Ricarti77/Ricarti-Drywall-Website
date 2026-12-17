/* Ricarti Drywall — estimate form (Task 010). Two paths, private uploads, verified delivery. No CRM connection. */
(function () {
  var form = document.getElementById('rd-form'); if (!form) return;
  var T0 = Date.now(), LANG = document.documentElement.lang || 'en-CA', LG = LANG.slice(0, 2);
  var T = {
    en: { req: 'Please fill in this field.', email: 'Please enter a valid email address, for example name@example.com.', phone: 'Please enter a valid phone number.',
      check: 'Please check the highlighted fields.', type: 'File type not accepted. Use PDF, DWG, DXF, JPG, PNG, HEIC, MP4, MOV, DOCX, XLSX or CSV.', size: 'This file is larger than %m, the limit for this type.',
      many: 'You can attach up to %n files.', total: 'The files add up to more than 1 GB. Please send fewer or smaller files.', dup: 'This file is already in the list.', empty: 'This file is empty.',
      remove: 'Remove', ready: 'Ready', waiting: 'Will not be uploaded', uploading: 'Uploading… %p%', uploaded: 'Uploaded', upfail: 'Upload failed',
      upmsg: 'Uploading file %i of %n…', sending: 'Sending your enquiry…', upErr: '“%f” could not be uploaded.', sendErr: 'We could not send your enquiry.', captcha: 'Please complete the security check just above the button, then send again.', netErr: 'The connection was interrupted.', unk: 'We could not confirm that your enquiry arrived (reference %r).',
      files: '%n file(s) received in private storage.', removed: '%f removed.', added: '%n file(s) added.',
      videos: 'You can attach up to %n videos.', rejected: '“%f” was refused: its content does not match its file type.', daily: 'Daily upload limit reached. Remaining files can be emailed after you send this form.', resuming: 'Connection lost. Resuming “%f”…' },
    pt: { req: 'Preencha este campo.', email: 'Informe um e-mail válido, por exemplo nome@exemplo.com.', phone: 'Informe um telefone válido.',
      check: 'Verifique os campos destacados.', type: 'Tipo de arquivo não aceito. Use PDF, DWG, DXF, JPG, PNG, HEIC, MP4, MOV, DOCX, XLSX ou CSV.', size: 'Este arquivo tem mais de %m, o limite para este tipo.',
      many: 'Você pode anexar até %n arquivos.', total: 'Os arquivos somam mais de 1 GB. Envie menos arquivos ou arquivos menores.', dup: 'Este arquivo já está na lista.', empty: 'Este arquivo está vazio.',
      remove: 'Remover', ready: 'Pronto', waiting: 'Não será enviado', uploading: 'Enviando… %p%', uploaded: 'Enviado', upfail: 'Falha no envio',
      upmsg: 'Enviando arquivo %i de %n…', sending: 'Enviando sua solicitação…', upErr: 'Não foi possível enviar “%f”.', sendErr: 'Não foi possível enviar sua solicitação.', captcha: 'Conclua a verificação de segurança logo acima do botão e envie novamente.', netErr: 'A conexão foi interrompida.', unk: 'Não conseguimos confirmar se a sua solicitação chegou (referência %r).',
      files: '%n arquivo(s) recebido(s) em armazenamento privado.', removed: '%f removido.', added: '%n arquivo(s) adicionado(s).',
      videos: 'Você pode anexar até %n vídeos.', rejected: '“%f” foi recusado: o conteúdo não corresponde ao tipo de arquivo.', daily: 'Limite diário de envio atingido. Os arquivos restantes podem ser enviados por e-mail depois deste formulário.', resuming: 'Conexão perdida. Retomando “%f”…' },
    es: { req: 'Complete este campo.', email: 'Ingrese un correo electrónico válido, por ejemplo nombre@ejemplo.com.', phone: 'Ingrese un número de teléfono válido.',
      check: 'Revise los campos resaltados.', type: 'Tipo de archivo no aceptado. Use PDF, DWG, DXF, JPG, PNG, HEIC, MP4, MOV, DOCX, XLSX o CSV.', size: 'Este archivo supera %m, el límite para este tipo.',
      many: 'Puede adjuntar hasta %n archivos.', total: 'Los archivos suman más de 1 GB. Envíe menos archivos o archivos más pequeños.', dup: 'Este archivo ya está en la lista.', empty: 'Este archivo está vacío.',
      remove: 'Quitar', ready: 'Listo', waiting: 'No se subirá', uploading: 'Subiendo… %p%', uploaded: 'Subido', upfail: 'Error al subir',
      upmsg: 'Subiendo archivo %i de %n…', sending: 'Enviando su solicitud…', upErr: 'No se pudo subir “%f”.', sendErr: 'No pudimos enviar su solicitud.', captcha: 'Complete la verificación de seguridad justo encima del botón y vuelva a enviar.', netErr: 'Se interrumpió la conexión.', unk: 'No pudimos confirmar si su solicitud llegó (referencia %r).',
      files: '%n archivo(s) recibido(s) en almacenamiento privado.', removed: '%f quitado.', added: '%n archivo(s) agregado(s).',
      videos: 'Puede adjuntar hasta %n videos.', rejected: '“%f” fue rechazado: su contenido no coincide con el tipo de archivo.', daily: 'Se alcanzó el límite diario de subida. Puede enviar los archivos restantes por correo después de este formulario.', resuming: 'Se perdió la conexión. Reanudando “%f”…' },
    fr: { req: 'Veuillez remplir ce champ.', email: 'Veuillez entrer une adresse courriel valide, par exemple nom@exemple.com.', phone: 'Veuillez entrer un numéro de téléphone valide.',
      check: 'Veuillez vérifier les champs indiqués.', type: 'Type de fichier non accepté. Utilisez PDF, DWG, DXF, JPG, PNG, HEIC, MP4, MOV, DOCX, XLSX ou CSV.', size: 'Ce fichier dépasse %m, la limite pour ce type.',
      many: 'Vous pouvez joindre jusqu’à %n fichiers.', total: 'Les fichiers dépassent 1 Go au total. Envoyez moins de fichiers ou des fichiers plus légers.', dup: 'Ce fichier est déjà dans la liste.', empty: 'Ce fichier est vide.',
      remove: 'Retirer', ready: 'Prêt', waiting: 'Ne sera pas téléversé', uploading: 'Téléversement… %p %', uploaded: 'Téléversé', upfail: 'Échec du téléversement',
      upmsg: 'Téléversement du fichier %i sur %n…', sending: 'Envoi de votre demande…', upErr: 'Impossible de téléverser « %f ».', sendErr: 'Nous n’avons pas pu envoyer votre demande.', captcha: 'Veuillez effectuer la vérification de sécurité juste au-dessus du bouton, puis renvoyer.', netErr: 'La connexion a été interrompue.', unk: 'Nous n’avons pas pu confirmer la réception de votre demande (référence %r).',
      files: '%n fichier(s) reçu(s) en stockage privé.', removed: '%f retiré.', added: '%n fichier(s) ajouté(s).',
      videos: 'Vous pouvez joindre jusqu’à %n vidéos.', rejected: '« %f » a été refusé : son contenu ne correspond pas à son type.', daily: 'Limite quotidienne de téléversement atteinte. Les autres fichiers pourront être envoyés par courriel après ce formulaire.', resuming: 'Connexion perdue. Reprise de « %f »…' },
    it: { req: 'Compilate questo campo.', email: 'Inserite un indirizzo email valido, ad esempio nome@esempio.com.', phone: 'Inserite un numero di telefono valido.',
      check: 'Controllate i campi evidenziati.', type: 'Tipo di file non accettato. Usate PDF, DWG, DXF, JPG, PNG, HEIC, MP4, MOV, DOCX, XLSX o CSV.', size: 'Questo file supera %m, il limite per questo tipo.',
      many: 'Potete allegare fino a %n file.', total: 'I file superano in totale 1 GB. Inviate meno file o file più leggeri.', dup: 'Questo file è già nell’elenco.', empty: 'Questo file è vuoto.',
      remove: 'Rimuovi', ready: 'Pronto', waiting: 'Non verrà caricato', uploading: 'Caricamento… %p%', uploaded: 'Caricato', upfail: 'Caricamento non riuscito',
      upmsg: 'Caricamento del file %i di %n…', sending: 'Invio della richiesta…', upErr: 'Impossibile caricare “%f”.', sendErr: 'Non è stato possibile inviare la richiesta.', captcha: 'Completi la verifica di sicurezza appena sopra il pulsante, poi invii di nuovo.', netErr: 'La connessione si è interrotta.', unk: 'Non è stato possibile confermare se la richiesta è arrivata (riferimento %r).',
      files: '%n file ricevuti in archiviazione privata.', removed: '%f rimosso.', added: '%n file aggiunti.',
      videos: 'Potete allegare fino a %n video.', rejected: '“%f” è stato rifiutato: il contenuto non corrisponde al tipo di file.', daily: 'Limite giornaliero di caricamento raggiunto. I file restanti possono essere inviati via email dopo questo modulo.', resuming: 'Connessione persa. Ripresa di “%f”…' }
  };
  var L = T[LG] || T.en;
  function fmt(s, o) { return s.replace(/%(\w)/g, function (m, k) { return o[k] != null ? o[k] : m; }); }
  var $ = function (id) { return document.getElementById(id); };
  // Limits mirror the server (api/uploads/_rules.js); /api/uploads/config replaces them when uploads are on.
  var MB = 1024 * 1024, MAX_FILES = 25, MAX_TOTAL = 1024 * MB, MAX_VIDEOS = 3;
  var RULES = { pdf: ['drawing', 250], dwg: ['drawing', 100], dxf: ['drawing', 100], jpg: ['photo', 30], jpeg: ['photo', 30], png: ['photo', 30],
    heic: ['photo', 30], heif: ['photo', 30], mp4: ['video', 500], mov: ['video', 500], docx: ['document', 30], xlsx: ['document', 30], csv: ['document', 30] };
  var EXT = {}; Object.keys(RULES).forEach(function (k) { EXT[k] = { group: RULES[k][0], max: RULES[k][1] * MB }; });
  var sess = null, tokAt = 0, tok = '';
  var uploads = { enabled: false, checked: false }, files = [], busy = false, enquiryId = null, seq = 0;
  var status = $('rd-status'), alertBox = $('rd-alert'), list = $('rd-files'), drop = $('rd-drop'), input = $('f-files');

  /* ---------- path: homeowner / builder ---------- */
  function path() { var r = form.querySelector('input[name="customer_type"]:checked'); return r ? r.value : 'homeowner'; }
  function render() {
    var p = path() === 'builder' ? 'builder' : 'home';
    document.querySelectorAll('.rd-eq-card [data-path]').forEach(function (el) {
      var v = el.getAttribute('data-path'), on = v === 'both' || v === p;
      el.hidden = !on;
      el.querySelectorAll && [el].concat([].slice.call(el.querySelectorAll('input,select,textarea'))).forEach(function (c) {
        if (/^(INPUT|SELECT|TEXTAREA)$/.test(c.tagName) && c.type !== 'radio' && c.name !== '_honey') c.disabled = !!c.closest('[hidden]');
      });
    });
    try { var u = new URL(location.href); if (p === 'builder') u.searchParams.set('type', 'builder'); else u.searchParams.delete('type'); history.replaceState(history.state, '', u); } catch (e) {}
  }
  form.querySelectorAll('input[name="customer_type"]').forEach(function (r) { r.addEventListener('change', render); });
  if (/[?&]type=builder\b/.test(location.search)) form.querySelector('input[value="builder"]').checked = true;
  render();

  /* ---------- upload availability (private storage) ---------- */
  function checkUploads() {
    var ctl = window.AbortController ? new AbortController() : null, to = setTimeout(function () { ctl && ctl.abort(); }, 5000);
    return fetch('/api/uploads/config', { signal: ctl && ctl.signal, headers: { Accept: 'application/json' }, cache: 'no-store' })
      .then(function (r) { return r.ok ? r.json() : {}; }).catch(function () { return {}; })
      .then(function (c) { clearTimeout(to); uploads.enabled = !!(c && c.enabled === true);
        if (uploads.enabled) { if (c.types) EXT = c.types; MAX_FILES = c.maxFiles || MAX_FILES; MAX_TOTAL = c.maxTotal || MAX_TOTAL; MAX_VIDEOS = c.maxVideos || MAX_VIDEOS; } uploads.checked = true; $('up-off').hidden = uploads.enabled; $('rd-drop').hidden = !uploads.enabled; $('up-h').hidden = !uploads.enabled; paint(); return uploads.enabled; });
  }
  var ready = checkUploads();

  /* ---------- files ---------- */
  function ext(n) { var m = /\.([a-z0-9]+)$/i.exec(n || ''); return m ? m[1].toLowerCase() : ''; }
  function size(b) { return b < 1048576 ? Math.max(1, Math.round(b / 1024)) + ' KB' : (b / 1048576).toFixed(b < 10485760 ? 1 : 0) + ' MB'; }
  function total() { return files.filter(function (f) { return !f.err; }).reduce(function (a, f) { return a + f.file.size; }, 0); }
  function add(fl) {
    var n = 0;
    [].forEach.call(fl, function (file) {
      var e = null, x = ext(file.name);
      if (files.some(function (f) { return f.file.name === file.name && f.file.size === file.size; })) e = L.dup;
      else if (!EXT[x]) e = L.type;
      else if (!file.size) e = L.empty;
      else if (file.size > EXT[x].max) e = fmt(L.size, { m: size(EXT[x].max) });
      else if (files.filter(function (f) { return !f.err; }).length >= MAX_FILES) e = fmt(L.many, { n: MAX_FILES });
      else if (total() + file.size > MAX_TOTAL) e = L.total;
      else if (EXT[x].group === 'video' && files.filter(function (f) { return !f.err && EXT[ext(f.file.name)] && EXT[ext(f.file.name)].group === 'video'; }).length >= MAX_VIDEOS) e = fmt(L.videos, { n: MAX_VIDEOS });
      files.push({ id: ++seq, file: file, type: file.type || '', err: e, state: e ? 'bad' : 'ready', p: 0, ref: null, index: 0 });
      if (!e) n++;
    });
    paint(); if (n) say(fmt(L.added, { n: n }));
  }
  function paint() {
    list.innerHTML = '';
    files.forEach(function (f) {
      var li = document.createElement('li'); li.className = f.err ? 'is-bad' : f.state === 'done' ? 'is-done' : '';
      var nm = document.createElement('span'); nm.className = 'n'; nm.textContent = f.file.name;
      var m = document.createElement('span'); m.className = 'm';
      m.textContent = size(f.file.size) + ' · ' + (f.err || (f.state === 'uploading' ? fmt(L.uploading, { p: f.p }) : f.state === 'done' ? L.uploaded : f.state === 'failed' ? L.upfail : uploads.checked && !uploads.enabled ? L.waiting : L.ready));
      var x = document.createElement('button'); x.type = 'button'; x.className = 'x'; x.textContent = L.remove; x.disabled = busy;
      x.setAttribute('aria-label', L.remove + ': ' + f.file.name);
      x.addEventListener('click', function () { files = files.filter(function (g) { return g !== f; }); if (f.index && sess) api({ action: 'remove', index: f.index }).catch(function () {}); paint(); say(fmt(L.removed, { f: f.file.name })); input.focus(); });
      li.appendChild(nm); li.appendChild(x); li.appendChild(m);
      if (!f.err && uploads.enabled) { var bar = document.createElement('span'); bar.className = 'bar'; bar.setAttribute('aria-hidden', 'true'); var i = document.createElement('i'); i.style.width = (f.state === 'done' ? 100 : f.p) + '%'; bar.appendChild(i); li.appendChild(bar); }
      list.appendChild(li);
    });
  }
  input.addEventListener('change', function () { add(input.files); input.value = ''; });
  ['dragenter', 'dragover'].forEach(function (t) { drop.addEventListener(t, function (e) { e.preventDefault(); drop.classList.add('is-over'); }); });
  ['dragleave', 'dragend', 'drop'].forEach(function (t) { drop.addEventListener(t, function (e) { if (t !== 'dragleave' || !drop.contains(e.relatedTarget)) drop.classList.remove('is-over'); }); });
  drop.addEventListener('drop', function (e) { e.preventDefault(); if (e.dataTransfer && e.dataTransfer.files) add(e.dataTransfer.files); });
  window.addEventListener('dragover', function (e) { if (!drop.contains(e.target)) e.preventDefault(); });
  window.addEventListener('drop', function (e) { if (!drop.contains(e.target)) e.preventDefault(); });

  /* ---------- validation ---------- */
  function setErr(el, msg) {
    var e = $('e-' + el.name); el.setAttribute('aria-invalid', msg ? 'true' : 'false');
    if (e) { e.textContent = msg || ''; e.hidden = !msg; if (msg) el.setAttribute('aria-describedby', e.id); else el.removeAttribute('aria-describedby'); }
  }
  function validate() {
    var bad = [];
    var name = form.elements.name, email = form.elements.email, phone = form.elements.phone;
    [name, email, phone].forEach(function (el) { setErr(el, ''); });
    if (!name.value.trim()) { setErr(name, L.req); bad.push(name); }
    if (!email.value.trim()) { setErr(email, L.req); bad.push(email); }
    else if (!/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(email.value.trim())) { setErr(email, L.email); bad.push(email); }
    if (phone.value.trim() && phone.value.replace(/\D/g, '').length < 7) { setErr(phone, L.phone); bad.push(phone); }
    return bad;
  }
  ['name', 'email', 'phone'].forEach(function (n) { form.elements[n].addEventListener('blur', function () { if (this.getAttribute('aria-invalid') === 'true') validate(); }); });

  /* ---------- helpers ---------- */
  function say(t) { status.textContent = t || ''; }
  function fail(msg, unknown) { $('rd-alert-t').textContent = msg; $('rd-alert-unk').hidden = !unknown; $('rd-alert-none').hidden = !!unknown; alertBox.hidden = false; alertBox.scrollIntoView({ block: 'nearest', behavior: 'smooth' }); }
  function lock(on) { busy = on; $('rd-submit').disabled = on; form.setAttribute('aria-busy', on ? 'true' : 'false'); paint(); }
  function newId() {
    var d = new Date(), p = function (n) { return (n < 10 ? '0' : '') + n; }, a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789', r = '';
    var b = new Uint8Array(5); (window.crypto || {}).getRandomValues ? crypto.getRandomValues(b) : b.forEach(function (_, i) { b[i] = Math.random() * 256; });
    b.forEach(function (x) { r += a[x % a.length]; });
    return 'RD-' + String(d.getFullYear()).slice(2) + p(d.getMonth() + 1) + p(d.getDate()) + '-' + r;
  }
  function val(n) { var el = form.elements[n]; if (!el) return ''; if (el.length && !el.tagName) { for (var i = 0; i < el.length; i++) if (!el[i].disabled) return el[i].value.trim(); return ''; } return el.disabled ? '' : String(el.value || '').trim(); }
  function txt(sel) { var el = form.querySelector(sel); return el ? el.options[el.selectedIndex].text : ''; }
  function lead() {
    var s = {}; try { s = JSON.parse(sessionStorage.getItem('rd_lead') || '{}'); } catch (e) {}
    var utm = {}; try { var q = new URL(location.origin + (s.landing || location.pathname + location.search)).searchParams; ['utm_source', 'utm_medium', 'utm_campaign', 'utm_term', 'utm_content', 'gclid', 'fbclid'].forEach(function (k) { if (q.get(k)) utm[k] = q.get(k); }); } catch (e) {}
    return { channel: 'website', form: 'estimate', page: location.pathname, landing_page: s.landing || '', referrer: s.referrer || document.referrer || '',
      first_touch: s.first || null, last_touch: s.last || null, utm: utm };
  }

  /* ---------- private uploads: multipart, resumable, straight to the private bucket ---------- */
  // Server contract: api/uploads/sign.js (session -> start | resume -> parts PUT -> complete). Files never pass through our server.
  function api(body) {
    body.enquiry = enquiryId; if (sess) body.session = sess;
    return fetch('/api/uploads/sign', { method: 'POST', headers: { 'Content-Type': 'application/json', Accept: 'application/json' }, body: JSON.stringify(body) })
      .then(function (r) { return r.json().catch(function () { return {}; }).then(function (j) { j._http = r.status; return j; }); });
  }
  function session(token) {
    if (sess) return Promise.resolve(sess);
    return api({ action: 'session', turnstile: token }).then(function (j) {
      if (j._http === 403) throw { server: 'captcha' };
      if (!j.session) throw { server: j.error || 'session-' + j._http };
      sess = j.session; return sess;
    });
  }
  function nextIndex() { var used = files.map(function (f) { return f.index; }), i = 1; while (used.indexOf(i) >= 0) i++; return i; }
  function show(f) { var li = list.children[files.indexOf(f)]; if (!li) return; var b = li.querySelector('.bar i'); if (b) b.style.width = f.p + '%'; li.querySelector('.m').textContent = size(f.file.size) + ' · ' + fmt(L.uploading, { p: f.p }); }
  function putPart(f, n, url, base) {
    var ps = f.up.partSize, blob = f.file.slice((n - 1) * ps, Math.min(n * ps, f.file.size));
    return new Promise(function (res, rej) {
      var x = new XMLHttpRequest(); x.open('PUT', url);                 // no extra headers: the link is signed for this exact part and length
      x.upload.onprogress = function (e) { if (e.lengthComputable) { f.p = Math.min(99, Math.floor((base + e.loaded) / f.file.size * 100)); show(f); } };
      x.onload = function () { var et = x.getResponseHeader('ETag'); if (x.status >= 200 && x.status < 300 && et) res(et); else rej({ http: x.status }); };
      x.onerror = x.ontimeout = function () { rej({ http: 0 }); };
      x.timeout = 5 * 60 * 1000; x.send(blob);
    });
  }
  function sendParts(f, urls) {                                        // sequential: steady on site Wi-Fi and phones
    var chain = Promise.resolve();
    urls.forEach(function (u) {
      chain = chain.then(function () {
        if (f.up.parts[u.n]) return;
        var base = Object.keys(f.up.parts).length * f.up.partSize;
        return putPart(f, u.n, u.url, base).then(function (et) { f.up.parts[u.n] = et; });
      });
    });
    return chain;
  }
  // Quick local look at the first bytes, so an obviously wrong file is refused before upload. The server repeats
  // this check after the malware scan; this one only saves the customer a long upload.
  function sniff(f) {
    if (!f.file.slice || !window.Uint8Array) return Promise.resolve(true);
    var x = ext(f.file.name), blob = f.file.slice(0, 4096);
    var read = blob.arrayBuffer ? blob.arrayBuffer() : new Promise(function (r) { var fr = new FileReader(); fr.onload = function () { r(fr.result); }; fr.onerror = function () { r(new ArrayBuffer(0)); }; fr.readAsArrayBuffer(blob); });
    return read.then(function (ab) {
      var b = new Uint8Array(ab), s = ''; for (var i = 0; i < Math.min(b.length, 1024); i++) s += String.fromCharCode(b[i]);
      var at = function (o, t) { return s.substr(o, t.length) === t; };
      if (at(0, 'MZ') || at(0, '\x7fELF') || at(0, '#!')) return false;
      if (x === 'pdf') return s.indexOf('%PDF-') >= 0;
      if (x === 'png') return at(0, '\x89PNG');
      if (x === 'jpg' || x === 'jpeg') return at(0, '\xff\xd8\xff');
      if (x === 'heic' || x === 'heif' || x === 'mp4' || x === 'mov') return at(4, 'ftyp') || at(4, 'moov') || at(4, 'mdat') || at(4, 'wide') || at(4, 'free');
      if (x === 'docx' || x === 'xlsx') return at(0, 'PK\x03\x04');
      if (x === 'dwg') return at(0, 'AC10');
      if (x === 'csv' || x === 'dxf') { if (at(0, 'AutoCAD Binary DXF')) return true; for (var j = 0; j < b.length; j++) if (b[j] === 0) return false; return true; }
      return true;
    }).catch(function () { return true; });
  }
  function uploadOne(f, i, n, tries) {
    if (!f.up && !f.sniffed) return sniff(f).then(function (ok) {
      f.sniffed = true;
      if (!ok) { f.err = fmt(L.rejected, { f: f.file.name }); f.state = 'bad'; paint(); return; }
      return uploadOne(f, i, n, tries);
    });
    tries = tries || 0; say(fmt(L.upmsg, { i: i, n: n }));
    f.state = 'uploading'; paint();
    var step = f.up
      ? api({ action: 'resume', index: f.index }).then(function (j) {
          if (j._http === 409 && /^state:/.test(j.error || '')) return;   // finished or refused already: complete() reports which
          if (j._http !== 200) throw { http: j._http, error: j.error };
          (j.done || []).forEach(function (p) { f.up.parts[p.n] = p.etag; });
          return sendParts(f, j.urls || []);
        })
      : api({ action: 'start', index: f.index || (f.index = nextIndex()), name: f.file.name, size: f.file.size, type: f.type }).then(function (j) {
          if (j._http === 429 && j.error === 'daily-limit') throw { daily: true };
          if (j._http === 409 && j.error === 'index-used') { f.up = { partSize: 16 * MB, parts: {}, key: '' }; throw { retry: true }; }
          if (j._http === 413 || j._http === 415) throw { refused: j.error };
          if (j._http !== 200 || !j.urls) throw { http: j._http, error: j.error };
          f.up = { partSize: j.partSize, parts: {}, key: j.key };
          return sendParts(f, j.urls);
        });
    return step.then(function () {
      var parts = Object.keys(f.up.parts).map(function (k) { return { n: Number(k), etag: f.up.parts[k] }; });
      return api({ action: 'complete', index: f.index, parts: parts });
    }).then(function (j) {
      if (j._http === 422 || j.status === 'rejected') { f.err = fmt(L.rejected, { f: f.file.name }); f.state = 'bad'; f.index = 0; f.up = null; paint(); return; }
      if (j._http !== 200 || j.status !== 'uploaded') throw { http: j._http, error: j.error };
      f.state = 'done'; f.p = 100; f.ref = { ref: f.up.key || '', name: f.file.name, size: f.file.size, type: f.type, storage: 'aws-s3-private' }; paint();
    }).catch(function (e) {
      if (e && (e.daily || e.refused)) throw e;
      if (tries >= 4) { f.state = 'failed'; paint(); throw e; }
      say(fmt(L.resuming, { f: f.file.name }));
      return new Promise(function (r) { setTimeout(r, [2000, 5000, 10000, 20000][tries]); }).then(function () { return uploadOne(f, i, n, tries + 1); });
    });
  }
  function freshToken() {                                            // a token lives 5 minutes; long uploads need a new one for the final send
    if (!tok || Date.now() - tokAt < 240000) return Promise.resolve(tok);
    tsReset(); return tsToken().then(function (t) { if (t === null) throw { server: 'captcha' }; tok = t; tokAt = Date.now(); return t; });
  }

  /* ---------- submit ---------- */
  form.addEventListener('submit', function (e) {
    e.preventDefault(); if (busy) return;
    alertBox.hidden = true;
    if (form.elements._honey.value) return;                          // bots: nothing is sent, nothing is shown
    var bad = validate();
    if (bad.length) { say(L.check); bad[0].focus(); return; }
    enquiryId = enquiryId || newId();
    lock(true);
    // Security check (Cloudflare Turnstile): usually invisible; wait briefly for its token instead of failing at once.
    tsToken().then(function (t) {
      if (t === null) throw { server: 'captcha' };
      if (t !== tok) { tok = t; tokAt = Date.now(); }
      return ready;
    }).then(function () {
      var todo = uploads.enabled ? files.filter(function (f) { return !f.err && f.state !== 'done'; }) : [];
      if (!todo.length) return;
      var chain = session(tok), k = 0, stop = false;
      todo.forEach(function (f) {
        chain = chain.then(function () {
          if (stop) return;
          return uploadOne(f, ++k, todo.length).catch(function (err) {
            if (err && err.daily) { stop = true; say(L.daily); return; }        // the rest is listed as not received; the enquiry still goes
            if (err && err.refused) { f.err = err.refused === 'type' ? L.type : fmt(L.size, { m: size((EXT[ext(f.file.name)] || {}).max || 0) }); f.state = 'bad'; paint(); return; }
            throw { file: f, err: err };
          });
        });
      });
      return chain;
    }).then(function () {
      return freshToken();
    }).then(function () {
      return send(files.filter(function (f) { return !f.err; }));
    }).then(function (stored) {
      done(stored);
    }).catch(function (x) {
      lock(false); say('');
      tsReset();                                                     // a token is single-use: get a fresh one for the next try
      if (x && x.file) fail(fmt(L.upErr, { f: x.file.file.name }));
      else if (x && x.net) { if (window.console) console.warn('[enquiry] delivery status unknown', x.detail || ''); fail(fmt(L.unk, { r: enquiryId }), true); }
      else if (x && x.server === 'captcha') fail(L.captcha);
      else { if (window.console) console.warn('[enquiry] delivery refused', x && x.server); fail(L.sendErr); }
    });
  });

  function tsInput() { return form.querySelector('.cf-turnstile input[name="cf-turnstile-response"]') || form.querySelector('input[name="cf-turnstile-response"]'); }
  function tsToken() {                                               // '' = no widget on this page; null = no token in time
    if (!form.querySelector('.cf-turnstile')) return Promise.resolve('');
    return new Promise(function (res) {
      var n = 0, t = setInterval(function () {
        var i = tsInput();
        if (i && i.value) { clearInterval(t); res(i.value); }
        else if (++n > 40) { clearInterval(t); res(null); }           // ~10 s
      }, 250);
    });
  }
  function tsReset() { try { if (window.turnstile && form.querySelector('.cf-turnstile')) window.turnstile.reset(form.querySelector('.cf-turnstile')); } catch (e) {} }

  function send(good) {
    say(L.sending);
    var who = path(), services = [].map.call(form.querySelectorAll('input[name="services"]:checked:not(:disabled)'), function (c) { return c.value; });
    var serviceNames = [].map.call(form.querySelectorAll('input[name="services"]:checked:not(:disabled)'), function (c) { return c.parentNode.textContent.trim(); });
    var stored = good.filter(function (f) { return f.ref; }).map(function (f) { return f.ref; });
    var notUp = good.filter(function (f) { return !f.ref; }).map(function (f) { return { name: f.file.name, size: f.file.size, type: f.type, reason: uploads.enabled ? 'upload-failed' : 'uploads-not-enabled' }; });
    var tl = who === 'builder' ? '#f-btimeline' : '#f-timeline';
    var payload = {
      schema: 'ricarti.enquiry.v1', id: enquiryId, submitted_at: new Date().toISOString(),
      customer_type: who,
      contact: { name: val('name'), company: who === 'builder' ? val('company') : '', email: val('email'), phone: val('phone') },
      project: { type: who === 'builder' ? val('project_type') : '', location: val('address'), timeline: form.querySelector(tl).value, description: val('notes') },
      services: services,
      preferred_language: LANG,
      lead_source: lead(),
      consent: { privacy_notice: 'shown-' + LG, marketing_opt_in: !!form.querySelector('input[name="marketing_opt_in"]').checked },
      attachments: stored.filter(function (a) { return a.ref; }), attachments_not_received: notUp,
      crm: { provider: (window.RD_CRM || {}).provider || 'gohighlevel', connected: false }
    };
    if (tok) payload.turnstile = tok;
    payload._honey = form.elements._honey.value;
    payload.elapsed_ms = Date.now() - T0;
    // Our own server function validates it and emails it to the office through our email provider (Resend).
    var ctl = window.AbortController ? new AbortController() : null, to = setTimeout(function () { ctl && ctl.abort(); }, 30000);
    return fetch('/api/enquiry', { method: 'POST', headers: { 'Content-Type': 'application/json', Accept: 'application/json' }, body: JSON.stringify(payload), signal: ctl && ctl.signal })
      .catch(function (e) { clearTimeout(to); throw { net: true, detail: (e && e.name) || '' }; })
      .then(function (r) {
        clearTimeout(to);
        return r.json().catch(function () { return null; }).then(function (j) {
          var st = j && j.status;
          if (st === 'accepted') return { stored: stored.length, missing: notUp.length, payload: payload };
          if (st === 'failed') throw { server: (j && j.code) || r.status };
          throw { net: true, detail: (j && j.code) || 'http-' + r.status };      // 'uncertain' or an unreadable reply
        });
      });
  }

  function done(res) {
    lock(false); say('');
    var ev = { type: res.payload.customer_type === 'builder' ? 'builder-inquiry-sent' : 'estimate-sent', from: 'estimate-form', page: location.pathname, t: Date.now(), id: enquiryId, files: res.stored };
    (window.rdLeadEvents = window.rdLeadEvents || []).push(ev);
    try { document.dispatchEvent(new CustomEvent('rd:lead', { detail: ev })); } catch (e) {}
    $('rd-done-id').textContent = enquiryId;
    var fl = $('rd-done-files'); fl.hidden = !res.stored; fl.textContent = res.stored ? fmt(L.files, { n: res.stored }) : '';
    $('rd-done-nofiles').hidden = !res.missing;
    form.hidden = true; var d = $('rd-done'); d.hidden = false; d.focus(); d.scrollIntoView({ block: 'start', behavior: 'smooth' });
  }
  $('rd-again').addEventListener('click', function () {
    form.reset(); files = []; enquiryId = null; sess = null; tok = ''; tokAt = 0; paint(); render(); alertBox.hidden = true;
    $('rd-done').hidden = true; form.hidden = false; form.elements.name.focus();
  });
})();
