// GET /api/oidc-claims — Preview only. Shows the NON-secret claims of this deployment's Vercel OIDC token
// (issuer, audience, subject, owner, project, environment) so they can be checked against the AWS role's trust policy.
// The token itself is never returned or logged. In production this route answers 404.
import { getVercelOidcToken } from '@vercel/functions/oidc';

export default async function handler(req, res, deps = {}) {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Robots-Tag', 'noindex');
  if ((deps.env || process.env.VERCEL_ENV) !== 'preview') { res.status(404).json({ error: 'not-found' }); return; }
  let token = '';
  try { token = deps.token || req.headers['x-vercel-oidc-token'] || await getVercelOidcToken(); } catch { token = ''; }
  if (!token) { res.status(200).json({ oidc: 'unavailable' }); return; }
  let c = {};
  try { c = JSON.parse(Buffer.from(String(token).split('.')[1] || '', 'base64url').toString('utf8')); } catch { c = {}; }
  const pick = ({ iss, aud, sub, owner, owner_id, project, project_id, environment }) => ({ iss, aud, sub, owner, owner_id, project, project_id, environment });
  res.status(200).json({ oidc: 'present', claims: pick(c) });
}
