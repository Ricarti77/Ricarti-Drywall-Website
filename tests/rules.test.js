import test from 'node:test';
import assert from 'node:assert/strict';
import { checkFile, checkSet, objectKey, partCount, MAX_TOTAL, PART_SIZE } from '../api/uploads/_rules.js';
import { checkContent } from '../api/_lib/filecheck.js';
import { zipWith } from './helpers.js';

const MB = 1024 * 1024;
test('per-type limits match the approved proposal', () => {
  assert.equal(checkFile({ name: 'set.pdf', size: 250 * MB, type: 'application/pdf' }), null);
  assert.equal(checkFile({ name: 'set.pdf', size: 250 * MB + 1, type: 'application/pdf' }), 'size');
  assert.equal(checkFile({ name: 'plan.dwg', size: 100 * MB, type: '' }), null);
  assert.equal(checkFile({ name: 'plan.dxf', size: 100 * MB + 1, type: '' }), 'size');
  assert.equal(checkFile({ name: 'IMG_1.HEIC', size: 30 * MB, type: 'image/heic' }), null);
  assert.equal(checkFile({ name: 'site.mov', size: 500 * MB, type: 'video/quicktime' }), null);
  assert.equal(checkFile({ name: 'spec.docx', size: 30 * MB + 1, type: '' }), 'size');
  assert.equal(checkFile({ name: 'takeoff.csv', size: 10, type: 'text/csv' }), null);
});
test('unknown, macro and mismatched types are refused', () => {
  for (const name of ['virus.exe', 'macro.docm', 'macro.xlsm', 'archive.zip', 'page.html', 'noext']) assert.equal(checkFile({ name, size: 10 }), 'type');
  assert.equal(checkFile({ name: 'x.pdf', size: 10, type: 'application/x-msdownload' }), 'type');
  assert.equal(checkFile({ name: 'x.pdf', size: 0, type: 'application/pdf' }), 'size');
});
test('enquiry limits: 25 files, 1 GB, 3 videos', () => {
  assert.equal(checkSet(Array.from({ length: 25 }, (_, i) => ({ name: i + '.pdf', size: 1 }))), null);
  assert.equal(checkSet(Array.from({ length: 26 }, (_, i) => ({ name: i + '.pdf', size: 1 }))), 'count');
  assert.equal(checkSet([{ name: 'a.pdf', size: MAX_TOTAL }, { name: 'b.pdf', size: 1 }]), 'total');
  assert.equal(checkSet(['1', '2', '3', '4'].map((n) => ({ name: n + '.mp4', size: 10 }))), 'videos');
});
test('object keys are safe and stay under pending/', () => {
  assert.equal(objectKey('RD-261217-ABCDE', 3, '../../Plans São Paulo.pdf'), 'pending/RD-261217-ABCDE/03-Plans-Sao-Paulo.pdf');
  assert.equal(partCount(1), 1); assert.equal(partCount(PART_SIZE), 1); assert.equal(partCount(PART_SIZE + 1), 2);
});
test('content signatures', () => {
  assert.ok(checkContent('pdf', Buffer.from('%PDF-1.7\n')).ok);
  assert.equal(checkContent('pdf', Buffer.from('MZ\x90\x00 fake')).reason, 'executable');
  assert.equal(checkContent('jpg', Buffer.from('%PDF-1.7')).reason, 'signature');
  assert.ok(checkContent('png', Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0])).ok);
  assert.ok(checkContent('heic', Buffer.from('\0\0\0\x18ftypheic\0\0\0\0')).ok);
  assert.ok(checkContent('mov', Buffer.from('\0\0\0\x14ftypqt  \0\0\0\0')).ok);
  assert.ok(checkContent('dwg', Buffer.from('AC1032\0\0')).ok);
  assert.ok(checkContent('dxf', Buffer.from('  0\r\nSECTION\r\n  2\r\nHEADER')).ok);
  assert.equal(checkContent('csv', Buffer.from('a,b\0c')).reason, 'binary');
});
test('Office files: macros refused, real documents accepted', () => {
  const doc = zipWith(['[Content_Types].xml', 'word/document.xml']);
  assert.ok(checkContent('docx', doc, doc).ok);
  const macro = zipWith(['[Content_Types].xml', 'word/document.xml', 'word/vbaProject.bin']);
  assert.equal(checkContent('docx', macro, macro).reason, 'macro');
  const wrong = zipWith(['xl/workbook.xml']);
  assert.equal(checkContent('docx', wrong, wrong).reason, 'signature');
  assert.ok(checkContent('xlsx', wrong, wrong).ok);
});
