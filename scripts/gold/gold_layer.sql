/*
===============================================================================
DDL Script: Create Gold Tables
===============================================================================
Script Purpose:
    This script creates physical tables for the Gold layer in the data warehouse.
    The Gold layer represents the final dimension and fact tables (Star Schema).

===============================================================================
*/

-- =============================================================================
-- Drop Fact Table First (because it depends on dimensions)
-- =============================================================================

IF OBJECT_ID('gold.fact_sales', 'U') IS NOT NULL
    DROP TABLE gold.fact_sales;
GO

IF OBJECT_ID('gold.dim_products', 'U') IS NOT NULL
    DROP TABLE gold.dim_products;
GO

IF OBJECT_ID('gold.dim_customers', 'U') IS NOT NULL
    DROP TABLE gold.dim_customers;
GO

IF OBJECT_ID('gold.dim_date', 'U') IS NOT NULL
    DROP TABLE gold.dim_date;
GO


-- =============================================================================
-- Create Dimension Table: gold.dim_customers
-- =============================================================================
CREATE TABLE gold.dim_customers (
    customer_key     INT PRIMARY KEY,
    customer_id      INT,
    customer_number  NVARCHAR(50),
    first_name       NVARCHAR(100),
    last_name        NVARCHAR(100),
    country          NVARCHAR(100),
    marital_status   NVARCHAR(50),
    gender           NVARCHAR(10),
    birthdate        DATE,
    create_date      DATE
);
GO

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
GO

-- =============================================================================
-- Create Dimension Table: gold.dim_products
-- =============================================================================
CREATE TABLE gold.dim_products (
    product_key      INT PRIMARY KEY,
    product_id       INT,
    product_number   NVARCHAR(50),
    product_name     NVARCHAR(255),
    category_id      NVARCHAR(50),
    category         NVARCHAR(100),
    subcategory      NVARCHAR(100),
    maintenance      NVARCHAR(50),
    cost             DECIMAL(18,2),
    product_line     NVARCHAR(50),
    start_date       DATE
);
GO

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
GO


/* ============================================================
   Create Date Dimension
   ============================================================ */

CREATE TABLE gold.dim_date (
    date_key       INT PRIMARY KEY,
    full_date      DATE NOT NULL,
    year           INT NOT NULL,
    month          INT NOT NULL,
    month_name     NVARCHAR(20) NOT NULL,
    day            INT NOT NULL,
    day_of_week    INT NOT NULL,
    day_name       NVARCHAR(20) NOT NULL,
    quarter        INT NOT NULL,
    week_of_year   INT NOT NULL
);
GO


/* ============================================================
   Insert Data into Date Dimension 
   ============================================================ */

INSERT INTO gold.dim_date
SELECT DISTINCT
       CAST(FORMAT(d.dt,'yyyyMMdd') AS INT) AS date_key,
       d.dt AS full_date,
       YEAR(d.dt) AS year,
       MONTH(d.dt) AS month,
       DATENAME(MONTH, d.dt) AS month_name,
       DAY(d.dt) AS day,
       DATEPART(WEEKDAY, d.dt) AS day_of_week,
       DATENAME(WEEKDAY, d.dt) AS day_name,
       DATEPART(QUARTER, d.dt) AS quarter,
       DATEPART(WEEK, d.dt) AS week_of_year
FROM (
        SELECT sls_order_dt AS dt
        FROM silver.crm_sales_details
        WHERE sls_order_dt IS NOT NULL

        UNION

        SELECT sls_ship_dt
        FROM silver.crm_sales_details
        WHERE sls_ship_dt IS NOT NULL

        UNION

        SELECT sls_due_dt
        FROM silver.crm_sales_details
        WHERE sls_due_dt IS NOT NULL
) d;
GO


/* ============================================================
   Create Fact Table
   ============================================================ */

CREATE TABLE gold.fact_sales (
    order_number      NVARCHAR(50),
    product_key       INT,
    customer_key      INT,
    order_date_key    INT,
    ship_date_key     INT,
    due_date_key      INT,
    sales_amount      DECIMAL(18,2),
    quantity          INT,
    price             DECIMAL(18,2),

    CONSTRAINT FK_fact_sales_product
        FOREIGN KEY (product_key)
        REFERENCES gold.dim_products(product_key),

    CONSTRAINT FK_fact_sales_customer
        FOREIGN KEY (customer_key)
        REFERENCES gold.dim_customers(customer_key),

    CONSTRAINT FK_fact_sales_order_date
        FOREIGN KEY (order_date_key)
        REFERENCES gold.dim_date(date_key),

    CONSTRAINT FK_fact_sales_ship_date
        FOREIGN KEY (ship_date_key)
        REFERENCES gold.dim_date(date_key),

    CONSTRAINT FK_fact_sales_due_date
        FOREIGN KEY (due_date_key)
        REFERENCES gold.dim_date(date_key)
);
GO


/* ============================================================
   Insert Data into Fact Table 
   ============================================================ */

INSERT INTO gold.fact_sales (
    order_number,
    product_key,
    customer_key,
    order_date_key,
    ship_date_key,
    due_date_key,
    sales_amount,
    quantity,
    price
)
SELECT
    sd.sls_ord_num AS order_number,
    pr.product_key,
    cu.customer_key,
    CAST(FORMAT(sd.sls_order_dt,'yyyyMMdd') AS INT) AS order_date_key,
    CAST(FORMAT(sd.sls_ship_dt,'yyyyMMdd') AS INT) AS ship_date_key,
    CAST(FORMAT(sd.sls_due_dt,'yyyyMMdd') AS INT) AS due_date_key,
    sd.sls_sales AS sales_amount,
    sd.sls_quantity AS quantity,
    sd.sls_price AS price
FROM silver.crm_sales_details sd
LEFT JOIN gold.dim_products pr
    ON sd.sls_prd_key = pr.product_number
LEFT JOIN gold.dim_customers cu
    ON sd.sls_cust_id = cu.customer_id;
GO



