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
    COUNT(DISTINCT video_id) AS video_score           --  COUNTING CAHNELL TITILE WITH MOST DISTINCT VIDEOS
FROM table_youtube_final                                
GROUP BY channeltitle               
ORDER BY video_score DESC       -- APPLYING FILTER 
LIMIT 1;  -- Vijay Television -> 2049


