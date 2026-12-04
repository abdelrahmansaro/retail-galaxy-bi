USE DataWarehouse;
GO


EXEC bronze.load_bronze;

-- 1. Check all bronze tables were created
SELECT TABLE_SCHEMA, TABLE_NAME 
FROM INFORMATION_SCHEMA.TABLES 
WHERE TABLE_SCHEMA = 'bronze'
ORDER BY TABLE_NAME;

-- 2. Check row counts for each table
SELECT 'crm_cust_info' AS table_name, COUNT(*) AS row_count FROM bronze.crm_cust_info
UNION ALL
SELECT 'crm_prd_info', COUNT(*) FROM bronze.crm_prd_info
UNION ALL
SELECT 'crm_sales_details', COUNT(*) FROM bronze.crm_sales_details
UNION ALL
SELECT 'erp_loc_a101', COUNT(*) FROM bronze.erp_loc_a101
UNION ALL
SELECT 'erp_cust_az12', COUNT(*) FROM bronze.erp_cust_az12
UNION ALL
SELECT 'erp_px_cat_g1v2', COUNT(*) FROM bronze.erp_px_cat_g1v2
UNION ALL
SELECT 'web_sessions', COUNT(*) FROM bronze.web_sessions
UNION ALL
SELECT 'web_events', COUNT(*) FROM bronze.web_events
UNION ALL
SELECT 'web_conversions', COUNT(*) FROM bronze.web_conversions;

-- 3. Check the load log (shows timing & status for each table load)
SELECT * FROM bronze.load_log ORDER BY log_id;

-- 4. Preview some data from each source
SELECT TOP 5 * FROM bronze.crm_cust_info;
SELECT TOP 5 * FROM bronze.crm_sales_details;
SELECT TOP 5 * FROM bronze.web_sessions;
