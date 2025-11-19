
-- CREATE DATABASE project_1;    -- NEED TO BE RUNN ONLY ONCE UNNCOMMENT IT IF RUNNING FOR FIRST TIME 
USE DATABASE project_1;
CREATE OR REPLACE STAGE stage_project
URL='azure://doombuoyz.blob.core.windows.net/project1'
CREDENTIALS=(AZURE_SAS_TOKEN='<YOUR_AZURE_SAS_TOKEN>')
;

list @stage_project;

CREATE OR REPLACE FILE FORMAT file_format_csv
TYPE = 'CSV'
FIELD_DELIMITER = ','
SKIP_HEADER = 1
NULL_IF = ('\\N', 'NULL', 'NUL', '')
FIELD_OPTIONALLY_ENCLOSED_BY = '"'
;

CREATE OR REPLACE EXTERNAL TABLE ex_table_youtube_trending
(
video_id VARCHAR AS (value:c1::VARCHAR),
    title VARCHAR AS (value:c2::VARCHAR),
    publishedAt DATE AS (value:c3::DATE),
    channelId VARCHAR AS (value:c4::VARCHAR),
    channelTitle VARCHAR AS (value:c5::VARCHAR),
    categoryId INT AS (value:c6::INT),
    trending_date DATE AS (value:c7::DATE),
    view_count INT AS (value:c8::INT),
    likes INT AS (value:c9::INT),
    dislikes INT AS (value:c10::INT),
    comment_count INT AS (value:c11::INT),
    country VARCHAR AS (SPLIT_PART(SPLIT_PART(METADATA$FILENAME, '/', -1), '_', 1))
)

WITH LOCATION = @stage_project
FILE_FORMAT = file_format_csv
PATTERN = '.*[.]csv';

---- show ex_table_youtube_trending
-- SELECT *
-- FROM ex_table_youtube_trending
-- LIMIT 10;


CREATE OR REPLACE TABLE table_youtube_trending AS
SELECT
 video_id,
  title,
  publishedAt,
  channelId,
  channelTitle,
  categoryId,
  trending_date,
  view_count,
  likes,
  dislikes,
  comment_count,
  country
FROM ex_table_youtube_trending;

-- show table_youtube_trending
-- SELECT *
-- FROM table_youtube_trending
-- LIMIT 10;


--------------------------------------------------------------------------

CREATE OR REPLACE FILE FORMAT file_format_json
TYPE = 'JSON'
STRIP_OUTER_ARRAY = TRUE
IGNORE_UTF8_ERRORS = TRUE;

CREATE OR REPLACE EXTERNAL TABLE ex_table_youtube_category
WITH LOCATION = @stage_project
FILE_FORMAT = (TYPE=JSON)
PATTERN = '.*[.]json';

-- show the ex_table_youtube_category content
-- SELECT *
-- FROM ex_table_youtube_category
-- LIMIT 15;

-- show the unpacked data in the ex_table_youtube_category with correct format
-- SELECT 
--   category.value:id::VARCHAR AS id,
--   category.value:kind::VARCHAR AS kind,
--   category.value:etag::VARCHAR AS etag,
--   category.value:snippet.assignable::BOOLEAN AS assignable,
--   category.value:snippet.channelId::VARCHAR AS channelId,
--   category.value:snippet.title::VARCHAR AS title
-- FROM ex_table_youtube_category,
-- LATERAL FLATTEN(input => value:items) AS category;



-- show the country name
-- SELECT 
--   SPLIT_PART(SPLIT_PART(METADATA$FILENAME, '/', -1), '_', 1) AS country
-- FROM ex_table_youtube_category;

CREATE OR REPLACE TABLE table_youtube_category AS
SELECT
  -- Extract country code from filename
  SPLIT_PART(SPLIT_PART(METADATA$FILENAME, '/', -1), '_', 1) AS country,

  -- Extract category content
  category.value:id::VARCHAR AS categoryid,
  category.value:snippet.title::VARCHAR AS category_title

FROM ex_table_youtube_category,
LATERAL FLATTEN(input => value:items) AS category;

-- shows the table_youtube_category table
SELECT *
FROM table_youtube_category
LIMIT 15;

-------------------------------------------------------------------------------------

CREATE OR REPLACE TABLE table_youtube_final AS
SELECT 
    UUID_STRING() AS id,
    yt.video_id,
    yt.title,
    yt.publishedAt,
    yt.channelId,
    yt.channelTitle,
    yt.categoryId,
    cat.category_title,
    yt.trending_date,
    yt.view_count,
    yt.likes,
    yt.dislikes,
    yt.comment_count,
    yt.country
FROM table_youtube_trending yt
LEFT JOIN table_youtube_category cat
  ON (yt.categoryId = cat.categoryId
 AND yt.country= cat.country);



----------
-- show the table_youtube_final table content
-- SELECT *
-- FROM table_youtube_final
-- LIMIT 10;

-- count the number of rows in the final table
SELECT COUNT(*) AS RecordCount
FROM table_youtube_final; --> 2667041



---------  END OF PART 1 


USE DATABASE project_1;
-- 1️ Find category_title duplicates (ignoring category_id)
SELECT category_title
FROM table_youtube_category
GROUP BY category_title
HAVING COUNT(DISTINCT categoryid) > 1; --Comedy


-- 2️ Find category_title that appears in only one country
SELECT category_title
FROM table_youtube_category
GROUP BY category_title
HAVING COUNT(DISTINCT country) = 1; --Nonprofits & Activism

-- 3️ Find category_id of missing category_titles in table_youtube_final
SELECT DISTINCT c.categoryid
FROM table_youtube_category c
WHERE c.category_title NOT IN (
    SELECT DISTINCT category_title
    FROM table_youtube_final
    WHERE category_title IS NOT NULL
);


-- 4️ Update table_youtube_final to replace NULL category_title with placeholder
UPDATE table_youtube_final tf
SET category_title = tf.categoryid
WHERE tf.category_title IS NULL;------


-- 5️ Find videos without a channel title (return only title)
SELECT title
FROM table_youtube_final
WHERE channeltitle IS NULL;

-- 6️ Delete records with video_id = '#NAME?'
DELETE FROM table_youtube_final
WHERE video_id = '#NAME?';

-- 7 Create table_youtube_duplicates with “bad” duplicates
CREATE OR REPLACE TABLE table_youtube_duplicates AS
SELECT *
FROM (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY video_id, trending_date,country             -- FINDING THE DUPLICATES AND STORING THEM IN A TABLE
                                                                    --  USING RANK NUMBER GREATER THAN 1 (REPEAT)
               ORDER BY view_count DESC
           ) AS rn
    FROM table_youtube_final
)
WHERE rn > 1;


-- 8 Delete duplicates from table_youtube_final
DELETE FROM table_youtube_final
USING table_youtube_duplicates
WHERE table_youtube_final.id = table_youtube_duplicates.id;             -- USING THE ID COLUMN AS IT IS UNIQUE


  -- 9 Verify row count is 2,597,494
  
SELECT COUNT(*) AS total_rows
FROM table_youtube_final;
----- END OF PART 2 


-- 1) 3 most viewed videos for each country in the Gaming category
USE DATABASE project_1;
WITH ranked_videos AS (
    SELECT 
        country,
        title,                      -- SELECTING THE COLUMNS TO DISPLAY
        channeltitle,
        view_count,
        
        ROW_NUMBER() OVER (             -- RANKING THEM TO FIND THE TOP 3 
            PARTITION BY country           -- FILTERING BY COUNTRY AS ASKED
            ORDER BY view_count DESC
        ) AS rank
    FROM table_youtube_final
    WHERE category_title = 'Gaming'         -- FILTERING BY GAMING AND GIVEN TRENDING DATEF
      AND trending_date = '2024-04-01'
)
SELECT *
FROM ranked_videos
WHERE rank <= 3                     -- FILTRING TO GET TOP 3 RANKINGS
ORDER BY country, rank;             -- ORDERING THE RESULTS BY COUNTRY AND RANK


-- 2) For each country, count the number of distinct video with a title containing the word “BTS” (case insensitive) and order the result by count in a descending order

SELECT 
    country,                    -- SELECTING THE COLUMN TO DISPLAY
    COUNT(DISTINCT video_id) AS ct
FROM table_youtube_final
WHERE LOWER(title) LIKE '%bts%'    -- THIS WILL HELP US CAPTURE ALL WORDS WITH ANY TYPE OF BTS EG. "BTS ", "BtS", "  BTS" ETC.
GROUP BY country                -- FILTERING BY COUNTRY 
ORDER BY ct DESC;           -- ARRAINGING IN DESCDING ORDER TO SHOW THE HIGHEST FIRST


-- 3) For each country, year and month (in a single column) and only for the yearbefore2024, which video is the most viewed and what is its likes_ratio*100(defined as the percentage of likes against view_count) truncated to 2 decimals. Order the result by year_month and country
WITH filtered AS (
    SELECT *,
           TO_CHAR(trending_date, 'YYYY-MM') AS year_month  -- DEFINING THE CORRECT USABLE FORMAT FOR YEAR AND MONTH
    FROM table_youtube_final
    WHERE EXTRACT(YEAR FROM trending_date) = 2024    -- FILTERING FOR YEAR 2024 ONLY
),
ranked AS (
    SELECT *,
           ROW_NUMBER() OVER (                  -- RANKING SO WE CAN GET THE TOP 1ST
               PARTITION BY country, year_month   -- ORDERING TH RESULT BY YEAR_MONTH AND COUNTRY
               ORDER BY view_count DESC
           ) AS rn
    FROM filtered
)
SELECT 
    country,
    year_month,
    title,
    channelTitle,           -- SELECTING THE COLUMNS TO DISPLAY
    category_title,
    view_count,
    ROUND((likes / view_count) * 100, 2) AS likes_ratio     -- USING ROUNDING OF TO 2 DECIMAL PLACES 
FROM ranked
WHERE rn = 1
ORDER BY year_month, country;        -- ORDERING TH RESULT BY YEAR_MONTH AND COUNTRY

-- 4) For each country, which category_title has the most distinct videos and what is its percentage (22 decimals) out of the total distinct number of videos of that country? Only look at the data from2022. Order the result by category_title and country.
WITH filtered AS (
    SELECT *
    FROM table_youtube_final
    WHERE EXTRACT(YEAR FROM trending_date) >= 2022          -- WE ONLY SEE DATA FROM 2022 AND AHED
),
category_counts AS (
    SELECT                              -- FINDING THE CATEGORY COUNTS FOR EACH CATEGORY TITLE FOR EACH COUNTRY
        country,
        category_title,
        COUNT(DISTINCT video_id) AS total_category_video
    FROM filtered
    GROUP BY country, category_title
),
country_totals AS (
    SELECT 
        country,                                    -- FINDIN THE VIDEOS COUNT PER EACH COUNTRY 
        COUNT(DISTINCT video_id) AS total_country_video
    FROM filtered
    GROUP BY country
),
joined AS (
    SELECT 
        c.country,
        c.category_title,
        c.total_category_video,             -- SELECTING COLUMNS TO DISPLAY
        t.total_country_video,
        ROUND((c.total_category_video::NUMERIC / t.total_country_video) * 100, 2) AS percentage                     -- FINDING THE PERCENTAGE ASKED IN QUESTION
    FROM category_counts c
    JOIN country_totals t ON c.country = t.country              -- JOINING CATEGORY COUNTS WITH COUNTRY TOTAL
),
ranked AS (
    SELECT *,                               
           ROW_NUMBER() OVER (
               PARTITION BY country                             -- RANKING BY POPULARITY 
               ORDER BY total_category_video DESC
           ) AS rn
    FROM joined
)
SELECT 
    country,
    category_title,
    total_category_video,
    total_country_video,            --- SELECTING THE COLUMNS TO DISPLAY
    percentage
FROM ranked
WHERE rn = 1
ORDER BY category_title, country;   -- ORDERING BY CATEGORY TITLE AND COUTNRY

-- 5) Which channeltitle has produced the most distinct videos and what is this number

SELECT 
    channeltitle,
    COUNT(DISTINCT video_id) AS video_score           --  COUNTING CHANELL TITILE WITH MOST DISTINCT VIDEOS
FROM table_youtube_final                                
GROUP BY channeltitle               
ORDER BY video_score DESC       -- APPLYING FILTER 
LIMIT 1;  -- Vijay Television -> 2049





------------------------------------------------------------ part 4 
------ which category is fastest to makes it to trending for each country
SELECT country,
       categoryId,
       ROUND(AVG(DATEDIFF(day, publishedAt, trending_date)), 2) AS avg_days_to_trend        -- rounding off to get average days it took to trend
FROM table_youtube_trending
WHERE publishedAt IS NOT NULL               -- adding conditions so that even if the data is refreshed the pipeline is executable
  AND trending_date IS NOT NULL
  AND categoryId NOT IN (10, 24)  -- Exclude Music & Entertainment
GROUP BY country, categoryId
QUALIFY ROW_NUMBER() OVER (PARTITION BY country ORDER BY avg_days_to_trend ASC) = 1         -- selecting the top fastest 
ORDER BY country;  -- averagae is 4 days combining all countries


-- which category is sloweest to makes it to trending for each country
SELECT country,
       categoryId,
       ROUND(AVG(DATEDIFF(day, publishedAt, trending_date)), 2) AS avg_days_to_trend     -- rounding off to get average days it took to trend
FROM table_youtube_trending
WHERE publishedAt IS NOT NULL
  AND trending_date IS NOT NULL                           -- adding conditions so that even if the data is refreshed the pipeline is executable
  AND categoryId NOT IN (10, 24)  -- Exclude Music & Entertainment
  GROUP BY country, categoryId
QUALIFY ROW_NUMBER() OVER (PARTITION BY country ORDER BY avg_days_to_trend DESC) = 1     -- selecting the top slowest 
ORDER BY country; -- average is 5 days combining all countries

-- now lets see how many days it took for the most viewed video to trend for each country
SELECT country,
       video_id,
       title,                               -- Selecting the important columns to display
       categoryId,
       view_count,
       DATEDIFF(day, publishedAt, trending_date) AS days_to_trend
FROM (
    SELECT country,
           video_id,
           title,
           categoryId,                          
           publishedAt,
           trending_date,
           view_count,
           ROW_NUMBER() OVER (PARTITION BY country ORDER BY view_count DESC) AS rank            -- filtering to show only top 1 viewed
    FROM table_youtube_trending
    WHERE publishedAt IS NOT NULL
      AND trending_date IS NOT NULL                                 -- making code error proof if you find null value when new data is added
      AND categoryId NOT IN (10, 24)  -- Exclude Music & Entertainment
) ranked
WHERE rank = 1
ORDER BY country;  -- average 14 days combining all countries 


-- now lets see how many days it took for the most liked video to trend for each country

SELECT country,
       video_id,
       title,
       categoryId,                              -- Selecting the important columns to display
       likes,
       DATEDIFF(day, publishedAt, trending_date) AS days_to_trend
FROM (
    SELECT country,
           video_id,
           title,
           categoryId,
           publishedAt,
           trending_date,
           likes,
           ROW_NUMBER() OVER (PARTITION BY country ORDER BY likes DESC) AS rank             -- filtering to show only top 1 liked
    FROM table_youtube_trending
    WHERE publishedAt IS NOT NULL
      AND trending_date IS NOT NULL                             -- making code error proof if you find null value when new data is added
      AND categoryId NOT IN (10, 24)  -- Exclude Music & Entertainment
) ranked
WHERE rank = 1
ORDER BY country;   -- average 14.5 days combining all countries 


--- so we decide to only consider latest videos to find the trending category ie. from 2024 onwards

-- which category has the most views for each country from 2024
SELECT *
FROM (
  SELECT 
    country,
    categoryId,
    SUM(view_count) AS total_views,         -- viewing most viewed videos in each country
    ROW_NUMBER() OVER (
      PARTITION BY country 
      ORDER BY total_views DESC
    ) AS rank
  FROM table_youtube_trending
  WHERE trending_date >= '2024-04-01'
    AND categoryId NOT IN (10, 24)  -- Exclude Music & Entertainment
  GROUP BY country, categoryId
) ranked
WHERE rank <= 1
ORDER BY country, rank;
-- which category has the most likes for each country from 2024

SELECT *
FROM (
  SELECT 
    country,
    categoryId,
    SUM(likes) AS total_likes,         -- viewing most liked videos in each country
    ROW_NUMBER() OVER (
      PARTITION BY country 
      ORDER BY total_likes DESC
    ) AS rank
  FROM table_youtube_trending
  WHERE trending_date >= '2024-04-01'  --- from 2024 for latest trends
    AND categoryId NOT IN (10, 24)  -- Exclude Music & Entertainment
  GROUP BY country, categoryId
) ranked
WHERE rank <= 1
ORDER BY country, rank;




