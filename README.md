# Trending YouTube Videos - Streaming with Snowflake and Azure

## Big Data Engineering Project

---

## Table of Contents
- [Aim](#aim)
- [Introduction to the Dataset](#introduction-to-the-dataset)
- [PART 1: Data Ingestion](#part-1-data-ingestion)
- [PART 2: Data Cleaning](#part-2-data-cleaning)
- [PART 3: Data Analysis](#part-3-data-analysis)
- [PART 4: Business Question](#part-4-business-question)
- [Results](#results)

---

## Aim

The goal of this project is to analyze a dataset (made of CSVs and JSON files) by using a Data Lakehouse with Snowflake. We use Azure to upload the data in a storage container, ingest the data into the Data Lakehouse, perform data transformation, and finally analyze it.

---

## Introduction to the Dataset

YouTube maintains a list of the top trending videos on the platform. According to Variety magazine, "To determine the year's top-trending videos, YouTube uses a combination of factors including measuring users' interactions (e.g. number of views, shares, comments and likes)."

A dataset with a daily record of the top trending YouTube videos has been extracted through the YouTube API and made available on Kaggle: [YouTube Trending Video Dataset](https://www.kaggle.com/rsrishav/youtube-trending-video-dataset)

This dataset includes several months (from 2020-08-12 to 2024-04-15) of data of daily trending YouTube videos. Data is included for the **IN, US, GB, DE, CA, FR, BR, MX, KR, and JP** regions (India, USA, Great Britain, Germany, Canada, France, Brazil, Mexico, South Korea, and Japan respectively), with up to 200 listed trending videos per day.

Each region's data is in a separate file. Data includes:
- Video title
- Channel title
- Published time
- Views, likes, and dislikes
- Comment count

The data also includes a `category_id` field, which varies between regions. To retrieve the categories for a specific video, find it in the associated JSON. One such file is included for each of the 10 regions in the dataset.

---

## PART 1: Data Ingestion

**SQL File:** `part_1.sql` contains all the code used in Snowflake for Part 1.

### 1. Dataset Acquisition
- Downloaded the compressed YouTube trending dataset and category mapping files from the provided links:
  - **Trending data:** [Download Link](https://drive.google.com/file/d/14xKzN4MEtCr1lZ_8w0JKwBTCjoCBLlL/view?usp=sharing)
  - **Category data:** [Download Link](https://drive.google.com/file/d/1uhkOwCCQK7LoER6tXZpsVbIfArCJomJ/view?usp=sharing)

### 2. Cloud Storage Setup
- Uploaded both datasets into Azure Blob Storage container, ensuring public access was disabled and SAS tokens were configured securely.

### 3. Snowflake Initialization
- Created a new database named `project_1` and defined a stage called `stage_project` pointing to Azure storage using the correct SAS token.
- **Note:** Azure Blob Storage was selected as the cloud storage solution due to its seamless integration with Snowflake, enabling efficient ingestion of large-scale CSV and JSON files as external tables. Its robust security features and lifecycle management ensure data integrity and long-term accessibility, making it the best choice for this data lakehouse project.

### 4. External Table Creation
- Since the country information was stored in file names, we extracted country names from the file names and created a new column using a query. Then we created two external tables including the country column:
  - `ex_table_youtube_trending` for the CSV files containing daily trending video data with the right datatype.
  - `ex_table_youtube_category` for the JSON files mapping `category_id` to `category_title`.
- **Note:** We initially explored the dataset using SELECT statements to understand its structure and content. Based on this exploration, we selected appropriate data formats and data types for each column in the subsequent transformation steps.
- **Note:** The `ex_table_youtube_category` table contained packed nested arrays of the required data. We used LATERAL FLATTEN to create the required format for the data in the next stage.

### 5. Structured Table Transformation
- Transferred the data from external tables into internal Snowflake tables:
  - `table_youtube_trending`: Created internal table by copying data from external table with the right datatypes.
  - `table_youtube_category`: Created an internal table by transforming data from the external table using LATERAL FLATTEN to unpack nested arrays.
- **Note:** The result of the SELECT statement did not exactly match the output observed during table creation, as Snowflake does not guarantee row order unless explicitly specified. However, the values were verified by referencing the exact queries from the PDF.

### 6. Final Table Construction
- Joined internal tables `table_youtube_trending` and `table_youtube_category` on `country` and `category_id` columns, ensuring no records were lost.
- Added a new column `id` using `UUID_STRING()` function for unique identification.
- Final table `table_youtube_final` contained **2,667,041 rows**.
- **Note:** Using the country column from the second table during the merge resulted in missing values. To prevent this, we retained the country column from the left table when performing the LEFT JOIN, ensuring data completeness.
- **Note:** Found that external tables take longer to query than internal tables. Making internal tables helped reduce the query running time significantly.

---

## PART 2: Data Cleaning

**SQL File:** `part_2.sql` contains all the code used in Snowflake for Part 2.

### 1. Identified Duplicate Category Titles
- Queried `table_youtube_category` to find `category_title` column values that appear under multiple `categoryids`. **Result:** "Comedy" was found to be duplicated across category IDs.

### 2. Found Unique Country-Specific Categories
- Retrieved `category_titles` that appear in only one country. **Result:** "Nonprofits & Activism" appears in only one country.

### 3. Detected Missing Category Titles in Final Table
- Identified `categoryids` from `table_youtube_category` that were missing in `table_youtube_final`. **Result:** Got a list of `category_id`.

### 4. Replaced NULL Category Titles
- Updated `table_youtube_final` to fill in missing `category_title` values using their corresponding `categoryid`.

### 5. Found Videos Missing Channel Titles
- Queried `table_youtube_final` for videos with NULL `channeltitle`, returning only their title.

### 6. Removed Invalid Records
- Deleted rows from `table_youtube_final` where `video_id` = '#NAME?'.

### 7. Isolated Duplicate Records
- Created a new table `table_youtube_duplicates` using `ROW_NUMBER()` to identify duplicates based on `video_id`, `country`, and `trending_date`, keeping only those with rn > 1 (rank).

### 8. Deleted Duplicates from Final Table
- Removed the identified duplicates from `table_youtube_final` using the unique `id` column and `table_youtube_duplicates` table.
- **Note:** Removing the identified duplicates using the `table_youtube_duplicates` table and `video_id`, country filters would delete duplicates and their first occurrences as well. So we instead used the `id` column which had unique UUID and was successfully able to delete duplicates.

### 9. Validated Final Row Count
- Confirmed that `table_youtube_final` contains exactly **2,597,494 rows** after cleaning.

---

## PART 3: Data Analysis

**SQL File:** `part_3.sql` contains all the code used in Snowflake for Part 3.

### 1. Top 3 Most Viewed Gaming Videos per Country on 2024-04-01
Used `ROW_NUMBER()` to rank videos by `view_count` within each country for the Gaming category on the specified trending date.

**Key Finding:**
- The most viewed gaming videos on 2024-04-01 were consistently from the **Clash Royale** channel in six countries: Brazil (BR), Canada (CA), Germany (DE), France (FR), Great Britain (GB), and the United States (US). This pattern highlights Clash Royale's strong international appeal and content strategy that resonates widely across diverse audiences in the gaming category.

### 2. Count of Distinct Videos with "BTS" in Title (Case-Insensitive)
Filtered titles using `LOWER(title) LIKE '%bts%'` and counted distinct `video_ids` per country.

**Key Finding:**
- The top five countries with the highest number of distinct videos related to BTS are South Korea (KR), India (IN), United States (US), Canada (CA), and Mexico (MX). Among them, South Korea leads significantly, with a count that is 37.5% higher than India, the second-ranking country. This trend strongly reflects BTS's cultural influence in Korea.

### 3. Most Viewed Video per Country and Month for Year 2024 with Likes Ratio
Extracted `year_month` from `trending_date`, filtered for year 2024, and calculated `likes_ratio * 100` truncated to 2 decimals.

**Key Findings:**
- **MrBeast** consistently appears as the most viewed creator across nearly all countries and months in 2024. His videos like "Survive 100 Days Trapped, Win $500,000", "Face Your Biggest Fear To Win $800,000", "I Survived 7 Days In An Abandoned City" are top performers in Entertainment, showing strong global appeal and high engagement. This suggests a universal content strategy that transcends cultural boundaries.
- **Rockstar Games** takes the lead in the US with the GTA VI Trailer, which had the highest view count overall (166M) and an impressive likes ratio of 6.73. This indicates that franchise hype is a key driver.
- The video "Discord Loot Boxes are here." appears as the most viewed in DE, GB, MX, and US in April 2024, with view counts exceeding 1.4 billion, but a surprisingly low likes ratio of 0.01. This suggests high click-through but less engagement, possibly due to curiosity.

### 4. Category with Most Distinct Videos per Country from 2022
Filtered data from 2022, grouped by country and `category_title`, counted distinct `video_ids`, and calculated percentage of total distinct videos per country (2 decimals).

**Key Findings:**
- **Entertainment** is the leading category in most countries, particularly in India (42.35%), South Korea (33.75%), and Japan (32.10%), suggesting audiences are heavily engaged with entertainment content.
- Canada (CA) and the United States (US) are the only countries where **Gaming** is the top category by distinct video count. This reflects a strong gaming culture and possibly higher production of gaming-related content.

### 5. Channel with Most Distinct Videos
Aggregated distinct `video_ids` by `channeltitle`.

**Key Finding:**
- The channel **Vijay Television** has produced an impressive **2,049 distinct trending videos**, far surpassing most other creators. This high volume indicates a consistent and frequent content release schedule—often daily or even multiple times per day. Such regular output, paired with strong audience engagement, suggests that viewers are not only satisfied but also loyal to the channel. This combination of consistency and popularity likely enhances the channel's visibility within YouTube's trending algorithm, reinforcing its dominant presence on the platform.

---

## PART 4: Business Question

**SQL File:** `part_4.sql` contains all the code used in Snowflake for Part 4.

### Question:
If you were to launch a new YouTube channel tomorrow, which category (excluding "Music" and "Entertainment") of video will you be trying to create to have them appear in the top trend of YouTube? Will this strategy work in every country?

### Analysis:

#### 1. How long does it take for videos to become trending?

**a. Minimum time to get into trending:**
- Calculated the minimum time using published and trending dates for each country.
- **Result:** On average, it takes a minimum of **4 days** for a video to make it into trending videos.

**b. Maximum time to get into trending:**
- Calculated the maximum time using published and trending dates for each country.
- **Result:** On average, the longest it takes is **5 days** for videos to make it into trending videos.

#### 2. Time to trending for the most viewed video

- Analyzed how long it takes for the most viewed video in each country to become trending.
- **Result:** On average, it takes **14 days** to become trending.
- **Interesting Finding:** The longest time recorded was 37 days, suggesting videos can grow their view count gradually over time and is not always sudden, indicating some latent factors for trends.

#### 3. Time to trending for the most liked videos

- Analyzed how long it takes for the most liked videos in each country to become trending.
- **Result:** On average, it takes **14.5 days** to become trending.
- **Interesting Finding:** The longest time recorded was 37 days, suggesting videos can grow their like count gradually over time and is not always sudden, indicating some latent factors for trends.

**Note:** Taking all above findings into account, we decided to use the subset of data with the most recent trending dates (after 2024) to capture the latest trends.

#### 4. Which category has the most views in every country after 2024?

- **Result:** Category **22** (People & Blogs) has the most views in all nations.

#### 5. Which category has the most likes in every country after 2024?

- **Result:** Category **22** (People & Blogs) has the most likes in all nations.

---

## Results

If I were launching a new YouTube channel tomorrow with the goal of trending globally, excluding the dominant "Music" (ID 10) and "Entertainment" (ID 24) categories, I would confidently choose **"People & Blogs" (ID 22)**. 

This category consistently ranks #1 in total views and likes across all countries, with an impressive average view count of **1.4 billion views**, making it the most strategic choice for broad international reach.

### Key Takeaways:
- **Category 22 (People & Blogs)** demonstrates universal appeal across all analyzed countries
- This strategy would work effectively in every country based on the data analysis
- The category shows strong engagement metrics (both views and likes)
- Content in this category has the potential to trend within 4-14 days on average

---

## Project Files

- `part_1.sql` - Data Ingestion code
- `part_2.sql` - Data Cleaning code
- `part_3.sql` - Data Analysis code
- `part_4.sql` - Business Question analysis code

---

## Technologies Used

- **Snowflake** - Data Lakehouse platform
- **Azure Blob Storage** - Cloud storage solution
- **SQL** - Data querying and transformation
- **YouTube API** - Data source

---

## Setup Instructions

1. Configure Azure Blob Storage with your datasets
2. Update the SAS token in the SQL files with your credentials
3. Create Snowflake database: `CREATE DATABASE project_1;`
4. Execute the SQL files in order: `part_1.sql` → `part_2.sql` → `part_3.sql` → `part_4.sql`

---

## Notes

- Credentials have been removed from this repository for security purposes
- Replace `<YOUR_AZURE_SAS_TOKEN>` with your actual Azure SAS token before execution
- Ensure proper access permissions are configured in both Azure and Snowflake
