-- The workshop from the demo. The last line shows its code, which is new every time. Keep it: only a fingerprint is stored.
with s as (insert into shops (name) values ('Tarn Cycles') returning id),
p as (insert into people select s.id, v.* from s, (values ('Edda', 0), ('Milo', 1), ('Priya', 2)) v),
x as (insert into parts (shop_id, id, name, size, look, qty, low, lot, supplier, price, place) select s.id, v.* from s, (values
  ('tube', 'Inner tube', '700×25', 'tube', 7, 3, 10, 'Fenwick Rubber', 320, 0), ('chain', 'Chain', '11 speed', 'chain', 6, 2, 6, 'Marsh & Pell', 1850, 1),
  ('pads', 'Brake pads', 'Disc, pair', 'pads', 4, 3, 12, 'Marsh & Pell', 740, 2), ('cable', 'Gear cable', '2.1 m', 'cable', 5, 4, 12, 'Orrin Cable Co.', 210, 3),
  ('tape', 'Bar tape', '2 rolls', 'tape', 8, 2, 8, 'Marsh & Pell', 1195, 4), ('sealant', 'Sealant', '120 ml', 'sealant', 3, 3, 6, 'Fenwick Rubber', 560, 5),
  ('tyre', 'Tyre', '700×28', 'tyre', 5, 2, 4, 'Fenwick Rubber', 2899, 6), ('spoke', 'Spokes', '292 mm, 20', 'spoke', 9, 4, 10, 'Orrin Cable Co.', 875, 7)) v),
c as materialized (select regexp_replace(right(replace(gen_random_uuid()::text, '-', ''), 16), '(....)(?=.)', '\1-', 'g') as code),
k as (insert into codes select fingerprint(c.code), s.id from s, c)
select code as workshop_code from c;
