SELECT count_if(approved_count <> 1 OR item_count <> 1 OR approved <> actual)
       + IF(sum(actual) = 1000, 0, 1) AS discrepancies
FROM (
  SELECT id,
         count_if(source = 'approved') AS approved_count,
         count_if(source = 'item') AS item_count,
         sum(IF(source = 'approved', cents, 0)) AS approved,
         sum(IF(source = 'item', cents, 0)) AS actual
  FROM VALUES
    ('approved', 'txn_A', 1200),
    ('approved', 'txn_B', -200),
    ('item', 'txn_B', -300),
    ('item', 'txn_A', 1300)
  AS entries(source, id, cents)
  GROUP BY id
)
