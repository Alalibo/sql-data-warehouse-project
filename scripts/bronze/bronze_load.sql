/*
===============================================================================
Load Bronze Layer (Source -> Bronze)
===============================================================================
Script Purpose:
    This script loads data into the 'bronze' database from external CSV files.
    It performs the following actions:
    - Truncates the bronze tables before loading data.
    - Uses the `LOAD DATA INFILE` command to load data from csv Files to bronze tables.

===============================================================================
*/

-- Create a table to log the load times of all tables
DROP TABLE IF EXISTS load_log; -- Drop table if exists

CREATE TABLE IF NOT EXISTS load_log( -- Create the table
	id INT AUTO_INCREMENT PRIMARY KEY,
    table_name VARCHAR(50),
    start_time DATETIME,
    end_time DATETIME,
    seconds DECIMAL(10, 3),
    row_count INT
);

SET SESSION sql_mode = ''; -- Safety mode

SET @batch_start = NOW(6); -- Start of batch timer

-- Loading Bronze Table
-- Loading CRM Tables

SET @start = NOW(6); -- Start of table log timer

-- >> Truncating Table: bronze.crm_cust_info

TRUNCATE TABLE bronze.crm_cust_info; 

-- >> Inserting Data into : bronze.crm_cust_info
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/cust_info.csv'
INTO TABLE bronze.crm_cust_info
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS;

SET @end = NOW(6); -- End of table log timer
INSERT INTO load_log(table_name, start_time, end_time, seconds, row_count)
SELECT 'bronze.crm_cust_info', @start, @end, TIMESTAMPDIFF(MICROSECOND, @start, @end)/1000000, COUNT(*)
FROM bronze.crm_cust_info;


SET @start = NOW(6);

-- >> Truncating Table: bronze.crm_prd_info

TRUNCATE TABLE bronze.crm_prd_info;

-- >> Inserting Data into : bronze.crm_prd_info
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/prd_info.csv'
INTO TABLE bronze.crm_prd_info
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS;

SET @end = NOW(6);
INSERT INTO load_log(table_name, start_time, end_time, seconds, row_count)
SELECT 'bronze.crm_prd_info', @start, @end, TIMESTAMPDIFF(MICROSECOND, @start, @end)/1000000, COUNT(*)
FROM bronze.crm_prd_info;


SET @start = NOW(6);

-- >> Truncating Table: bronze.crm_sales_details

TRUNCATE TABLE bronze.crm_sales_details;

-- >> Inserting Data into : bronze.crm_sales_details
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/sales_details.csv'
INTO TABLE bronze.crm_sales_details
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS;

SET @end = NOW(6);
INSERT INTO load_log(table_name, start_time, end_time, seconds, row_count)
SELECT 'bronze.crm_sales_details', @start, @end, TIMESTAMPDIFF(MICROSECOND, @start, @end)/1000000, COUNT(*)
FROM bronze.crm_sales_details;


-- Loading ERP Tables --

SET @start = NOW(6);

-- >> Truncating Table: bronze.erp_CUST_AZ12 --

TRUNCATE TABLE bronze.erp_CUST_AZ12;

-- >> Inserting Data into : bronze.erp_CUST_AZ12 --
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/CUST_AZ12.csv'
INTO TABLE bronze.erp_CUST_AZ12
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS;

SET @end = NOW(6);
INSERT INTO load_log(table_name, start_time, end_time, seconds, row_count)
SELECT 'bronze.erp_CUST_AZ12', @start, @end, TIMESTAMPDIFF(MICROSECOND, @start, @end)/1000000, COUNT(*)
FROM bronze.erp_CUST_AZ12;


SET @start = NOW(6);

-- >> Truncating Table: bronze.erp_LOC_A101

TRUNCATE TABLE bronze.erp_LOC_A101;

-- >> Inserting Data into : bronze.erp_LOC_A101
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/LOC_A101.csv'
INTO TABLE bronze.erp_LOC_A101
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS;

SET @end = NOW(6);
INSERT INTO load_log(table_name, start_time, end_time, seconds, row_count)
SELECT 'bronze.erp_LOC_A101', @start, @end, TIMESTAMPDIFF(MICROSECOND, @start, @end)/1000000, COUNT(*)
FROM bronze.erp_LOC_A101;


SET @start = NOW(6);

-- >> Truncating Table: bronze.erp_PX_CAT_G1V2

TRUNCATE TABLE bronze.erp_PX_CAT_G1V2;

-- >> Inserting Data into : bronze.erp_PX_CAT_G1V2
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/PX_CAT_G1V2.csv'
INTO TABLE bronze.erp_PX_CAT_G1V2
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS;

SET @end = NOW(6);
INSERT INTO load_log(table_name, start_time, end_time, seconds, row_count)
SELECT 'bronze.erp_PX_CAT_G1V2', @start, @end, TIMESTAMPDIFF(MICROSECOND, @start, @end)/1000000, COUNT(*)
FROM bronze.erp_PX_CAT_G1V2;

SET @batch_end = NOW(6); -- End of Batch Log Timer
SELECT TIMESTAMPDIFF(MICROSECOND, @batch_start, @batch_end)/1000000 AS seconds;


SELECT * FROM load_log -- Show the log