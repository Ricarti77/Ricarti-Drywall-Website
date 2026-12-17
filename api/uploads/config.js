// GET /api/uploads/config — tells the estimate page whether private uploads are switched on, and the limits to show.
// No secrets, bucket names or account details are returned.
import { enabled, MAX_FILES, MAX_TOTAL, MAX_VIDEOS, PART_SIZE, TYPES } from './_rules.js';

export default function handler(req, res) {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Robots-Tag', 'noindex');
  if (req.method !== 'GET') { res.status(405).json({ error: 'method' }); return; }
  if (!enabled()) { res.status(200).json({ enabled: false, reason: 'private-storage-not-configured' }); return; }
  const types = Object.fromEntries(Object.entries(TYPES).map(([ext, t]) => [ext, { group: t.group, max: t.max }]));
  res.status(200).json({ enabled: true, storage: 'aws-s3-ca-central-1', maxFiles: MAX_FILES, maxTotal: MAX_TOTAL, maxVideos: MAX_VIDEOS,
    partSize: PART_SIZE, types });
}
