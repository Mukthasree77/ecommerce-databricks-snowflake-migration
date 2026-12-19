-- Target warehouse objects
-- Run once in a Snowflake worksheet.

CREATE DATABASE IF NOT EXISTS ECOMMERCE_DB;
CREATE SCHEMA   IF NOT EXISTS ECOMMERCE_DB.MIGRATION;
USE SCHEMA ECOMMERCE_DB.MIGRATION;

CREATE TABLE IF NOT EXISTS TARGET_ORDERS (
  ORDER_ID       STRING,
  USER_ID        STRING,
  ORDER_STATUS   STRING,
  ORDER_DATE     STRING,       -- dd-MM-yyyy
  REGION_NAME    STRING,
  SLA_HOURS      INT,
  INGESTION_DATE TIMESTAMP,
  MD5            STRING        -- row fingerprint used by reconciliation
);

-- Rows that failed the data quality rules (same shape as the target)
CREATE TABLE IF NOT EXISTS QUARANTINE_ORDERS LIKE TARGET_ORDERS;
