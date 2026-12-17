import { spawn } from 'node:child_process';
const chrome = spawn('google-chrome', ['--headless=new', '--no-sandbox', '--disable-gpu', '--remote-debugging-port=9333', '--user-data-dir=/tmp/cdp-prof', 'about:blank'], { stdio: 'ignore' });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let ver; for (let i = 0; i < 40; i++) { try { ver = await (await fetch('http://127.0.0.1:9333/json/list')).json(); if (ver.length) break; } catch {} await sleep(250); }
const page = ver.find((t) => t.type === 'page');
const ws = new WebSocket(page.webSocketDebuggerUrl); await new Promise((r) => ws.onopen = r);
let id = 0; const pend = new Map(); const logs = [];
ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pend.has(d.id)) { pend.get(d.id)(d); pend.delete(d.id); }
  if (d.method === 'Runtime.consoleAPICalled') logs.push(d.params.args.map((a) => a.value).join(' '));
  if (d.method === 'Runtime.exceptionThrown') logs.push('EXC ' + JSON.stringify(d.params.exceptionDetails.exception?.description || d.params.exceptionDetails.text)); };
const cmd = (method, params = {}) => new Promise((r) => { const i = ++id; pend.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async (expr) => (await cmd('Runtime.evaluate', { expression: expr, awaitPromise: true, returnByValue: true })).result?.result?.value;
await cmd('Runtime.enable'); await cmd('Page.enable'); await cmd('DOM.enable');
const LANG = process.argv[2] || '/estimate';
await cmd('Page.navigate', { url: 'http://127.0.0.1:8787' + LANG }); await sleep(2500);
console.log('drop visible:', await ev("!document.getElementById('rd-drop').hidden"));
const doc = await cmd('DOM.getDocument'); const q = await cmd('DOM.querySelector', { nodeId: doc.result.root.nodeId, selector: '#f-files' });
await cmd('DOM.setFileInputFiles', { nodeId: q.result.nodeId, files: ['plans.pdf', 'site.jpg', 'fake.pdf', 'pic.webp'].map((f) => '' + process.env.E2E_FILES + '/' + f) });
await sleep(500);
console.log('list:', await ev("[...document.querySelectorAll('#rd-files li')].map(l=>l.textContent).join(' | ')"));
await ev(`(function(){var f=document.getElementById('rd-form'); f.elements.name.value='Test Person'; f.elements.email.value='test@example.com'; f.elements.phone.value='4165550100';
  var w=f.querySelector('.cf-turnstile'); var i=document.createElement('input'); i.type='hidden'; i.name='cf-turnstile-response'; i.value='TEST-TOKEN'; (w||f).appendChild(i); return true;})()`);
await ev("document.getElementById('rd-submit').click(), true");
for (let i = 0; i < 120; i++) { await sleep(1000); const done = await ev("!document.getElementById('rd-done').hidden"); const al = await ev("document.getElementById('rd-alert').hidden ? '' : document.getElementById('rd-alert').textContent.trim()"); if (done || al) { console.log('done:', done, 'alert:', al); break; } }
console.log('status list:', await ev("[...document.querySelectorAll('#rd-files li')].map(l=>l.textContent).join(' | ')"));
console.log('done text:', await ev("document.getElementById('rd-done-files').textContent"));
const st = await (await fetch('http://127.0.0.1:8787/__state')).json();
console.log('server log:', st.log.filter((x) => x.startsWith('sign:')).join(' '));
console.log('objects:', JSON.stringify(st.objects));
const e = st.enquiries.at(-1); console.log('enquiry attachments:', JSON.stringify(e && e.attachments), 'not received:', JSON.stringify(e && e.attachments_not_received), 'turnstile:', e && e.turnstile);
console.log('console:', logs.join('\n'));
ws.close(); chrome.kill();
