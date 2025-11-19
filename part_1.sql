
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
SELECT *
FROM ex_table_youtube_trending
LIMIT 10;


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



---------
