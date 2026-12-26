/*
===============================================================================
Stored Procedure: Load Silver Layer (Bronze -> Silver)
===============================================================================
Script Purpose:
    This stored procedure performs the ETL (Extract, Transform, Load) process to
    populate the 'silver' schema tables from the 'bronze' schema.
    Actions Performed:
        - Truncates Silver tables.
        - Inserts transformed and cleansed data from Bronze into Silver tables.

Parameters:
    None.
      This stored procedure does not accept any parameters or return any values.

Usage Example:
    CALL silver.silver_load;
===============================================================================
*/

DROP PROCEDURE IF EXISTS silver.silver_load;

DELIMITER $$

CREATE PROCEDURE silver.silver_load()
BEGIN
    -- DECLAREs must come first
    DECLARE v_batch_start DATETIME(6);
    DECLARE v_start       DATETIME(6);
    DECLARE v_end         DATETIME(6);
    DECLARE v_rows        INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        SELECT 'ERROR: silver load failed. Tables loaded before the failure keep their new data.' AS message;
        RESIGNAL;
    END;

    SET v_batch_start = NOW(6);

    -- =========================================================
    -- silver.crm_cust_info
    -- =========================================================
    SET v_start = NOW(6);
    TRUNCATE TABLE silver.crm_cust_info;

    INSERT INTO silver.crm_cust_info (
        cst_id, cst_key, cst_firstname, cst_lastname,
        cst_marital_status, cst_gndr, cst_create_date
    )
    SELECT
        cst_id,
        cst_key,
        TRIM(cst_firstname) AS cst_firstname,
        TRIM(cst_lastname)  AS cst_lastname,
        CASE UPPER(TRIM(cst_marital_status))
            WHEN 'M' THEN 'MARRIED'
            WHEN 'S' THEN 'SINGLE'
            ELSE 'n/a'
        END AS cst_marital_status,
        CASE UPPER(TRIM(cst_gndr))
            WHEN 'F' THEN 'FEMALE'
            WHEN 'M' THEN 'MALE'
            ELSE 'n/a'
        END AS cst_gndr,
        CAST(cst_create_date AS DATE) AS cst_create_date
    FROM (
        SELECT *,
               ROW_NUMBER() OVER (
                   PARTITION BY cst_id
                   ORDER BY CAST(cst_create_date AS DATE) DESC
               ) AS flag_last
        FROM bronze.crm_cust_info
        WHERE cst_id IS NOT NULL
          AND cst_create_date IS NOT NULL
          AND TRIM(cst_create_date) != ''
    ) t
    WHERE flag_last = 1;

    SET v_rows = ROW_COUNT();   -- must be read right after the INSERT
    SET v_end  = NOW(6);
    INSERT INTO silver.load_log (batch_start, table_name, start_time, end_time, seconds, row_count)
    VALUES (v_batch_start, 'silver.crm_cust_info', v_start, v_end,
            TIMESTAMPDIFF(MICROSECOND, v_start, v_end) / 1000000, v_rows);

    -- =========================================================
    -- silver.crm_prd_info
    -- =========================================================
    SET v_start = NOW(6);
    TRUNCATE TABLE silver.crm_prd_info;

    INSERT INTO silver.crm_prd_info (
        prd_id, cat_id, prd_key, prd_name, prd_cost,
        prd_line, prd_start_dt, prd_end_dt
    )
    SELECT
        prd_id,
        REPLACE(SUBSTRING(prd_key, 1, 5), '-', '_') AS cat_id,
        SUBSTRING(prd_key, 7, LENGTH(prd_key))      AS prd_key,
        prd_name,
        CAST(COALESCE(NULLIF(TRIM(prd_cost), ''), '0') AS SIGNED) AS prd_cost,
        CASE UPPER(TRIM(prd_line))
            WHEN 'M' THEN 'Mountain'
            WHEN 'R' THEN 'Road'
            WHEN 'S' THEN 'Other Sales'
            WHEN 'T' THEN 'Touring'
            ELSE 'n/a'
        END AS prd_line,
        CAST(prd_start_dt AS DATE) AS prd_start_dt,
        CAST(
            LEAD(CAST(prd_start_dt AS DATE)) OVER (
                PARTITION BY prd_key ORDER BY CAST(prd_start_dt AS DATE)
            ) - INTERVAL 1 DAY
        AS DATE) AS prd_end_dt
    FROM bronze.crm_prd_info;

    SET v_rows = ROW_COUNT();
    SET v_end  = NOW(6);
    INSERT INTO silver.load_log (batch_start, table_name, start_time, end_time, seconds, row_count)
    VALUES (v_batch_start, 'silver.crm_prd_info', v_start, v_end,
            TIMESTAMPDIFF(MICROSECOND, v_start, v_end) / 1000000, v_rows);

    -- =========================================================
    -- silver.crm_sales_details
    -- =========================================================
    SET v_start = NOW(6);
    TRUNCATE TABLE silver.crm_sales_details;

    INSERT INTO silver.crm_sales_details (
        sls_ord_num, sls_prd_key, sls_cust_id,
        sls_order_dt, sls_ship_dt, sls_due_dt,
        sls_sales, sls_quantity, sls_price
    )
    WITH cleaned AS (
        SELECT
            sls_ord_num,
            sls_prd_key,
            sls_cust_id,
            CASE WHEN TRIM(sls_order_dt) REGEXP '^[0-9]{8}$'
                 THEN STR_TO_DATE(TRIM(sls_order_dt), '%Y%m%d') END AS order_dt,
            CASE WHEN TRIM(sls_ship_dt) REGEXP '^[0-9]{8}$'
                 THEN STR_TO_DATE(TRIM(sls_ship_dt), '%Y%m%d') END AS ship_dt,
            CASE WHEN TRIM(sls_due_dt) REGEXP '^[0-9]{8}$'
                 THEN STR_TO_DATE(TRIM(sls_due_dt), '%Y%m%d') END AS due_dt,
            CASE WHEN TRIM(sls_sales) REGEXP '^-?[0-9]+(\\.[0-9]+)?$'
                 THEN CAST(TRIM(sls_sales) AS DECIMAL(12,2)) END    AS s,
            CASE WHEN TRIM(sls_quantity) REGEXP '^-?[0-9]+$'
                 THEN CAST(TRIM(sls_quantity) AS SIGNED) END        AS q,
            CASE WHEN TRIM(sls_price) REGEXP '^-?[0-9]+(\\.[0-9]+)?$'
                 THEN CAST(TRIM(sls_price) AS DECIMAL(12,2)) END    AS p
        FROM bronze.crm_sales_details
    ),
    fixed AS (
        SELECT *,
            CASE
                WHEN q > 0 AND p IS NOT NULL AND p <> 0
                 AND (s IS NULL OR s <= 0 OR s <> ROUND(q * ABS(p), 2))
                    THEN ROUND(q * ABS(p), 2)
                WHEN s > 0 THEN s
                ELSE NULL
            END AS new_s
        FROM cleaned
    )
    SELECT
        sls_ord_num, sls_prd_key, sls_cust_id,
        order_dt, ship_dt, due_dt,
        new_s,
        q,
        CASE
            WHEN p IS NULL OR p <= 0 THEN ROUND(new_s / NULLIF(q, 0), 2)
            ELSE p
        END
    FROM fixed;

    SET v_rows = ROW_COUNT();
    SET v_end  = NOW(6);
    INSERT INTO silver.load_log (batch_start, table_name, start_time, end_time, seconds, row_count)
    VALUES (v_batch_start, 'silver.crm_sales_details', v_start, v_end,
            TIMESTAMPDIFF(MICROSECOND, v_start, v_end) / 1000000, v_rows);

    -- =========================================================
    -- silver.erp_cust_az12
    -- =========================================================
    SET v_start = NOW(6);
    TRUNCATE TABLE silver.erp_cust_az12;

    INSERT INTO silver.erp_cust_az12 (cid, bdate, gen)
    SELECT
        CASE WHEN cid LIKE 'NAS%' THEN SUBSTRING(cid, 4, LENGTH(cid)) ELSE cid END AS cid,
        CASE WHEN bdate > CURDATE() THEN NULL ELSE bdate END AS bdate,
        CASE
            WHEN UPPER(TRIM(gen)) IN ('F', 'FEMALE') THEN 'Female'
            WHEN UPPER(TRIM(gen)) IN ('M', 'MALE')   THEN 'Male'
            ELSE 'n/a'
        END AS gen
    FROM bronze.erp_cust_az12;

    SET v_rows = ROW_COUNT();
    SET v_end  = NOW(6);
    INSERT INTO silver.load_log (batch_start, table_name, start_time, end_time, seconds, row_count)
    VALUES (v_batch_start, 'silver.erp_cust_az12', v_start, v_end,
            TIMESTAMPDIFF(MICROSECOND, v_start, v_end) / 1000000, v_rows);

    -- =========================================================
    -- silver.erp_loc_a101
    -- =========================================================
    SET v_start = NOW(6);
    TRUNCATE TABLE silver.erp_loc_a101;

    INSERT INTO silver.erp_loc_a101 (cid, cntry)
    SELECT
        REPLACE(cid, '-', '') AS cid,
        CASE
            WHEN UPPER(TRIM(cntry)) IN ('US', 'USA') THEN 'United States'
            WHEN UPPER(TRIM(cntry)) = 'DE'           THEN 'Germany'
            WHEN cntry IS NULL OR TRIM(cntry) = ''   THEN 'n/a'
            ELSE TRIM(cntry)
        END AS cntry
    FROM bronze.erp_loc_a101;

    SET v_rows = ROW_COUNT();
    SET v_end  = NOW(6);
    INSERT INTO silver.load_log (batch_start, table_name, start_time, end_time, seconds, row_count)
    VALUES (v_batch_start, 'silver.erp_loc_a101', v_start, v_end,
            TIMESTAMPDIFF(MICROSECOND, v_start, v_end) / 1000000, v_rows);

    -- =========================================================
    -- silver.erp_px_cat_g1v2
    -- =========================================================
    SET v_start = NOW(6);
    TRUNCATE TABLE silver.erp_px_cat_g1v2;

    INSERT INTO silver.erp_px_cat_g1v2 (id, cat, subcat, maintenance)
    SELECT id, cat, subcat, maintenance
    FROM bronze.erp_px_cat_g1v2;

    SET v_rows = ROW_COUNT();
    SET v_end  = NOW(6);
    INSERT INTO silver.load_log (batch_start, table_name, start_time, end_time, seconds, row_count)
    VALUES (v_batch_start, 'silver.erp_px_cat_g1v2', v_start, v_end,
            TIMESTAMPDIFF(MICROSECOND, v_start, v_end) / 1000000, v_rows);

    -- =========================================================
    -- Batch total (stored in the log) and summary
    -- =========================================================
    SET v_end = NOW(6);
    INSERT INTO silver.load_log (batch_start, table_name, start_time, end_time, seconds, row_count)
    VALUES (v_batch_start, 'silver.TOTAL_BATCH', v_batch_start, v_end,
            TIMESTAMPDIFF(MICROSECOND, v_batch_start, v_end) / 1000000, NULL);

    SELECT table_name, seconds, row_count
    FROM silver.load_log
    WHERE batch_start = v_batch_start
    ORDER BY id;
END $$

DELIMITER ;

CALL silver.silver_load();