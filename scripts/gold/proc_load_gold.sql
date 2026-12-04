/*
===============================================================================
Stored Procedure: Load Gold Layer (Star Schema)
===============================================================================
Script Purpose:
    This procedure populates the Gold layer dimension and fact tables
    from the Silver layer. It should be run AFTER proc_load_silver.

    Execution order:
        1. ddl_gold.sql         (creates empty tables)
        2. EXEC gold.load_gold  (populates them)
===============================================================================
*/

CREATE OR ALTER PROCEDURE gold.load_gold
AS
BEGIN

    DECLARE
        @start_time DATETIME,
        @end_time DATETIME,
        @batch_start_time DATETIME,
        @rows_loaded INT;

    SET @batch_start_time = GETDATE();

    PRINT '======================================';
    PRINT 'Loading Gold Layer (Star Schema)';
    PRINT '======================================';


    ------------------------------------------------
    -- DIMENSION: CUSTOMERS
    ------------------------------------------------

    SET @start_time = GETDATE();

    TRUNCATE TABLE gold.fact_sales;   -- must truncate fact first (FK dependency)
    TRUNCATE TABLE gold.dim_customers;

    INSERT INTO gold.dim_customers (
        customer_key,
        customer_id,
        customer_number,
        first_name,
        last_name,
        country,
        marital_status,
        gender,
        birthdate,
        create_date
    )
    SELECT
        ROW_NUMBER() OVER (ORDER BY ci.cst_id) AS customer_key,
        ci.cst_id                          AS customer_id,
        ci.cst_key                         AS customer_number,
        ci.cst_firstname                   AS first_name,
        ci.cst_lastname                    AS last_name,
        la.cntry                           AS country,
        ci.cst_marital_status              AS marital_status,
        CASE 
            WHEN ci.cst_gndr != 'n/a' THEN ci.cst_gndr
            ELSE COALESCE(ca.gen, 'n/a')
        END                                AS gender,
        ca.bdate                           AS birthdate,
        ci.cst_create_date                 AS create_date
    FROM silver.crm_cust_info ci
    LEFT JOIN silver.erp_cust_az12 ca
        ON ci.cst_key = ca.cid
    LEFT JOIN silver.erp_loc_a101 la
        ON ci.cst_key = la.cid;

    SET @rows_loaded = @@ROWCOUNT;
    SET @end_time = GETDATE();

    PRINT '>> dim_customers: ' + CAST(@rows_loaded AS VARCHAR) + ' rows loaded ('
          + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR) + 's)';


    ------------------------------------------------
    -- DIMENSION: PRODUCTS
    ------------------------------------------------

    SET @start_time = GETDATE();

    TRUNCATE TABLE gold.dim_products;

    INSERT INTO gold.dim_products (
        product_key,
        product_id,
        product_number,
        product_name,
        category_id,
        category,
        subcategory,
        maintenance,
        cost,
        product_line,
        start_date
    )
    SELECT
        ROW_NUMBER() OVER (ORDER BY pn.prd_start_dt, pn.prd_key) AS product_key,
        pn.prd_id       AS product_id,
        pn.prd_key      AS product_number,
        pn.prd_nm       AS product_name,
        pn.cat_id       AS category_id,
        pc.cat          AS category,
        pc.subcat       AS subcategory,
        pc.maintenance  AS maintenance,
        pn.prd_cost     AS cost,
        pn.prd_line     AS product_line,
        pn.prd_start_dt AS start_date
    FROM silver.crm_prd_info pn
    LEFT JOIN silver.erp_px_cat_g1v2 pc
        ON pn.cat_id = pc.id
    WHERE pn.prd_end_dt IS NULL;

    SET @rows_loaded = @@ROWCOUNT;
    SET @end_time = GETDATE();

    PRINT '>> dim_products: ' + CAST(@rows_loaded AS VARCHAR) + ' rows loaded ('
          + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR) + 's)';


    ------------------------------------------------
    -- DIMENSION: DATE
    ------------------------------------------------

    SET @start_time = GETDATE();

    TRUNCATE TABLE gold.dim_date;

    INSERT INTO gold.dim_date (
        date_key,
        full_date,
        year,
        month,
        month_name,
        day,
        day_of_week,
        day_name,
        quarter,
        week_of_year
    )
    SELECT DISTINCT
        CAST(FORMAT(d.dt, 'yyyyMMdd') AS INT)  AS date_key,
        d.dt                                    AS full_date,
        YEAR(d.dt)                              AS year,
        MONTH(d.dt)                             AS month,
        DATENAME(MONTH, d.dt)                   AS month_name,
        DAY(d.dt)                               AS day,
        DATEPART(WEEKDAY, d.dt)                 AS day_of_week,
        DATENAME(WEEKDAY, d.dt)                 AS day_name,
        DATEPART(QUARTER, d.dt)                 AS quarter,
        DATEPART(WEEK, d.dt)                    AS week_of_year
    FROM (
        SELECT sls_order_dt AS dt FROM silver.crm_sales_details WHERE sls_order_dt IS NOT NULL
        UNION
        SELECT sls_ship_dt  AS dt FROM silver.crm_sales_details WHERE sls_ship_dt  IS NOT NULL
        UNION
        SELECT sls_due_dt   AS dt FROM silver.crm_sales_details WHERE sls_due_dt   IS NOT NULL
    ) d;

    -- Unknown / Missing date row (for sales with no valid order date)
    INSERT INTO gold.dim_date (date_key, full_date, year, month, month_name, day, day_of_week, day_name, quarter, week_of_year)
    VALUES (-1, '1900-01-01', 0, 0, 'Unknown', 0, 0, 'Unknown', 0, 0);

    SET @rows_loaded = @@ROWCOUNT;
    SET @end_time = GETDATE();

    PRINT '>> dim_date: ' + CAST(@rows_loaded AS VARCHAR) + ' rows loaded ('
          + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR) + 's)';


    ------------------------------------------------
    -- FACT: SALES
    ------------------------------------------------

    SET @start_time = GETDATE();

    -- fact_sales was already truncated above (before dim_customers)

    INSERT INTO gold.fact_sales (
        order_number,
        product_key,
        customer_key,
        order_date_key,
        shipping_date,
        due_date,
        sales_amount,
        quantity,
        price
    )
    SELECT
        sd.s
        AS order_number,
        pr.product_key                                           AS product_key,
        cu.customer_key                                          AS customer_key,
        ISNULL(CAST(FORMAT(sd.sls_order_dt, 'yyyyMMdd') AS INT), -1) AS order_date_key,
        sd.sls_ship_dt                                           AS shipping_date,
        sd.sls_due_dt                                            AS due_date,
        sd.sls_sales                                             AS sales_amount,
        sd.sls_quantity                                          AS quantity,
        sd.sls_price                                             AS price
    FROM silver.crm_sales_details sd
    LEFT JOIN gold.dim_products pr
        ON sd.sls_prd_key = pr.product_number
    LEFT JOIN gold.dim_customers cu
        ON sd.sls_cust_id = cu.customer_id;

    SET @rows_loaded = @@ROWCOUNT;
    SET @end_time = GETDATE();

    PRINT '>> fact_sales: ' + CAST(@rows_loaded AS VARCHAR) + ' rows loaded ('
          + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR) + 's)';


    ------------------------------------------------
    -- DONE
    ------------------------------------------------

    PRINT '======================================';
    PRINT 'Gold Layer Loaded Successfully';
    PRINT 'Total Duration: ' +
          CAST(DATEDIFF(SECOND, @batch_start_time, GETDATE()) AS VARCHAR) + 's';
    PRINT '======================================';

END
GO
