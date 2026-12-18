// DynamoDB rejects requests that define placeholders they do not use (and vice versa). The memory store used by the other
// tests cannot catch that, so this test runs the DynamoDB store against a fake client that applies the same rule.
import test from 'node:test';
import assert from 'node:assert/strict';
import { dynamoStore } from '../api/_lib/store.js';

function strictDdb(calls) {
  return { send: async (cmd) => {
    const i = cmd.input; calls.push([cmd.constructor.name, i]);
    const text = [i.UpdateExpression, i.ConditionExpression, i.KeyConditionExpression, i.FilterExpression, i.ProjectionExpression].filter(Boolean).join(' ');
    for (const k of Object.keys(i.ExpressionAttributeValues || {})) assert.ok(text.split(/[^:\w]/).includes(k), `${cmd.constructor.name}: value ${k} unused in "${text}"`);
    for (const k of Object.keys(i.ExpressionAttributeNames || {})) assert.ok(text.split(/[^#\w]/).includes(k), `${cmd.constructor.name}: name ${k} unused in "${text}"`);
    for (const m of text.match(/[:#]\w+/g) || []) assert.ok((m[0] === ':' ? i.ExpressionAttributeValues : i.ExpressionAttributeNames)?.[m] !== undefined, `${cmd.constructor.name}: ${m} not defined`);
    if (i.ExpressionAttributeValues && !Object.keys(i.ExpressionAttributeValues).length) assert.fail('empty ExpressionAttributeValues');
    return { Attributes: {}, Items: [], Responses: {} };
  } };
}

for (const keyAttr of ['enquiryId', '']) {
  test(`dynamo store: every expression is valid for DynamoDB (${keyAttr ? 'single key' : 'pk/sk'})`, async () => {
    const calls = []; const lib = await import('@aws-sdk/lib-dynamodb');
    const s = await dynamoStore({ ddb: strictDdb(calls), table: 't', lib, keyAttr });
    await s.get('ENQ#RD-261218-ABCDE', 'META');
    await s.putNew({ pk: 'ENQ#RD-261218-ABCDE', sk: 'META', status: 'draft' });
    await s.put({ pk: 'ENQ#RD-261218-ABCDE', sk: 'META', status: 'draft' });
    await s.update('ENQ#RD-261218-ABCDE', 'META', { status: 'submitted', expiresAt: undefined });
    await s.update('ENQ#RD-261218-ABCDE', 'META', { status: 'submitted' }, { expectStatus: 'draft' });
    await s.update('ENQ#RD-261218-ABCDE', 'META', { expiresAt: undefined });
    await s.add('ENQ#RD-261218-ABCDE', 'META', { files: 1, bytes: 1000 }, { files: 25, bytes: 1073741824 });
    await s.add('RATE#x', 'DAY', { n: 1 }, { n: 100 });
    await s.query('ENQ#RD-261218-ABCDE', 'FILE#');
    await s.listIndex('SCAN#pending', 10);
    await s.pendingNotify();
    assert.ok(calls.length >= 11);
  });
}
