SELECT word, count(*) AS n
FROM (
  SELECT explode(split(line, ' ')) AS word
  FROM VALUES
    ('the quick brown fox'),
    ('the lazy dog'),
    ('the fox jumps over the lazy dog')
  AS lines(line)
)
GROUP BY word
ORDER BY n DESC, word
