-- Databricks notebook source
---Step 1: Exploratory Data Analysis------------------------------------------------------------------------------------------------------------------------------
----------------------------------------1.View first 10 rows of the dataset
--Date column in Timestamp format (but theres no specific time specified, so need to convert to Date format)
--Sales and Cost of Sales columns are in Floats format (decimals), with approximately 10 decimals- need to round off to 2 decimal places during aggregation
--Quantity Sold as Integer format
SELECT * 
FROM `workspace`.`fnb_sales_casestudy`.`sales_case_study_2021_1` 
LIMIT 10;

---------------------------------------2.Count the total number of rows of the dataset
--There are 1053 rows in the dataset
SELECT COUNT(*) AS no_of_rows
FROM `workspace`.`fnb_sales_casestudy`.`sales_case_study_2021_1`;

---------------------------------------3.Check for NULL values in all columns
--There are no NULL values in the Date column
SELECT * 
FROM `workspace`.`fnb_sales_casestudy`.`sales_case_study_2021_1` 
WHERE Date IS NULL;

--There are no NULL values in the Quantitative columns
SELECT * 
FROM `workspace`.`fnb_sales_casestudy`.`sales_case_study_2021_1` 
WHERE Sales IS NULL OR `Cost Of Sales` IS NULL OR `Quantity Sold` IS NULL;

---------------------------------------4.Check the Date ranges
--Minimum year of manufacture is 2013-12-30T00:00:00.000+00:00 
--Maximum manufacture year is 2016-11-16T00:00:00.000+00:00
SELECT MIN(Date) AS minimum_date,
MAX(Date) AS maximum_date
FROM `workspace`.`fnb_sales_casestudy`.`sales_case_study_2021_1`;

---------------------------------------5.Checking the lowest and highest Sales or Revenue
--The lowest Sales is 20495.113025005001 and the highest Sales is 846678.388160804050
SELECT MIN(Sales) AS lowest_sales,
MAX(Sales) AS highest_sales
FROM `workspace`.`fnb_sales_casestudy`.`sales_case_study_2021_1`;

---------------------------------------6.Checking the lowest and highest Cost of Sales
--The lowest Cost of Sales is 18375.052607697839 and the highest Cost of Sales is 872081.585003521060
SELECT MIN(`Cost Of Sales`) AS lowest_costOfsales,
MAX(`Cost Of Sales`) AS highest_costOfsales
FROM `workspace`.`fnb_sales_casestudy`.`sales_case_study_2021_1`;

---------------------------------------7.Checking the lowest and highest Quantity sold
--The lowest Quantity Sold is 508 and the highest Quantity Sold is 26410
SELECT MIN(`Quantity Sold`) AS lowest_QuantitySold,
MAX(`Quantity Sold`) AS highest_QuantitySold
FROM `workspace`.`fnb_sales_casestudy`.`sales_case_study_2021_1`;

---Step 2: Combining functions to get a clean and enhanced dataset-----------------------------------------------------------------------------------------------------
--Extracting the day name, month name and day of month, Aggregate the data (COUNT the Distinct id's and calculate Revenue)
--Create new columns using case statement to enhance the table for better insights (day_classification, time_buckets(i.e time_classification), spend_buckets)
--7 new columns added: day_name, month_name, day_of_month, day_classification, time_classification, Revenue and spend_buckets

-------------------------------------------------
WITH daily_metrics AS (
    SELECT 
        TO_DATE(Date) AS sale_date,
        Sales,
        `Cost Of Sales`,
        `Quantity Sold`,
        
        -- Date Dimensions
        YEAR(TO_DATE(Date)) AS sale_year,
        MONTHNAME(TO_DATE(Date)) AS month_name,
        DAYNAME(TO_DATE(Date)) AS day_name,
        QUARTER(TO_DATE(Date)) AS sale_quarter,
        
        CASE 
            WHEN DAYNAME(TO_DATE(Date)) IN ('Sun', 'Sat') THEN 'Weekend'
            ELSE 'Weekday'
        END AS day_classification,
        
        CASE 
            WHEN QUARTER(TO_DATE(Date)) = 1 THEN 'Quarter 1'
            WHEN QUARTER(TO_DATE(Date)) = 2 THEN 'Quarter 2'
            WHEN QUARTER(TO_DATE(Date)) = 3 THEN 'Quarter 3'
            WHEN QUARTER(TO_DATE(Date)) = 4 THEN 'Quarter 4'
        END AS quarter_name,

        -- Daily Level Calculations
        (`Cost Of Sales` / `Quantity Sold`) AS Daily_Unit_Cost,
        (Sales / `Quantity Sold`) AS Daily_Unit_Price,
        (Sales - `Cost Of Sales`) AS Daily_Gross_Profit,
        (((Sales - `Cost Of Sales`) / Sales) * 100) AS Daily_Pct_Gross_Profit,
        ((((Sales / `Quantity Sold`) - (`Cost Of Sales` / `Quantity Sold`)) / (Sales / `Quantity Sold`)) * 100)  AS Daily_Pct_Gross_Profit_Per_Unit
        
    FROM `workspace`.`fnb_sales_casestudy`.`sales_case_study_2021_1`),
baseline_pricing AS (
    -- Median unit price used as baseline threshold for promos
    SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY Daily_Unit_Price) AS median_unit_price
    FROM daily_metrics),
overall_totals AS (
    -- Totals used to compute overall volume-weighted average price (Question 2)
    SELECT 
        SUM(Sales) AS total_sales,
        SUM(`Quantity Sold`) AS total_quantity
    FROM `workspace`.`fnb_sales_casestudy`.`sales_case_study_2021_1`)
SELECT 
    d.sale_date,
    d.sale_year,
    d.month_name,
    d.day_name,
    d.sale_quarter,
    d.day_classification,
    d.quarter_name,
    d.Sales,
    d.`Cost Of Sales`,
    d.`Quantity Sold`,
    
    --Daily Unit Cost
    ROUND(d.Daily_Unit_Cost, 2) AS daily_unit_cost,
    
    -- Q1: Daily Sales Price per Unit
    ROUND(d.Daily_Unit_Price, 2) AS daily_sales_price_per_unit,
    
    -- Q2: Average Unit Sales Price of this Product (Overall Volume-Weighted)
    ROUND(t.total_sales / t.total_quantity, 2) AS overall_avg_unit_sales_price,
    
    --Daily Gross Profit (Rand)
    ROUND(d.Daily_Gross_Profit, 2) AS daily_gross_profit,
    
    -- Q3: Daily % Gross Profit
    ROUND(d.Daily_Pct_Gross_Profit, 2) AS daily_pct_gross_profit,
    
    -- Q4: Daily % Gross Profit per Unit
    ROUND(d.Daily_Pct_Gross_Profit_Per_Unit, 2) AS daily_pct_gross_profit_per_unit,
 
    -- Promotional Period Classification
    CASE 
        WHEN d.Daily_Unit_Price <= (b.median_unit_price * 0.90) THEN 'Promo / Special'
        ELSE 'Regular Price'
    END AS price_category

FROM daily_metrics d
CROSS JOIN baseline_pricing b
CROSS JOIN overall_totals t

GROUP BY 
    d.sale_date,
    d.sale_year,
    d.month_name,
    d.day_name,
    d.sale_quarter,
    d.day_classification,
    d.quarter_name,
    d.Sales,
    d.`Cost Of Sales`,
    d.`Quantity Sold`,
    d.Daily_Unit_Cost,
    d.Daily_Unit_Price,
    d.Daily_Gross_Profit,
    d.Daily_Pct_Gross_Profit,
    d.daily_pct_gross_profit_per_unit,
    b.median_unit_price,
    t.total_sales,
    t.total_quantity

ORDER BY d.sale_date ASC;