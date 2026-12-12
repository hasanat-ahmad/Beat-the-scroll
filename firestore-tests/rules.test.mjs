// Security rules tests for firestore.rules, run against the emulator.
// From the repository root:
//   (cd firestore-tests && npm install)
//   firebase emulators:exec --only firestore --project demo-bts \
//     "node firestore-tests/rules.test.mjs firestore.rules"
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, setDoc, updateDoc, getDocs, collection, writeBatch, Timestamp, serverTimestamp, increment, query, orderBy } from 'firebase/firestore';
import { readFileSync } from 'fs';

const env = await initializeTestEnvironment({
  projectId: 'demo-bts',
  // emulators:exec sets FIRESTORE_EMULATOR_HOST.
  firestore: {
    rules: readFileSync(process.argv[2] ?? 'firestore.rules', 'utf8'),
    host: (process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080').split(':')[0],
    port: Number((process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080').split(':')[1]),
  },
});
let failures = 0;
async function check(name, p, ok) {
  try { await (ok ? assertSucceeds(p) : assertFails(p)); console.log('PASS', name); }
  catch (e) { failures++; console.log('FAIL', name, e.message.slice(0, 300)); }
}
const min = 60e3, now = Date.now();
const ts = (ms) => Timestamp.fromMillis(ms);

await env.clearFirestore();
await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  await setDoc(doc(db, 'users/ali'), { displayName: 'Ali', dailyGoalMinutes: 60, totalPoints: 10, createdAt: Timestamp.now() });
  await setDoc(doc(db, 'leaderboard/ali'), { displayName: 'Ali', totalPoints: 10, updatedAt: Timestamp.now() });
});
const ali = env.authenticatedContext('ali').firestore();
const bob = env.authenticatedContext('bob').firestore();

function save(db, id, { start, end, minutes = 25, points, running, status = 'completed', profile = true, gained, endField }) {
  const b = writeBatch(db);
  const pts = points ?? (status === 'completed' ? minutes : 0);
  b.set(doc(db, `users/ali/sessions/${id}`), {
    durationSeconds: minutes * 60, runningSeconds: running ?? minutes * 60, status, awardedPoints: pts,
    startedAt: ts(start), completedAt: ts(end), recordedAt: serverTimestamp() });
  if (profile) b.update(doc(db, 'users/ali'), { totalPoints: increment(gained ?? pts), lastSessionId: id, lastSessionEnd: ts(endField ?? end) });
  return b.commit();
}

// Two sessions done offline earlier today, uploaded now in order.
await check('offline session 1 uploads', save(ali, 's1', { start: now - 120*min, end: now - 95*min }), true);
await check('offline session 2 uploads after it', save(ali, 's2', { start: now - 90*min, end: now - 60*min }), true);
await check('re-sent upload denied', save(ali, 's2', { start: now - 90*min, end: now - 60*min }), false);
await check('overlapping session denied', save(ali, 's3', { start: now - 70*min, end: now - 40*min }), false);
await check('session ending in the future denied', save(ali, 's4', { start: now - 20*min, end: now + 10*min }), false);
await check('wall time shorter than length denied', save(ali, 's5', { start: now - 30*min, end: now - 20*min }), false);
await check('not fully run denied', save(ali, 's6', { start: now - 50*min, end: now - 20*min, running: 600 }), false);
await check('extra points denied', save(ali, 's7', { start: now - 50*min, end: now - 20*min, gained: 99 }), false);
await check('wrong points on session denied', save(ali, 's8', { start: now - 50*min, end: now - 20*min, points: 99, gained: 99 }), false);
await check('older than a week denied', save(ali, 's9', { start: now - 8*24*60*min, end: now - 8*24*60*min + 30*min }), false);
await check('completed without profile update denied', save(ali, 's10', { start: now - 50*min, end: now - 20*min, profile: false }), false);
await check('cancelled session saved without points', save(ali, 'c1', { start: now - 15*min, end: now - 10*min, status: 'cancelled', running: 120, profile: false }), true);
await check('points without a session denied', updateDoc(doc(ali, 'users/ali'), { totalPoints: increment(5) }), false);
await check('moving lastSessionEnd back denied', updateDoc(doc(ali, 'users/ali'), { lastSessionEnd: ts(0) }), false);
await check('goal edit allowed', updateDoc(doc(ali, 'users/ali'), { dailyGoalMinutes: 90 }), true);
await check('third session allowed', save(ali, 's11', { start: now - 50*min, end: now - 20*min }), true);
// Profile is now 10 + 25 + 25 + 25 = 85; leaderboard still 10.
await check('leaderboard increment out of step denied', setDoc(doc(ali, 'leaderboard/ali'), { totalPoints: increment(25), updatedAt: serverTimestamp() }, { merge: true }), false);
await check('publish exact entry', setDoc(doc(ali, 'leaderboard/ali'), { displayName: 'Ali', totalPoints: 85, updatedAt: serverTimestamp() }), true);
await check('session then leaderboard increment in step', (async () => {
  await save(ali, 's12', { start: now - 15*min, end: now - 1*min, minutes: 10 });
  await setDoc(doc(ali, 'leaderboard/ali'), { totalPoints: increment(10), updatedAt: serverTimestamp() }, { merge: true });
})(), true);
await check('other user reads leaderboard', getDocs(query(collection(bob, 'leaderboard'), orderBy('totalPoints', 'desc'))), true);
await check('other user writes my entry denied', setDoc(doc(bob, 'leaderboard/ali'), { displayName: 'Ali', totalPoints: 95, updatedAt: serverTimestamp() }), false);
await check('other user reads my sessions denied', getDocs(collection(bob, 'users/ali/sessions')), false);
await check('session update denied', updateDoc(doc(ali, 'users/ali/sessions/s1'), { awardedPoints: 100 }), false);
await check('clock 1 min fast allowed', save(ali, 'f1', { start: now, end: now + 1*min, minutes: 1 }), true);
await env.cleanup();
console.log(failures ? `${failures} FAILED` : 'ALL PASSED');
process.exit(failures ? 1 : 0);
