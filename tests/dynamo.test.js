import test from 'node:test';
import assert from 'node:assert/strict';
import * as lib from '@aws-sdk/lib-dynamodb';
import { dynamoStore, Conflict } from '../api/_lib/store.js';

function fakeDdb(reply = {}) {
  const calls = [];
  return { calls, send: async (cmd) => { calls.push({ name: cmd.constructor.name, input: cmd.input }); const r = reply[cmd.constructor.name]; if (r instanceof Error) throw r; return r || {}; } };
}

test('single-key table (existing ricarti-enquiries-preview): keys and conditions', async () => {
  const ddb = fakeDdb({ BatchGetCommand: { Responses: { t: [{ sk: 'FILE#02' }, { sk: 'FILE#01' }] } } });
  const s = await dynamoStore({ ddb, table: 't', lib, keyAttr: 'enquiryId' });
  await s.putNew({ pk: 'ENQ#RD-1', sk: 'META', status: 'draft' });
  assert.equal(ddb.calls[0].input.Item.enquiryId, 'ENQ#RD-1|META');
  assert.equal(ddb.calls[0].input.ConditionExpression, 'attribute_not_exists(enquiryId)');
  await s.get('ENQ#RD-1', 'META');
  assert.deepEqual(ddb.calls[1].input.Key, { enquiryId: 'ENQ#RD-1|META' });
  const rows = await s.query('ENQ#RD-1', 'FILE#');
  assert.equal(ddb.calls[2].input.RequestItems.t.Keys.length, 25);
  assert.deepEqual(rows.map((r) => r.sk), ['FILE#01', 'FILE#02']);
});
test('quota counter: atomic ADD with a limit condition; over the limit -> Conflict', async () => {
  const err = Object.assign(new Error('x'), { name: 'ConditionalCheckFailedException' });
  const ddb = fakeDdb({ UpdateCommand: err });
  const s = await dynamoStore({ ddb, table: 't', lib, keyAttr: '' });
  await assert.rejects(s.add('QUOTA#h', 'DAY#d', { bytes: 10, files: 1 }, { bytes: 100, files: 60 }), Conflict);
  const u = ddb.calls[0].input;
  assert.match(u.UpdateExpression, /^ADD #a0 :d0, #a1 :d1 SET expiresAt = :exp$/);
  assert.equal(u.ExpressionAttributeValues[':m0'], 90);
});
