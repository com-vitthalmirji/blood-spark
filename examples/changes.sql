SELECT id, expected, actual
FROM (
  SELECT id,
         sum(cents) FILTER (WHERE source = 'approved') AS expected,
         sum(cents) FILTER (WHERE source = 'item') AS actual,
         count_if(source = 'approved') AS approvals,
         count_if(source = 'item') AS items
  FROM VALUES
    ('approved', 'txn_A', 1200),
    ('approved', 'txn_B', -200),
    ('item', 'txn_B', -300),
    ('item', 'txn_A', 1300)
  AS entries(source, id, cents)
  GROUP BY id
)
WHERE approvals <> 1 OR items <> 1 OR NOT (expected <=> actual)
ORDER BY id
