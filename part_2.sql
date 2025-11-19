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
WHERE tf.category_title IS NULL;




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
               PARTITION BY video_id, trending_date,country         -- FINDING THE DUPLICATES AND STORING THEM IN A TABLE
                                                                    --  USING RANK NUMBER GREATER THAN 1 (REPEAT)
               ORDER BY view_count DESC
           ) AS rn
    FROM table_youtube_final
)
WHERE rn > 1;


-- 8 Delete duplicates from table_youtube_final
DELETE FROM table_youtube_final
USING table_youtube_duplicates
WHERE table_youtube_final.id = table_youtube_duplicates.id;         -- USING THE ID COLUMN AS IT IS UNIQUE


  -- 9 Verify row count is 2,597,494
  
SELECT COUNT(*) AS total_rows
FROM table_youtube_final;
