-- Goodbooks-10k: star schema and analysis queries (SQLite)
-- Run against goodbooks.db after the ETL step.

-- =========================================================
-- 1. Star schema
-- =========================================================

DROP TABLE IF EXISTS fact_ratings;
DROP TABLE IF EXISTS fact_to_read;
DROP TABLE IF EXISTS dim_book;
DROP TABLE IF EXISTS dim_user;
DROP TABLE IF EXISTS dim_genre;
DROP TABLE IF EXISTS dim_period;

-- Genre dimension (surrogate key genre_id)
CREATE TABLE dim_genre AS
SELECT ROW_NUMBER() OVER (ORDER BY genre) AS genre_id,
       genre AS genre_name
FROM (SELECT DISTINCT genre FROM books);

-- Period dimension: decade and era (books with no year get an Unknown period)
CREATE TABLE dim_period AS
SELECT ROW_NUMBER() OVER (ORDER BY publication_decade) AS period_id,
       publication_decade AS decade,
       era
FROM (SELECT DISTINCT publication_decade, era FROM books);

-- Book dimension (IS instead of = so that NULL decades still match)
CREATE TABLE dim_book AS
SELECT b.book_id, b.title, b.main_author, b.authors, b.num_authors,
       b.original_publication_year AS pub_year, b.language_code,
       b.average_rating, b.work_ratings_count, b.work_text_reviews_count,
       b.pct_5_star, b.pct_negative, b.rating_std, b.review_rate,
       b.popularity_level, b.to_read_count, b.image_url,
       g.genre_id, p.period_id
FROM books b
JOIN dim_genre g  ON g.genre_name = b.genre
JOIN dim_period p ON p.decade IS b.publication_decade AND p.era = b.era;

-- User dimension
CREATE TABLE dim_user AS
SELECT user_id, num_ratings, avg_rating, rating_std, to_read_count, reader_type
FROM users;

-- Main fact table: one row per rating
CREATE TABLE fact_ratings AS
SELECT r.user_id, r.book_id, b.genre_id, b.period_id,
       r.rating,
       CASE WHEN r.rating >= 4 THEN 1 ELSE 0 END AS is_positive,
       r.rating_category
FROM ratings r
JOIN dim_book b ON b.book_id = r.book_id;

-- Second fact table: one row per "want to read"
CREATE TABLE fact_to_read AS
SELECT t.user_id, t.book_id, b.genre_id
FROM to_read t
JOIN dim_book b ON b.book_id = t.book_id;

-- Indexes on keys
CREATE UNIQUE INDEX ix_dim_book   ON dim_book(book_id);
CREATE UNIQUE INDEX ix_dim_user   ON dim_user(user_id);
CREATE UNIQUE INDEX ix_dim_genre  ON dim_genre(genre_id);
CREATE UNIQUE INDEX ix_dim_period ON dim_period(period_id);
CREATE INDEX ix_fr_book  ON fact_ratings(book_id);
CREATE INDEX ix_fr_user  ON fact_ratings(user_id);
CREATE INDEX ix_ftr_book ON fact_to_read(book_id);

-- =========================================================
-- 2. Integrity checks (every result must be 0)
-- =========================================================

SELECT (SELECT COUNT(*) FROM ratings) - (SELECT COUNT(*) FROM fact_ratings) AS ratings_lost;
SELECT (SELECT COUNT(*) FROM to_read) - (SELECT COUNT(*) FROM fact_to_read) AS to_read_lost;
SELECT COUNT(*) AS users_missing
FROM fact_ratings f LEFT JOIN dim_user u ON u.user_id = f.user_id
WHERE u.user_id IS NULL;
SELECT (SELECT COUNT(*) FROM books) - (SELECT COUNT(*) FROM dim_book) AS books_lost;
SELECT COUNT(*) - COUNT(DISTINCT book_id) AS duplicate_books FROM dim_book;

-- =========================================================
-- 3. Business questions
-- =========================================================

-- Q1. Which genres have the highest average rating, and how many books each?
SELECT g.genre_name AS genre,
       COUNT(*) AS books,
       ROUND(AVG(b.average_rating), 3) AS avg_rating,
       SUM(b.work_ratings_count) AS total_ratings
FROM dim_book b
JOIN dim_genre g ON g.genre_id = b.genre_id
WHERE g.genre_name <> 'Other'
GROUP BY g.genre_name
ORDER BY avg_rating DESC;

-- Q2. Ten most popular authors (3+ books) by total ratings
SELECT main_author AS author,
       COUNT(*) AS books,
       SUM(work_ratings_count) AS total_ratings,
       ROUND(AVG(average_rating), 3) AS avg_rating
FROM dim_book
GROUP BY main_author
HAVING COUNT(*) >= 3
ORDER BY total_ratings DESC
LIMIT 10;

-- Q3. Books and average rating by decade since 1900 (decades with 20+ books)
SELECT p.decade,
       COUNT(*) AS books,
       ROUND(AVG(b.average_rating), 3) AS avg_rating,
       ROUND(AVG(b.pct_5_star) * 100, 1) AS pct_5_star
FROM dim_book b
JOIN dim_period p ON p.period_id = b.period_id
WHERE p.decade >= 1900
GROUP BY p.decade
HAVING COUNT(*) >= 20
ORDER BY p.decade;

-- Q4. Ten books most users want to read
SELECT b.title, b.main_author AS author, g.genre_name AS genre,
       COUNT(*) AS want_to_read, b.average_rating
FROM fact_to_read f
JOIN dim_book  b ON b.book_id  = f.book_id
JOIN dim_genre g ON g.genre_id = f.genre_id
GROUP BY f.book_id
ORDER BY want_to_read DESC
LIMIT 10;

-- Q5. Rating behaviour by reader type
SELECT u.reader_type,
       COUNT(DISTINCT f.user_id) AS users,
       COUNT(*) AS ratings,
       ROUND(AVG(f.rating), 3) AS avg_rating,
       ROUND(100.0 * SUM(f.rating >= 4) / COUNT(*), 1) AS pct_positive,
       ROUND(100.0 * SUM(f.rating = 3)  / COUNT(*), 1) AS pct_neutral,
       ROUND(100.0 * SUM(f.rating <= 2) / COUNT(*), 1) AS pct_negative
FROM fact_ratings f
JOIN dim_user u ON u.user_id = f.user_id
GROUP BY u.reader_type;

-- Extra. Most divisive popular books (100,000+ ratings)
SELECT title, main_author AS author, average_rating,
       ROUND(rating_std, 2) AS rating_std,
       ROUND(pct_negative * 100, 1) AS pct_negative
FROM dim_book
WHERE work_ratings_count >= 100000
ORDER BY rating_std DESC
LIMIT 10;
