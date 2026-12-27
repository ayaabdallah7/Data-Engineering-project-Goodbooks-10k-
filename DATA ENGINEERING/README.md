# Goodbooks-10k Data Engineering Pipeline

A Python pipeline that takes the raw Goodbooks-10k files, checks them against 8 data-quality rules, cleans them, adds new features, loads them into a SQLite star schema, and answers five business questions with SQL.

**Course:** Data Engineering (908402), Al al-Bayt University, Semester 1, 2026/2027
**Instructor:** Dr. Mohammad Aloun
**Platform:** Python 3 on Kaggle Notebooks (pandas, SQLite, matplotlib, pyarrow), as approved by the instructor

## Team and contributions

|Member|Student ID|Parts built|
|-|-|-|
|\[HALA SAAD]|\[230090123]|Data quality rules and checks, cleaning, feature engineering, ETL pipeline (`extract`, `clean`, `engineer`, `load`), presentation|
|\[AYA ABDULLAH]|\[2350908001]|Star schema and integrity checks, five business questions in SQL, summary statistics, charts and dashboard, CSV vs Parquet comparison, results and conclusion|

## Data source

**Goodbooks-10k** by Zygmunt Zając: the 10,000 most-rated books on Goodreads, collected up to late 2017.

* Kaggle: https://www.kaggle.com/datasets/zygmunt/goodbooks-10k (the version used here)
* GitHub: https://github.com/zygmuntz/goodbooks-10k

The data is not stored in this repository; the notebooks read it from Kaggle.

|File|Rows|Content|
|-|-|-|
|books.csv|10,000|Book metadata|
|ratings.csv|981,756|One user's 1–5 star rating of one book|
|to\_read.csv|912,705|Books a user marked "to read"|
|tags.csv|34,252|Tag ID to tag name|
|book\_tags.csv|999,912|How many users put each tag on each book|

## How to run

1. Open [Kaggle](https://www.kaggle.com), create a new notebook, and choose **File → Import Notebook**.
2. Import `notebooks/01\_data\_quality\_cleaning\_etl.ipynb`.
3. Click **Add Input** and add the dataset `zygmunt/goodbooks-10k`.
4. Click **Run All**. The ETL writes `/kaggle/working/output/goodbooks.db` and the cleaned CSV files.
5. Repeat steps 1–4 with `notebooks/02\_star\_schema\_sql\_analysis.ipynb`. Its first cell re-runs the ETL, so it also works on its own.
6. Results and charts are saved to `/kaggle/working/analysis/` and zipped as `analysis\_results.zip`.

To run locally instead: `pip install -r requirements.txt`, download the dataset into a folder under `/kaggle/input/`, or change the path in the `extract()` function.

No passwords, keys or tokens are used anywhere in the code.

## Pipeline

|Step|Zone|What happens|
|-|-|-|
|1. Extract|Raw|Read the five raw CSV files, unchanged|
|2. Data quality|Raw|Check 8 rules and record the results|
|3. Clean|Clean|Fix keys, types, codes, duplicates and invalid values|
|4. Feature engineering|Clean|Add 13 book columns, a users table and a rating category|
|5. Load|Clean|Save every table as CSV and into `goodbooks.db` with indexes|
|6. Star schema|Curated|Build fact and dimension tables and check their integrity|
|7. Analysis|Curated|Answer five questions with SQL; charts and dashboard|

Steps 1 and 3–5 run as one function, `run\_etl()` (about 15 seconds for about 3 million rows).

## Data quality rules

|#|Rule|Raw data|After cleaning|
|-|-|-|-|
|R1|Each book has a unique ID|Pass|Pass|
|R2|Every rating is between 1 and 5|Pass|Pass|
|R3|A user rates a book only once|Fail: 1,644 exact copies, 2,278 repeated pairs|Pass|
|R4|A tag count is never negative|Fail: 6 rows with −1|Pass|
|R5|Every rated book exists in books|Pass|Pass|
|R6|Every tag on a book exists in tags|Pass|Pass|
|R7|One code per language|Fail: English in 5 codes|Pass|
|R8|Average rating matches star counts|Pass|Pass|

Cleaning removed 2,925 rows in total (0.3% of ratings).

## Star schema

|Table|Type|Rows|Keys|
|-|-|-|-|
|fact\_ratings|Fact|978,845|user\_id, book\_id, genre\_id, period\_id|
|fact\_to\_read|Fact|912,705|user\_id, book\_id, genre\_id|
|dim\_book|Dimension|10,000|book\_id|
|dim\_user|Dimension|53,417|user\_id|
|dim\_genre|Dimension|19|genre\_id|
|dim\_period|Dimension|84|period\_id|

All six integrity checks return 0. The SQL is in `sql/queries.sql`.

## Business questions and answers

1. **Which genres are rated highest?** Comics (4.23), Poetry (4.17) and Children (4.16); Humor is lowest (3.80). Fantasy is the largest genre (1,302 books).
2. **Who are the most popular authors?** J.K. Rowling leads with 17.0 million ratings, almost double Stephen King (9.2 million), who has four times as many books.
3. **How did books and ratings change by decade?** The 2000s and 2010s hold 64% of books since 1900. Ratings stay between 3.98 and 4.08; the 1940s are highest (4.083).
4. **Which books do most users want to read?** The Book Thief (2,772 users). Demand does not follow rating: The Alchemist (3.82) is wanted almost as much as A Game of Thrones (4.45).
5. **Do heavy readers rate differently?** Heavy readers are 26% of users but write 72% of ratings, and give slightly fewer positive ratings (65.9% vs 68.2% for light readers).

## Performance: CSV vs Parquet

|Format|Size (MB)|Write (s)|Read all (s)|Read one column (s)|
|-|-|-|-|-|
|CSV|28.36|2.146|0.380|0.216|
|Parquet|2.97|0.302|0.132|0.008|

Parquet is 9.5× smaller and 27× faster when reading one column.

## Repository contents

```
notebooks/     01\_data\_quality\_cleaning\_etl.ipynb, 02\_star\_schema\_sql\_analysis.ipynb
sql/           queries.sql: star schema, integrity checks, business questions
results/       CSV result of every question, checks and comparison
charts/        PNG charts and the dashboard
docs/          Report (PDF) and presentation
screenshots/   Screenshots of each step running on Kaggle
```

## Limitations

* ratings.csv is a sample of about 100 ratings per book, so book comparisons use `average\_rating`.
* Each book gets one genre.
* 11% of books have no language code.
* The data ends in late 2017.

