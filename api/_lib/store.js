// Durable enquiry store (Task 010-A). One DynamoDB table, keyed pk/sk:
//   pk ENQ#<ref>      sk META          the enquiry record and its status (draft -> received -> notified | notify_pending)
//   pk ENQ#<ref>      sk FILE#<nn>     one row per uploaded file (uploading -> uploaded -> clean | blocked | rejected)
//   pk QUOTA#<hash>   sk DAY#<date>    per-visitor daily upload totals (hashed IP, never the IP itself)
// The existing table ricarti-enquiries-preview has a single key (enquiryId). RD_DDB_KEY=enquiryId stores the same rows
// there as enquiryId = "<pk>|<sk>" and reads an enquiry's files with one BatchGet (at most 25), so no new table is needed.
// Index gsi1 (gsi1pk, gsi1sk) lists enquiries whose office email still has to be sent: gsi1pk = NOTIFY#pending.
// TTL attribute: expiresAt (seconds). Drafts that are never submitted expire after 24 hours.
//
// The memory store has the same behaviour and is used by the automated tests and by preview builds without AWS.

const DAY = 86400;
const now = () => Math.floor(Date.now() / 1000);

export class Conflict extends Error { constructor(m) { super(m); this.name = 'Conflict'; } }

export function memoryStore() {
  const items = new Map();
  const k = (pk, sk) => pk + '|' + sk;
  return {
    kind: 'memory',
    _items: items,
    async get(pk, sk) { const v = items.get(k(pk, sk)); return v ? structuredClone(v) : null; },
    async putNew(item) { const key = k(item.pk, item.sk); if (items.has(key)) throw new Conflict('exists'); items.set(key, structuredClone(item)); },
    async put(item) { items.set(k(item.pk, item.sk), structuredClone(item)); },
    async update(pk, sk, fields, { expect, expectStatus } = {}) {
      const key = k(pk, sk); const cur = items.get(key);
      if (!cur) throw new Conflict('missing');
      if (expect && !expect(cur)) throw new Conflict('condition');
      if (expectStatus && cur.status !== expectStatus) throw new Conflict('condition');
      for (const [f, v] of Object.entries(fields)) { if (v === undefined) delete cur[f]; else cur[f] = v; }
      return structuredClone(cur);
    },
    async add(pk, sk, deltas, limits) {
      const key = k(pk, sk); const cur = items.get(key) || { pk, sk };
      for (const [f, d] of Object.entries(deltas)) if ((cur[f] || 0) + d > limits[f]) throw new Conflict('limit:' + f);
      for (const [f, d] of Object.entries(deltas)) cur[f] = (cur[f] || 0) + d;
      cur.expiresAt = now() + 2 * DAY; items.set(key, cur); return structuredClone(cur);
    },
    async query(pk, prefix) { return [...items.values()].filter((v) => v.pk === pk && v.sk.startsWith(prefix)).map((v) => structuredClone(v)).sort((a, b) => (a.sk < b.sk ? -1 : 1)); },
    async pendingNotify(limit = 25) { return this.listIndex('NOTIFY#pending', limit); },
    async listIndex(key, limit = 25, { newestFirst = false } = {}) {
      const l = [...items.values()].filter((v) => v.gsi1pk === key).sort((a, b) => (String(a.gsi1sk) < String(b.gsi1sk) ? -1 : 1));
      return (newestFirst ? l.reverse() : l).slice(0, limit).map((v) => structuredClone(v));
    },
  };
}

export async function dynamoStore(opts = {}) {
  const { clients } = await import('./aws.js');
  const { ddb, table } = opts.ddb ? opts : await clients();
  const lib = opts.lib || await import('@aws-sdk/lib-dynamodb');
  const single = opts.keyAttr !== undefined ? opts.keyAttr : String(process.env.RD_DDB_KEY || '').trim();   // '' = pk/sk table
  const K = (pk, sk) => (single ? { [single]: pk + '|' + sk } : { pk, sk });
  const withKey = (item) => (single ? { ...item, [single]: item.pk + '|' + item.sk } : item);
  const keyAttr = single || 'pk';
  const isCond = (e) => e && (e.name === 'ConditionalCheckFailedException' || e.name === 'TransactionCanceledException');
  return {
    kind: 'dynamodb',
    async get(pk, sk) { const r = await ddb.send(new lib.GetCommand({ TableName: table, Key: K(pk, sk), ConsistentRead: true })); return r.Item || null; },
    async putNew(item) {
      try { await ddb.send(new lib.PutCommand({ TableName: table, Item: withKey(item), ConditionExpression: `attribute_not_exists(${keyAttr})` })); }
      catch (e) { if (isCond(e)) throw new Conflict('exists'); throw e; }
    },
    async put(item) { await ddb.send(new lib.PutCommand({ TableName: table, Item: withKey(item) })); },
    async update(pk, sk, fields, { expectStatus } = {}) {
      const sets = [], removes = [], names = {}, values = {};
      Object.entries(fields).forEach(([f, v], i) => { names['#f' + i] = f; if (v === undefined) removes.push('#f' + i); else { sets.push(`#f${i} = :v${i}`); values[':v' + i] = v; } });
      let cond = `attribute_exists(${keyAttr})`;
      if (expectStatus) { names['#st'] = 'status'; values[':es'] = expectStatus; cond += ' AND #st = :es'; }
      const expr = (sets.length ? 'SET ' + sets.join(', ') : '') + (removes.length ? ' REMOVE ' + removes.join(', ') : '');
      try {
        const r = await ddb.send(new lib.UpdateCommand({ TableName: table, Key: K(pk, sk), UpdateExpression: expr.trim(), ConditionExpression: cond,
          ExpressionAttributeNames: names, ExpressionAttributeValues: Object.keys(values).length ? values : undefined, ReturnValues: 'ALL_NEW' }));
        return r.Attributes;
      } catch (e) { if (isCond(e)) throw new Conflict('condition'); throw e; }
    },
    async add(pk, sk, deltas, limits) {
      const names = {}, values = { ':exp': now() + 2 * DAY }, adds = [], conds = [];
      Object.entries(deltas).forEach(([f, d], i) => {
        names['#a' + i] = f; values[':d' + i] = d; values[':m' + i] = limits[f] - d; adds.push(`#a${i} :d${i}`);
        conds.push(`(attribute_not_exists(#a${i}) OR #a${i} <= :m${i})`);
      });
      try {
        const r = await ddb.send(new lib.UpdateCommand({ TableName: table, Key: K(pk, sk), UpdateExpression: 'ADD ' + adds.join(', ') + ' SET expiresAt = :exp',
          ConditionExpression: conds.join(' AND '), ExpressionAttributeNames: names, ExpressionAttributeValues: values, ReturnValues: 'ALL_NEW' }));
        return r.Attributes;
      } catch (e) { if (isCond(e)) throw new Conflict('limit'); throw e; }
    },
    async query(pk, prefix) {
      if (single) {                                 // single-key table: the only prefix used is FILE#, at most 25 rows
        if (prefix !== 'FILE#') throw new Error('query prefix not supported: ' + prefix);
        const keys = Array.from({ length: 25 }, (_, i) => K(pk, 'FILE#' + String(i + 1).padStart(2, '0')));
        const r = await ddb.send(new lib.BatchGetCommand({ RequestItems: { [table]: { Keys: keys, ConsistentRead: true } } }));
        return ((r.Responses && r.Responses[table]) || []).sort((a, b) => (a.sk < b.sk ? -1 : 1));
      }
      const r = await ddb.send(new lib.QueryCommand({ TableName: table, KeyConditionExpression: 'pk = :p AND begins_with(sk, :s)',
        ExpressionAttributeValues: { ':p': pk, ':s': prefix }, ConsistentRead: true }));
      return r.Items || [];
    },
    async pendingNotify(limit = 25) { return this.listIndex('NOTIFY#pending', limit); },
    // gsi1 lists: NOTIFY#pending (office email to retry), SCAN#pending (scan result to read), ENQUIRIES (owner portal)
    async listIndex(key, limit = 25, { newestFirst = false } = {}) {
      const r = await ddb.send(new lib.QueryCommand({ TableName: table, IndexName: 'gsi1', KeyConditionExpression: 'gsi1pk = :p',
        ExpressionAttributeValues: { ':p': key }, Limit: limit, ScanIndexForward: !newestFirst }));
      return r.Items || [];
    },
  };
}

let current = null;
export async function getStore() {
  if (current) return current;
  const { enabled } = await import('../uploads/_rules.js');
  current = enabled() ? await dynamoStore() : null;   // no store = today's email-only behaviour
  return current;
}
export const _setStore = (s) => { current = s; };

// ---- Enquiry-level helpers -------------------------------------------------------------------------------------

export const enqKey = (ref) => ({ pk: 'ENQ#' + ref, sk: 'META' });
export const fileKey = (ref, index) => ({ pk: 'ENQ#' + ref, sk: 'FILE#' + String(index).padStart(2, '0') });

// Draft created when the first file upload starts. Expires after 24 h unless the enquiry is submitted.
export async function ensureDraft(store, ref, clientHash) {
  const cur = await store.get('ENQ#' + ref, 'META');
  if (cur) return cur;
  const item = { ...enqKey(ref), status: 'draft', createdAt: new Date().toISOString(), client: clientHash, expiresAt: now() + DAY };
  try { await store.putNew(item); return item; } catch (e) { if (e instanceof Conflict) return store.get('ENQ#' + ref, 'META'); throw e; }
}

export async function files(store, ref) { return store.query('ENQ#' + ref, 'FILE#'); }

// Saves the submitted enquiry BEFORE any email is sent. Returns { fresh: true } the first time,
// or { fresh: false, existing } when the same reference was already submitted (double submit or network retry).
export async function recordEnquiry(store, ref, record) {
  const cur = await store.get('ENQ#' + ref, 'META');
  const base = { ...enqKey(ref), status: 'received', receivedAt: new Date().toISOString(), record, expiresAt: undefined,
    gsi1pk: 'NOTIFY#pending', gsi1sk: new Date().toISOString(), attempts: 0 };
  if (!cur) {
    try { await store.putNew(base); return { fresh: true }; }
    catch (e) { if (e instanceof Conflict) return { fresh: false, existing: await store.get('ENQ#' + ref, 'META') }; throw e; }
  }
  if (cur.status === 'draft') {
    const { pk, sk, ...fields } = base;
    try { await store.update(pk, sk, fields, { expectStatus: 'draft', expect: (x) => x.status === 'draft' }); return { fresh: true }; }
    catch (e) { if (e instanceof Conflict) return { fresh: false, existing: await store.get('ENQ#' + ref, 'META') }; throw e; }
  }
  return { fresh: false, existing: cur };
}

// After an email attempt: notified, or notify_pending for the retry job (kept in the gsi1 list).
export async function markNotified(store, ref, outcome, code) {
  const ok = outcome === 'accepted';
  const cur = await store.get('ENQ#' + ref, 'META');
  return store.update('ENQ#' + ref, 'META', {
    status: ok ? 'notified' : 'notify_pending', lastOutcome: outcome, lastCode: code, attempts: ((cur && cur.attempts) || 0) + 1,
    notifiedAt: ok ? new Date().toISOString() : undefined, gsi1pk: ok ? undefined : 'NOTIFY#pending', gsi1sk: ok ? undefined : new Date().toISOString(),
  });
}

// Owner-portal list entry (its own row, so the enquiry row keeps gsi1 for the email-retry list).
export async function listEnquiry(store, ref, receivedAt) {
  await store.put({ pk: 'LIST#' + ref, sk: 'ENQ', ref, gsi1pk: 'ENQUIRIES', gsi1sk: receivedAt || new Date().toISOString() });
}
