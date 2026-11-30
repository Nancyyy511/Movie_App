// Full rules suite for the PROPOSED rules (local emulator only).
const project = process.argv[2];
const host = process.env.FIRESTORE_EMULATOR_HOST || '127.0.0.1:8080';
const base = `http://${host}/v1/projects/${project}/databases/(default)/documents`;
const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
const token = (uid, email) =>
  `${b64({ alg: 'none', typ: 'JWT' })}.${b64({
    iss: `https://securetoken.google.com/${project}`, aud: project, sub: uid, user_id: uid, email,
    iat: Math.floor(Date.now() / 1000), exp: Math.floor(Date.now() / 1000) + 3600,
    firebase: { sign_in_provider: 'password' },
  })}.`;
const u1 = token('u1', 'u1@test.com');
const u2 = token('u2', 'u2@test.com');
const docName = (p) => `projects/${project}/databases/(default)/documents/${p}`;
const S = (v) => ({ stringValue: v });
const I = (v) => ({ integerValue: String(v) });
const D = (v) => ({ doubleValue: v });
const N = { nullValue: null };
const hdr = (a) => ({ 'Content-Type': 'application/json', ...(a ? { Authorization: `Bearer ${a}` } : {}) });
const commit = (a, w) => fetch(`${base}:commit`, { method: 'POST', headers: hdr(a), body: JSON.stringify({ writes: [w] }) }).then((r) => r.status);
const get = (a, p) => fetch(`${base}/${p}`, { headers: hdr(a) }).then((r) => r.status);
const list = (a, parent, coll, allDescendants = false) =>
  fetch(`${base}${parent ? '/' + parent : ''}:runQuery`, {
    method: 'POST', headers: hdr(a),
    body: JSON.stringify({ structuredQuery: { from: [{ collectionId: coll, allDescendants }] } }),
  }).then((r) => r.status);
const ts = (...p) => p.map((f) => ({ fieldPath: f, setToServerValue: 'REQUEST_TIME' }));
const profile = (uid, email, extra = {}) => ({ uid: S(uid), name: S('Nour'), email: S(email), phoneNumber: N, avatarIndex: I(3), ...extra });
const createP = (a, uid, email, { fields, transforms = ts('createdAt', 'updatedAt') } = {}) =>
  commit(a, { update: { name: docName(`users/${uid}`), fields: fields ?? profile(uid, email) }, currentDocument: { exists: false }, updateTransforms: transforms });
const updateP = (a, uid, fields, { transforms = ts('updatedAt') } = {}) =>
  commit(a, { update: { name: docName(`users/${uid}`), fields }, updateMask: { fieldPaths: Object.keys(fields) }, currentDocument: { exists: true }, updateTransforms: transforms });
const movie = (id, extra = {}) => ({ movieId: I(id), title: S('Dune'), year: I(2021), posterUrl: S('https://img/x.jpg'), rating: D(8.1), ...extra });
const putMovie = (a, uid, coll, docId, fields, timeField, transforms) =>
  commit(a, { update: { name: docName(`users/${uid}/${coll}/${docId}`), fields }, updateTransforms: transforms ?? ts(timeField) });
const del = (a, path) => commit(a, { delete: docName(path) });
const withoutTitle = (m) => { const { title, ...rest } = m; return rest; };

const results = [];
let section = '';
const check = async (label, p, allowed) => {
  const s = await p;
  results.push({ section, label, s, ok: (s === 200) === allowed, allowed });
};

section = 'A. Profile (same 23 checks as the deployed rules)';
await check('unauthenticated create is denied', createP(null, 'u1', 'u1@test.com'), false);
await check('u2 cannot create a profile for u1', createP(u2, 'u1', 'u2@test.com'), false);
await check('create with an extra field is denied', createP(u1, 'u1', 'u1@test.com', { fields: profile('u1', 'u1@test.com', { role: S('admin') }) }), false);
await check('create without server timestamps is denied', createP(u1, 'u1', 'u1@test.com', { transforms: [] }), false);
await check("create with someone else's email is denied", createP(u1, 'u1', 'other@test.com'), false);
await check('create with avatarIndex 9 is denied', createP(u1, 'u1', 'u1@test.com', { fields: profile('u1', 'u1@test.com', { avatarIndex: I(9) }) }), false);
await check('u1 creates own valid profile', createP(u1, 'u1', 'u1@test.com'), true);
await check('u1 cannot create it twice (no overwrite)', createP(u1, 'u1', 'u1@test.com'), false);
await check('u1 reads own profile', get(u1, 'users/u1'), true);
await check('u2 cannot read u1', get(u2, 'users/u1'), false);
await check('unauthenticated read is denied', get(null, 'users/u1'), false);
await check('u1 updates name/phone/avatar', updateP(u1, 'u1', { name: S('New'), phoneNumber: S('0100'), avatarIndex: I(8) }), true);
await check('u1 can clear phone to null', updateP(u1, 'u1', { phoneNumber: N }), true);
await check('update changing uid is denied', updateP(u1, 'u1', { uid: S('u2') }), false);
await check('update changing email is denied', updateP(u1, 'u1', { email: S('x@test.com') }), false);
await check('update changing createdAt is denied', updateP(u1, 'u1', { createdAt: { timestampValue: '2020-01-01T00:00:00Z' } }), false);
await check('update without updatedAt timestamp is denied', updateP(u1, 'u1', { name: S('X') }, { transforms: [] }), false);
await check('update with empty name is denied', updateP(u1, 'u1', { name: S('') }), false);
await check('update with avatarIndex 9 is denied', updateP(u1, 'u1', { avatarIndex: I(9) }), false);
await check('update with wrong type is denied', updateP(u1, 'u1', { avatarIndex: S('3') }), false);
await check('u2 cannot update u1', updateP(u2, 'u1', { name: S('Hacked') }), false);
await check('profile delete is denied', del(u1, 'users/u1'), false);
await check('other collections are closed', get(u1, 'movies/x'), false);

for (const [coll, tf, other, letter] of [['watchlist', 'savedAt', 'watchedAt', 'B'], ['watchHistory', 'watchedAt', 'savedAt', 'C']]) {
  section = `${letter}. ${coll}`;
  await check('owner adds movie 101', putMovie(u1, 'u1', coll, '101', movie(101), tf), true);
  await check('owner re-saves movie 101 (update, no duplicate doc)', putMovie(u1, 'u1', coll, '101', movie(101), tf), true);
  await check('owner reads own entry', get(u1, `users/u1/${coll}/101`), true);
  await check(`owner lists own ${coll}`, list(u1, 'users/u1', coll), true);
  await check('other user cannot read the entry', get(u2, `users/u1/${coll}/101`), false);
  await check('other user cannot list it', list(u2, 'users/u1', coll), false);
  await check('other user cannot write into it', putMovie(u2, 'u1', coll, '102', movie(102), tf), false);
  await check('other user cannot delete from it', del(u2, `users/u1/${coll}/101`), false);
  await check('unauthenticated read denied', get(null, `users/u1/${coll}/101`), false);
  await check('unauthenticated list denied', list(null, 'users/u1', coll), false);
  await check('unauthenticated write denied', putMovie(null, 'u1', coll, '103', movie(103), tf), false);
  await check('movieId must equal the document ID', putMovie(u1, 'u1', coll, '104', movie(999), tf), false);
  await check('extra field denied', putMovie(u1, 'u1', coll, '105', movie(105, { secret: S('x') }), tf), false);
  await check('missing field (title) denied', putMovie(u1, 'u1', coll, '106', withoutTitle(movie(106)), tf), false);
  await check('missing server timestamp denied', putMovie(u1, 'u1', coll, '107', movie(107), tf, []), false);
  await check(`wrong timestamp field (${other}) denied`, putMovie(u1, 'u1', coll, '108', movie(108), other), false);
  await check('client-chosen time instead of server time denied', putMovie(u1, 'u1', coll, '109', movie(109, { [tf]: { timestampValue: '2020-01-01T00:00:00Z' } }), tf, []), false);
  await check('rating 11 denied', putMovie(u1, 'u1', coll, '110', movie(110, { rating: D(11) }), tf), false);
  await check('movieId as text denied', putMovie(u1, 'u1', coll, '111', movie(111, { movieId: S('111') }), tf), false);
  await check('negative movieId denied', putMovie(u1, 'u1', coll, '-5', movie(-5), tf), false);
  await check('title over 300 chars denied', putMovie(u1, 'u1', coll, '112', movie(112, { title: S('x'.repeat(301)) }), tf), false);
  await check('whole-number rating (int) accepted', putMovie(u1, 'u1', coll, '113', movie(113, { rating: I(7) }), tf), true);
  if (coll === 'watchlist') {
    await check('owner removes movie 101 (delete allowed)', del(u1, `users/u1/${coll}/101`), true);
  } else {
    await check('owner cannot delete a History entry (pending Part D)', del(u1, `users/u1/${coll}/101`), false);
  }
}

section = 'D. Default deny / listing';
await check('u2 creates own profile (setup)', createP(u2, 'u2', 'u2@test.com'), true);
await check('u1 cannot LIST the users collection', list(u1, null, 'users'), false);
await check('u1 cannot write another collection (movies/x)', commit(u1, { update: { name: docName('movies/x'), fields: { a: S('b') } } }), false);
await check('u1 cannot read an unknown sub-collection (users/u1/private/x)', get(u1, 'users/u1/private/x'), false);
await check('u1 cannot write an unknown sub-collection', commit(u1, { update: { name: docName('users/u1/private/x'), fields: { a: S('b') } } }), false);
await check('u1 cannot list another collection (movies)', list(u1, null, 'movies'), false);
await check('collection-group query on watchlist (all users) denied', list(u1, null, 'watchlist', true), false);

let last = '';
for (const r of results) {
  if (r.section !== last) { console.log(`\n${r.section}`); last = r.section; }
  console.log(`  ${r.ok ? 'PASS' : 'FAIL'}  [${r.s}] ${r.allowed ? 'ALLOW' : 'DENY '} ${r.label}`);
}
const failed = results.filter((r) => !r.ok).length;
console.log(`\nRULES SUITE: ${results.length - failed}/${results.length} passed`);
process.exit(failed ? 1 : 0);
