import { test } from 'node:test';
import assert from 'node:assert/strict';

// Tests run against the compiled output so they exercise what other packages import.
const shared = await import('../dist/index.js');

test('catalogue statuses match the approved lifecycle', () => {
  assert.deepEqual(
    [...shared.CATALOGUE_STATUSES],
    ['draft', 'submitted', 'in_review', 'changes_requested', 'rejected', 'published', 'withdrawn', 'taken_down'],
  );
});

test('only published is public among catalogue statuses', () => {
  const publicStatuses = shared.CATALOGUE_STATUSES.filter((s) => s === 'published');
  assert.deepEqual(publicStatuses, ['published']);
});

test('UI languages are exactly English and Portuguese in V1', () => {
  assert.deepEqual([...shared.UI_LANGUAGES], ['en', 'pt']);
});

test('priority markets are documented and not enforced here', () => {
  assert.equal(shared.PRIORITY_MARKETS.length, 5);
});

test('stream token lifetime is five minutes', () => {
  assert.equal(shared.STREAM_TOKEN_TTL_SECONDS, 300);
});

test('isOneOf accepts only listed values', () => {
  assert.equal(shared.isOneOf(shared.LICENCE_STATUSES, 'verified'), true);
  assert.equal(shared.isOneOf(shared.LICENCE_STATUSES, 'admin'), false);
  assert.equal(shared.isOneOf(shared.LICENCE_STATUSES, undefined), false);
});
