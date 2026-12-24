// Runs the real migration on Postgres in memory.
import { PGlite } from '@electric-sql/pglite'
import assert from 'node:assert/strict'
import { randomUUID as uuid } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { before, test } from 'node:test'
const read = (p) => readFileSync(new URL(p, import.meta.url), 'utf8')
const pg = await PGlite.create(), [one, two, stranger, other, guesser] = Array.from({ length: 5 }, uuid)
const as = (uid, sql, params = []) => pg.transaction(async (tx) => {
  await tx.query(`select set_config('request.jwt.claims', $1, true)`, [uid ? JSON.stringify({ sub: uid }) : ''])
  await tx.exec(`set local role ${uid ? 'authenticated' : 'anon'}`)
  return (await tx.query(sql, params)).rows
})
const no = (p, why) => assert.rejects(p, (e) => (assert.match(e.message, why instanceof RegExp ? why : new RegExp(`^${why}$`)), true))
const a = (kind, part, n = 1, of = null, by = 'Edda') => ({ id: uuid(), kind, part, by, at: new Date().toISOString(), n, of })
const act = (x, who = one) => as(who, 'select act($1)', [x])
const shop = async (who = one) => (await as(who, 'select my_shop() s'))[0].s
const qty = async (id) => (await shop()).parts.find((p) => p.id === id).qty
const join = async (u, code) => (await as(u, 'select join_shop($1) why', [code]))[0].why
let code
before(async () => {
  for (const f of ['auth_stub.sql', '../migrations/20261224000000_init.sql']) await pg.exec(read(f))
  code = (await pg.exec(read('../seed.sql'))).at(-1).rows[0].workshop_code
  await pg.exec(`with s as (insert into shops (name) values ('Next door') returning id), p as (insert into people select id, 'Edda' from s), x as (insert into parts (shop_id, id, name, low, lot, supplier, price, qty) select id, 'tube', 'Tube', 1, 1, 'X', 1, 5 from s) insert into codes select fingerprint('next-door'), id from s`)
  for (const u of [one, two, stranger, other, guesser]) await pg.query('insert into auth.users values ($1)', [u])
  for (const [u, c] of [[one, code], [two, ` ${code.replaceAll('-', '').toUpperCase()} `], [other, 'next-door']]) assert.equal(await join(u, c), null)
})
test('taking lowers the stock, and the same take sent again does not', async () => {
  const t = a('take', 'tube', 2); await act(t); await act(t); await act(t, two); assert.equal(await qty('tube'), 5)
})
test('stock never goes below nothing', async () => {
  await no(act(a('take', 'chain', 7)), 'none'); assert.equal(await qty('chain'), 6)
  const r = await Promise.allSettled(Array.from({ length: 9 }, (_, i) => act(a('take', 'chain'), i % 2 ? one : two)))
  assert.equal(r.filter((x) => x.status === 'fulfilled').length, 6); assert.equal(await qty('chain'), 0)
  await assert.rejects(pg.exec(`update parts set qty = -1 where id = 'chain'`), /never_below_nothing/)
})
test('a take goes back once, whole, and only what was taken', async () => {
  const t = a('take', 'tape', 3); await act(t); await no(act(a('back', 'tape', 2, t.id)), 'gone'); await no(act(a('back', 'spoke', 3, t.id)), 'gone')
  await act(a('back', 'tape', 3, t.id)); assert.equal(await qty('tape'), 8); await no(act(a('back', 'tape', 3, t.id)), 'gone'); await no(act(a('back', 'tape', 1, uuid())), 'gone')
})
test('one red card: sent once, comes back once', async () => {
  const s = a('send', 'sealant', 6); await act(s); await act(s); await no(act(a('send', 'sealant', 6), two), 'sent')
  const c = a('arrive', 'sealant', 5, s.id); await act(c); await act(c); assert.equal(await qty('sealant'), 8)
  await no(act(a('arrive', 'sealant', 5, s.id)), 'gone'); assert.equal(await qty('sealant'), 8)
  const o = (await shop()).orders[0]; assert.deepEqual([o.qty, o.came, o.by], [6, 5, 'Edda']); await act(a('send', 'sealant', 6))
})
test('no nonsense amounts', async () => {
  for (const n of [0, -3, 100001]) await no(act(a('take', 'tyre', n)), 'unknown')
  await no(act({ ...a('take', 'tyre'), kind: 'steal' }), 'unknown'); await no(act(a('take', 'tyre', 1, uuid())), 'unknown'); assert.equal(await qty('tyre'), 5)
})
test('a phone with a wrong clock cannot write in the future', async () => {
  const t = { ...a('take', 'spoke'), at: '2199-01-01T00:00:00Z' }; await act(t); assert.ok(Date.parse((await shop()).acts.find((x) => x.id === t.id).at) <= Date.now() + 1000)
})
test('a stranger gets nothing', async () => {
  assert.equal(await shop(stranger), null); await no(act(a('take', 'tube'), stranger), 'notYours'); assert.equal(await join(stranger, 'guess'), 'notYours')
  await no(as(null, 'select my_shop()'), /permission denied/); assert.equal((await as(stranger, 'select * from acts')).length, 0)
})
test('one workshop cannot touch another', async () => {
  const before = await qty('tube'); await act(a('take', 'tube'), other); assert.equal(await qty('tube'), before); await no(act(a('take', 'spoke'), other), 'gone')
  assert.equal((await as(other, 'select * from acts')).length, 1); await no(act(a('take', 'tube', 1, null, 'Milo'), other), 'notYours')
  const t = a('take', 'tube'); await act(t); await no(act(a('back', 'tube', 1, t.id), other), 'gone'); await no(act(t, other), 'unknown')
})
test('nobody writes to a table directly', async () => {
  for (const q of ['update parts set qty = 99', 'insert into members select auth.uid(), id from shops', 'delete from acts', 'select * from codes', 'select * from parts', 'select * from tries', 'delete from tries', `select fingerprint('x')`]) await no(as(one, q), /permission denied/)
})
test('what was written down stays', async () => { await assert.rejects(pg.exec('update acts set n = n + 1'), /never changed/) })
test('the code is long, and new for every workshop', () => { assert.match(code, /^[0-9a-f]{4}(-[0-9a-f]{4}){3}$/); assert.doesNotMatch(read('../seed.sql'), new RegExp(code)) })
test('five wrong codes, then a wait, even for the right one', async () => {
  for (let i = 0; i < 5; i++) assert.equal(await join(guesser, `guess ${i}`), 'notYours')
  assert.equal(await join(guesser, code), 'wait'); assert.equal(await shop(guesser), null)
  await pg.query(`update tries set since = now() - interval '16 minutes' where user_id = $1`, [guesser])
  assert.equal(await join(guesser, 'once more'), 'notYours'); assert.equal(await join(guesser, code), null); assert.equal((await shop(guesser)).name, 'Tarn Cycles')
  assert.equal((await pg.query('select * from tries where user_id = $1', [guesser])).rows.length, 0)
})
