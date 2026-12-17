// Office notification and customer acknowledgement, shared by /api/enquiry and the retry job (api/cron/notify-retry.js).
// The idempotency keys (owner/<ref>, ack/<ref>) make a retry safe: Resend never sends the same key twice.
import { build } from './email.js';
import { sendMail as graphSend } from './graph.js';
import { send as resendSend, officeAddress } from './resend.js';
import { buildAck } from './ack.js';

export const provider = () => (String(process.env.MAIL_PROVIDER || 'resend').trim().toLowerCase() === 'graph' ? 'graph' : 'resend');
const ackOn = () => String(process.env.RD_ACK_ENABLED || '').trim().toLowerCase() !== 'false';

export async function sendOffice(rec, flags, deps = {}) {
  const mailer = deps.mailer || provider();
  const mail = build(rec, flags || {});
  return mailer === 'graph'
    ? (deps.graphSend || graphSend)({ subject: mail.subject, html: mail.html, replyTo: mail.replyTo, ref: rec.id })
    : (deps.resendSend || resendSend)({ to: officeAddress(), subject: mail.subject, html: mail.html, text: mail.text, replyTo: mail.replyTo,
        key: 'owner/' + rec.id, tags: [{ name: 'kind', value: 'owner' }] });
}

// Only after the office copy was accepted, never for spam-flagged enquiries.
export async function sendAck(rec, flags, deps = {}) {
  const mailer = deps.mailer || provider();
  if (mailer !== 'resend' || !ackOn() || (flags && (flags.manyLinks || flags.nameHasLink))) return 'skipped';
  const a = buildAck(rec);
  try {
    const r = await (deps.resendSend || resendSend)({ to: rec.contact.email, subject: a.subject, html: a.html, text: a.text, replyTo: officeAddress(),
      key: 'ack/' + rec.id, tags: [{ name: 'kind', value: 'ack' }] });
    return r.outcome + ':' + r.code;
  } catch { return 'error'; }
}
