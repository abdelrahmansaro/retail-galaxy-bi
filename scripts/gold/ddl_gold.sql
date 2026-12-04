/*
===============================================================================
DDL Script: Create Gold Tables
===============================================================================
Script Purpose:
    This script creates physical tables for the Gold layer in the data warehouse.
    The Gold layer represents the final dimension and fact tables (Star Schema).

    NOTE: This script only creates the table structure (DDL).
          To populate the tables, run: EXEC gold.load_gold
===============================================================================
*/

-- =============================================================================
-- Drop Fact Table First (because it depends on dimensions)
-- =============================================================================

IF OBJECT_ID('gold.fact_sales', 'U') IS NOT NULL
    DROP TABLE gold.fact_sales;
GO

IF OBJECT_ID('gold.dim_date', 'U') IS NOT NULL
    DROP TABLE gold.dim_date;
GO

IF OBJECT_ID('gold.dim_products', 'U') IS NOT NULL
    DROP TABLE gold.dim_products;
GO

IF OBJECT_ID('gold.dim_customers', 'U') IS NOT NULL
    DROP TABLE gold.dim_customers;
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

-- =============================================================================
-- Create Dimension Table: gold.dim_date
-- =============================================================================
CREATE TABLE gold.dim_date (
    date_key       INT PRIMARY KEY,        -- Surrogate key (YYYYMMDD format)
    full_date      DATE NOT NULL,           -- The actual date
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

-- =============================================================================
-- Create Fact Table: gold.fact_sales
-- =============================================================================
CREATE TABLE gold.fact_sales (
    order_number   NVARCHAR(50),
    product_key    INT,
    customer_key   INT,
    order_date_key INT,
    shipping_date  DATE,
    due_date       DATE,
    sales_amount   DECIMAL(18,2),
    quantity       INT,
    price          DECIMAL(18,2),
    CONSTRAINT FK_fact_sales_product FOREIGN KEY (product_key)
        REFERENCES gold.dim_products(product_key),
    CONSTRAINT FK_fact_sales_customer FOREIGN KEY (customer_key)
        REFERENCES gold.dim_customers(customer_key),
    CONSTRAINT FK_fact_sales_date FOREIGN KEY (order_date_key)
        REFERENCES gold.dim_date(date_key)
);
GO