
/*
===============================================================================
DDL Script: Create Gold Views
===============================================================================
Script Purpose:
    This script creates views for the Gold layer in the data warehouse.
    The Gold layer represents the final dimension and fact tables (Star Schema)

    Each view performs transformations and combines data from the Silver layer
    to produce a clean, enriched, and business-ready dataset.

Usage:
    - These views can be queried directly for analytics and reporting.
===============================================================================
*/


-- =============================================================================
-- Create Dimension: gold.dim_customers
-- =============================================================================

DROP VIEW IF EXISTS gold.dim_customers;
CREATE VIEW gold.dim_customers AS
SELECT
ROW_NUMBER() OVER (ORDER BY cst_id) AS customer_key,
ci.cst_id AS customer_id,
ci.cst_key AS customer_number,
ci.cst_firstname AS first_name,
ci.cst_lastname AS last_name,
lo.cntry AS country,
cst_marital_status AS marital_status,
CASE 
	WHEN ci.cst_gndr != 'n/a' THEN ci.cst_gndr -- CRM is the Master for Gender Info
    ELSE COALESCE(ca.gen, 'n/a')
END AS gender,
ca.bdate AS birthdate,
ci.cst_create_date AS create_date
FROM silver.crm_cust_info AS ci
LEFT JOIN silver.erp_cust_az12 AS ca
	ON ci.cst_key = ca.CID
LEFT JOIN silver.erp_loc_a101 as lo
	ON ci.cst_key = lo.CID;
    

-- =============================================================================
-- Create Dimension: gold.dim_products
-- =============================================================================

DROP VIEW IF EXISTS gold.dim_products;
CREATE VIEW gold.dim_products AS
SELECT 
ROW_NUMBER() OVER(ORDER BY pi.prd_start_dt, pi.prd_key) AS product_key,
pi.prd_id AS product_id,
pi.prd_key AS product_number,
pi.prd_name AS product_name,
pi.cat_id AS category_id,
px.CAT AS category,
px.SUBCAT AS subcategory,
px.maintenance,
pi.prd_line AS product_line,
pi.prd_cost AS product_cost,
pi.prd_start_dt AS start_date
FROM silver.crm_prd_info AS pi
LEFT JOIN silver.erp_px_cat_g1v2 AS px
	ON pi.cat_id = px.id
WHERE prd_end_dt IS NULL -- Filter out all historical data
;

-- =============================================================================
-- Create Fact Table: gold.fact_sales
-- =============================================================================
DROP VIEW IF EXISTS gold.fact_sales;
CREATE VIEW gold.fact_sales AS 
SELECT 
sls_ord_num AS order_number,
gp.product_key,
gc.customer_key,
sls_order_dt AS order_date, 
sls_ship_dt AS ship_date, 
sls_due_dt AS due_date, 
sls_sales AS sales,
sls_quantity AS quantity, 
sls_price AS price
FROM silver.crm_sales_details AS sd
LEFT JOIN gold.dim_products as gp
	ON sd.sls_prd_key = gp.product_number
LEFT JOIN gold.dim_customers AS gc
	ON sd.sls_cust_id = gc.customer_id;
