# Retail Galaxy: BI Data Warehouse & Power BI Dashboards

Business Intelligence course project at GIU (team of 7). We built a SQL Server data warehouse from three source systems (CRM, ERP, web analytics) using the **Medallion architecture** and modelled it as a **galaxy schema** (several fact tables sharing conformed dimensions) for Power BI.

## Architecture
| Layer | What happens | Scripts |
|---|---|---|
| **Bronze** | Raw load of the CSV/JSON sources, with load logging | `scripts/bronze/` |
| **Silver** | Cleaning, standardisation, deduplication, type fixes | `scripts/silver/` |
| **Gold** | Star/galaxy schema: dimension and fact views for reporting | `scripts/gold/` |

Sources (`datasets/`): CRM (customers, products, sales), ERP (customer demographics, locations, product categories), web (sessions, events, conversions).

## Dashboards (Power BI)
Executive Performance · Store Sales · Customer Loyalty · Digital Commerce · Promotions, with year-over-year DAX measures. Presented to stakeholders.

## Run
1. `scripts/bronze/init_database.sql` creates the database and schemas
2. Run the DDL + load procedures for each layer in order: bronze → silver → gold

## Stack
SQL Server · T-SQL stored procedures · Power BI · DAX
