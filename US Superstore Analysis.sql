/*
===============================================================================
US SUPERSTORE SALES & PROFITABILITY ANALYSIS
===============================================================================
Database       : PostgreSQL
Dataset        : US Superstore
Source table   : US_superstore
Purpose        : Explore sales, product profitability, customers, discounts,
                 and regional performance.

NOTES
1. Run this file after connecting to the database containing US_superstore.
2. The discount column is treated as a decimal (for example, 0.20 = 20%).
3. Profitability is calculated using aggregated product profit, not individual
   transaction rows.
4. The inactive-customer query uses 2017 as the final year in this dataset.
===============================================================================
*/


-- =============================================================================
-- 01. SALES PERFORMANCE ANALYSIS
-- =============================================================================

-- 1.1 Sales by Region
SELECT
    region,
    SUM(sales) AS total_sales
FROM US_superstore
GROUP BY region
ORDER BY total_sales DESC;


-- 1.2 Sales and Profit by Year
SELECT
    DATE_TRUNC('year', order_date)::DATE AS sales_year,
    SUM(sales) AS total_sales,
    SUM(profit) AS total_profit
FROM US_superstore
GROUP BY DATE_TRUNC('year', order_date)
ORDER BY sales_year;


-- 1.3 Top 10 Products by Sales
SELECT
    product_name,
    SUM(sales) AS total_sales
FROM US_superstore
GROUP BY product_name
ORDER BY total_sales DESC
LIMIT 10;


-- 1.4 Region with the Highest Average Order Value
SELECT
    region,
    ROUND(SUM(sales) / NULLIF(COUNT(DISTINCT order_id), 0), 2) AS average_order_value
FROM US_superstore
GROUP BY region
ORDER BY average_order_value DESC
LIMIT 1;


-- 1.5 Most Profitable Product
SELECT
    product_name,
    SUM(profit) AS total_profit
FROM US_superstore
GROUP BY product_name
ORDER BY total_profit DESC
LIMIT 1;


-- 1.6 Month-over-Month Sales Growth
WITH monthly_sales AS (
    SELECT
        DATE_TRUNC('month', order_date)::DATE AS sales_month,
        SUM(sales) AS total_sales
    FROM US_superstore
    GROUP BY DATE_TRUNC('month', order_date)
),
previous_month_sales AS (
    SELECT
        sales_month,
        total_sales,
        LAG(total_sales) OVER (ORDER BY sales_month) AS previous_month_sales
    FROM monthly_sales
)
SELECT
    sales_month,
    total_sales,
    previous_month_sales,
    ROUND(
        (total_sales - previous_month_sales) * 100.0
        / NULLIF(previous_month_sales, 0),
        2
    ) AS month_over_month_sales_growth_pct
FROM previous_month_sales
ORDER BY sales_month;


-- =============================================================================
-- 02. PRODUCT PROFITABILITY ANALYSIS
-- =============================================================================

-- 2.1 Product Sub-Category with the Lowest Profit Margin
SELECT
    sub_category,
    ROUND(SUM(profit) * 100.0 / NULLIF(SUM(sales), 0), 2) AS profit_margin_pct
FROM US_superstore
GROUP BY sub_category
ORDER BY profit_margin_pct ASC
LIMIT 1;


-- 2.2 Sub-Category with the Highest Profit Margin
-- Profit margin is calculated from aggregated profit and sales.
SELECT
    sub_category,
    ROUND(SUM(profit) * 100.0 / NULLIF(SUM(sales), 0), 2) AS profit_margin_pct
FROM US_superstore
GROUP BY sub_category
ORDER BY profit_margin_pct DESC
LIMIT 1;


-- 2.3 Profit by Product (All Products)
SELECT
    product_name,
    SUM(profit) AS total_profit
FROM US_superstore
GROUP BY product_name
ORDER BY total_profit DESC;


-- 2.4 Five Sub-Categories with the Lowest Profit Margins
SELECT
    sub_category,
    ROUND(SUM(profit) * 100.0 / NULLIF(SUM(sales), 0), 2) AS profit_margin_pct
FROM US_superstore
GROUP BY sub_category
ORDER BY profit_margin_pct ASC
LIMIT 5;


-- 2.5 High-Sales, Low-Profit Product Analysis
-- Finds products in the top 100 by sales that have a profit margin below 5%.
WITH product_performance AS (
    SELECT
        product_name,
        SUM(sales) AS total_sales,
        SUM(profit) AS total_profit,
        ROUND(SUM(profit) * 100.0 / NULLIF(SUM(sales), 0), 2) AS profit_margin_pct
    FROM US_superstore
    GROUP BY product_name
),
product_ranking AS (
    SELECT
        product_name,
        total_sales,
        total_profit,
        profit_margin_pct,
        RANK() OVER (ORDER BY total_sales DESC) AS sales_rank,
        CASE
            WHEN profit_margin_pct < 5 THEN 'Low profit margin'
            WHEN profit_margin_pct < 15 THEN 'Moderate profit margin'
            ELSE 'High profit margin'
        END AS profitability_status
    FROM product_performance
)
SELECT
    product_name,
    total_sales,
    total_profit,
    profit_margin_pct,
    sales_rank,
    profitability_status
FROM product_ranking
WHERE sales_rank <= 100
  AND profit_margin_pct < 5
ORDER BY total_sales DESC;


-- 2.6 Top 10 Products Contributing to Business Losses
WITH product_losses AS (
    SELECT
        product_name,
        SUM(sales) AS total_sales,
        SUM(profit) AS total_profit
    FROM US_superstore
    GROUP BY product_name
    HAVING SUM(profit) < 0
),
loss_ranking AS (
    SELECT
        product_name,
        total_sales,
        total_profit,
        ABS(total_profit) AS total_loss,
        RANK() OVER (ORDER BY total_profit ASC) AS loss_rank,
        ROUND(
            ABS(total_profit) * 100.0
            / NULLIF(SUM(ABS(total_profit)) OVER (), 0),
            2
        ) AS loss_contribution_pct
    FROM product_losses
)
SELECT
    product_name,
    total_sales,
    total_profit,
    total_loss,
    loss_contribution_pct,
    loss_rank
FROM loss_ranking
ORDER BY total_loss DESC
LIMIT 10;


-- 2.7 Product Categories with the Highest Share of Loss-Making Products
WITH product_performance AS (
    SELECT
        category,
        product_id,
        SUM(profit) AS total_profit
    FROM US_superstore
    GROUP BY category, product_id
)
SELECT
    category,
    COUNT(*) AS total_products,
    COUNT(*) FILTER (WHERE total_profit < 0) AS loss_making_products,
    ROUND(
        COUNT(*) FILTER (WHERE total_profit < 0) * 100.0
        / NULLIF(COUNT(*), 0),
        2
    ) AS loss_making_product_pct
FROM product_performance
GROUP BY category
ORDER BY loss_making_product_pct DESC;


-- 2.8 High-Sales, Low-Profit Sub-Category Analysis
-- Identifies sub-categories with a profit margin below 5%.
SELECT
    sub_category,
    SUM(sales) AS total_sales,
    SUM(profit) AS total_profit,
    ROUND(SUM(profit) * 100.0 / NULLIF(SUM(sales), 0), 2) AS profit_margin_pct
FROM US_superstore
GROUP BY sub_category
HAVING SUM(profit) * 100.0 / NULLIF(SUM(sales), 0) < 5
ORDER BY total_sales DESC;


-- 2.9 Products with Declining Sales in Consecutive Years
WITH product_sales AS (
    SELECT
        product_name,
        EXTRACT(YEAR FROM order_date)::INT AS sales_year,
        SUM(sales) AS total_sales
    FROM US_superstore
    GROUP BY product_name, EXTRACT(YEAR FROM order_date)
),
previous_sales AS (
    SELECT
        product_name,
        sales_year,
        total_sales,
        LAG(total_sales) OVER (
            PARTITION BY product_name
            ORDER BY sales_year
        ) AS previous_year_sales,
        LAG(sales_year) OVER (
            PARTITION BY product_name
            ORDER BY sales_year
        ) AS previous_year
    FROM product_sales
),
sales_growth AS (
    SELECT
        product_name,
        sales_year,
        total_sales,
        previous_year_sales,
        ROUND(
            (total_sales - previous_year_sales) * 100.0
            / NULLIF(previous_year_sales, 0),
            2
        ) AS sales_growth_pct
    FROM previous_sales
    WHERE sales_year = previous_year + 1
)
SELECT
    product_name,
    sales_year,
    total_sales,
    previous_year_sales,
    sales_growth_pct
FROM sales_growth
WHERE sales_growth_pct < 0
ORDER BY sales_growth_pct ASC;


-- 2.10 Top Three Products by Sales in Each Category
WITH category_sales AS (
    SELECT
        category,
        product_name,
        SUM(sales) AS total_sales
    FROM US_superstore
    GROUP BY category, product_name
),
product_ranking AS (
    SELECT
        category,
        product_name,
        total_sales,
        DENSE_RANK() OVER (
            PARTITION BY category
            ORDER BY total_sales DESC
        ) AS sales_rank
    FROM category_sales
)
SELECT
    category,
    product_name,
    total_sales,
    sales_rank
FROM product_ranking
WHERE sales_rank <= 3
ORDER BY category, sales_rank;


-- 2.11 Product Profitability Classification
-- Classifies each product using its total profit across all records.
WITH product_profit AS (
    SELECT
        product_id,
        SUM(profit) AS total_profit
    FROM US_superstore
    GROUP BY product_id
)
SELECT
    COUNT(*) AS total_products,
    COUNT(*) FILTER (WHERE total_profit > 0) AS profitable_products,
    COUNT(*) FILTER (WHERE total_profit < 0) AS loss_making_products,
    COUNT(*) FILTER (WHERE total_profit = 0) AS break_even_products
FROM product_profit;


-- =============================================================================
-- 03. CUSTOMER ANALYSIS
-- =============================================================================

-- 3.1 Customer Sales Ranking and Sales Contribution
WITH customer_sales AS (
    SELECT
        customer_name,
        SUM(sales) AS total_sales
    FROM US_superstore
    GROUP BY customer_name
),
customer_ranking AS (
    SELECT
        customer_name,
        total_sales,
        ROUND(
            total_sales * 100.0 / NULLIF(SUM(total_sales) OVER (), 0),
            2
        ) AS sales_contribution_pct,
        RANK() OVER (ORDER BY total_sales DESC) AS customer_rank
    FROM customer_sales
)
SELECT
    customer_name,
    total_sales,
    sales_contribution_pct,
    customer_rank
FROM customer_ranking
ORDER BY customer_rank;


-- 3.2 One-Time vs Repeat Customer Analysis
WITH customer_order_count AS (
    SELECT
        customer_name,
        COUNT(DISTINCT order_id) AS total_orders
    FROM US_superstore
    GROUP BY customer_name
),
customer_type_summary AS (
    SELECT
        CASE
            WHEN total_orders = 1 THEN 'One-time customer'
            ELSE 'Repeat customer'
        END AS customer_type,
        COUNT(*) AS total_customers
    FROM customer_order_count
    GROUP BY
        CASE
            WHEN total_orders = 1 THEN 'One-time customer'
            ELSE 'Repeat customer'
        END
)
SELECT
    customer_type,
    total_customers,
    ROUND(
        total_customers * 100.0 / NULLIF(SUM(total_customers) OVER (), 0),
        2
    ) AS customer_contribution_pct
FROM customer_type_summary;


-- 3.3 Customer with the Highest Average Order Value
SELECT
    customer_name,
    SUM(sales) AS total_sales,
    COUNT(DISTINCT order_id) AS total_orders,
    ROUND(
        SUM(sales) / NULLIF(COUNT(DISTINCT order_id), 0),
        2
    ) AS average_order_value
FROM US_superstore
GROUP BY customer_name
ORDER BY average_order_value DESC
LIMIT 1;


-- 3.4 Inactive Customers: No Orders During 2017
-- Uses the dataset's final year (2017) as the inactivity reference period.
WITH customer_activity AS (
    SELECT
        customer_name,
        MAX(order_date) AS last_order_date,
        COUNT(DISTINCT order_id) AS total_orders,
        SUM(sales) AS total_sales
    FROM US_superstore
    GROUP BY customer_name
)
SELECT
    customer_name,
    last_order_date,
    total_orders,
    total_sales
FROM customer_activity
WHERE last_order_date < DATE '2017-01-01'
ORDER BY total_sales DESC;


-- 3.5 Top 10 Customers by Total Profit
SELECT
    customer_name,
    SUM(sales) AS total_sales,
    SUM(profit) AS total_profit,
    COUNT(DISTINCT order_id) AS total_orders,
    ROUND(
        SUM(profit) * 100.0 / NULLIF(SUM(sales), 0),
        2
    ) AS profit_margin_pct
FROM US_superstore
GROUP BY customer_name
ORDER BY total_profit DESC
LIMIT 10;


-- 3.6 Loss-Making Customers
SELECT
    customer_name,
    SUM(sales) AS total_sales,
    SUM(profit) AS total_profit,
    COUNT(DISTINCT order_id) AS total_orders,
    ROUND(
        SUM(profit) * 100.0 / NULLIF(SUM(sales), 0),
        2
    ) AS profit_margin_pct
FROM US_superstore
GROUP BY customer_name
HAVING SUM(profit) < 0
ORDER BY total_sales DESC;


-- 3.7 Top 10 Customers by Sales
SELECT
    customer_name,
    SUM(sales) AS total_sales,
    SUM(profit) AS total_profit,
    COUNT(DISTINCT order_id) AS total_orders,
    ROUND(
        SUM(profit) * 100.0 / NULLIF(SUM(sales), 0),
        2
    ) AS profit_margin_pct
FROM US_superstore
GROUP BY customer_name
ORDER BY total_sales DESC
LIMIT 10;


-- =============================================================================
-- 04. DISCOUNT IMPACT ANALYSIS
-- =============================================================================

-- 4.1 Discount Level vs Profitability
-- Discount values are decimals: 0.20 represents a 20% discount.
SELECT
    CASE
        WHEN discount = 0 THEN 'No Discount'
        WHEN discount <= 0.20 THEN 'Low Discount (1-20%)'
        WHEN discount <= 0.40 THEN 'Medium Discount (21-40%)'
        ELSE 'High Discount (Above 40%)'
    END AS discount_category,
    COUNT(*) AS total_records,
    ROUND(AVG(discount) * 100.0, 2) AS average_discount_pct,
    ROUND(SUM(sales), 2) AS total_sales,
    ROUND(SUM(profit), 2) AS total_profit,
    ROUND(
        SUM(profit) * 100.0 / NULLIF(SUM(sales), 0),
        2
    ) AS profit_margin_pct
FROM US_superstore
GROUP BY discount_category
ORDER BY AVG(discount);


-- =============================================================================
-- 05. REGIONAL AND CATEGORY ANALYSIS
-- =============================================================================

-- 5.1 Sales, Profit and Profit Margin by Region and Category
SELECT
    region,
    category,
    SUM(sales) AS total_sales,
    SUM(profit) AS total_profit,
    ROUND(
        SUM(profit) * 100.0 / NULLIF(SUM(sales), 0),
        2
    ) AS profit_margin_pct
FROM US_superstore
GROUP BY region, category
ORDER BY region, profit_margin_pct ASC;


-- =============================================================================
-- 06. FURNITURE PROFITABILITY INVESTIGATION
-- =============================================================================

-- 6.1 Furniture Sub-Category Performance
SELECT
    sub_category,
    SUM(sales) AS total_sales,
    SUM(profit) AS total_profit,
    ROUND(
        SUM(profit) * 100.0 / NULLIF(SUM(sales), 0),
        2
    ) AS profit_margin_pct,
    ROUND(AVG(discount) * 100.0, 2) AS average_discount_pct
FROM US_superstore
WHERE category = 'Furniture'
GROUP BY sub_category
ORDER BY total_profit ASC;


-- 6.2 Furniture Product Performance by Discount Level
SELECT
    discount,
    COUNT(DISTINCT product_id) AS distinct_products,
    SUM(sales) AS total_sales,
    SUM(profit) AS total_profit,
    ROUND(
        SUM(profit) * 100.0 / NULLIF(SUM(sales), 0),
        2
    ) AS profit_margin_pct,
    ROUND(AVG(profit), 2) AS average_record_profit
FROM US_superstore
WHERE category = 'Furniture'
GROUP BY discount
ORDER BY discount;


-- =============================================================================
-- END OF ANALYSIS
-- =============================================================================
