# E-commerce Data Migration Pipeline: PostgreSQL → Databricks → Snowflake

An end-to-end data engineering project that migrates legacy order data into a modern cloud warehouse. A PySpark ETL on **Azure Databricks** reads from **Azure PostgreSQL** (standing in for an on-premise legacy warehouse), transforms and validates the data, and loads it into **Snowflake**. An automated **reconciliation** step then proves nothing was lost or corrupted, and raises an alert if it was.

## Table of contents

1. [Business problem](#business-problem)
2. [Architecture](#architecture)
3. [Tech stack](#tech-stack)
4. [Data model](#data-model)
5. [Pipeline walkthrough](#pipeline-walkthrough)
6. [Repository structure](#repository-structure)

## Business problem

Legacy order data lives in an old warehouse. Moving it to the cloud is not a plain copy, because:

- The data must be **transformed** on the way (status values standardised, date format converted from `MM-dd-yyyy` to `dd-MM-yyyy`).
- Some rows are **invalid** and must not reach the new system, yet one bad row must not stop the whole load.
- There must be **proof** that source and target agree after the load.
- It must run **automatically** every day, with alerts when something is wrong.

## Architecture

![Architecture diagram](docs/architecture.svg)

The same flow in Mermaid (GitHub renders this natively, so it stays easy to edit):

```mermaid
flowchart LR
    SCHED["Databricks Jobs<br/>daily schedule"] --> ETL

    subgraph SRC["Source"]
        PG[("Azure PostgreSQL<br/>raw_orders")]
    end

    subgraph DBX["Azure Databricks - serverless"]
        ETL["Task 1: ETL_Raw_to_Snowflake<br/>clean, hash, joins, DQ split"]
        REC["Task 2: Data_Reconciliation<br/>count + MD5 audit"]
        ETL -->|"on success"| REC
    end

    subgraph TGT["Snowflake - ECOMMERCE_DB.MIGRATION"]
        T1[("TARGET_ORDERS")]
        T2[("QUARANTINE_ORDERS")]
    end

    MT["Mailtrap SMTP<br/>alert inbox"]
    SEC["Databricks secret scope"] -.-> DBX
    GH["GitHub Git folder"] -.-> DBX

    PG -->|"JDBC read"| ETL
    ETL -->|"valid rows"| T1
    ETL -->|"invalid rows"| T2
    T1 -->|"read and compare"| REC
    REC -->|"mismatch alert"| MT
```

## Tech stack

| Layer | Technology |
|---|---|
| Source | Azure Database for PostgreSQL (Flexible Server) |
| Processing | Azure Databricks (serverless compute), PySpark |
| Target | Snowflake |
| Orchestration | Databricks Jobs (daily schedule, task dependency) |
| Alerting | SMTP via Mailtrap |
| Secrets | Databricks secret scope |
| Version control | GitHub, Databricks Git folder |

## Data model

**Source (`raw_orders`, PostgreSQL)**

| Column | Type | Notes |
|---|---|---|
| `order_id` | VARCHAR | May be null in bad data |
| `user_id` | VARCHAR | |
| `status` | VARCHAR | Mixed case, may contain invalid values |
| `order_date` | VARCHAR | Format `MM-dd-yyyy` |

**Target (`TARGET_ORDERS`, Snowflake)**

| Column | Description |
|---|---|
| `ORDER_ID`, `USER_ID` | Business keys |
| `ORDER_STATUS` | Upper-cased status |
| `ORDER_DATE` | Converted to `dd-MM-yyyy` |
| `REGION_NAME` | Added by broadcast join with a user-region lookup |
| `SLA_HOURS` | Added by salted join with a status-SLA lookup |
| `INGESTION_DATE` | Load timestamp |
| `MD5` | Row fingerprint of `order_id, user_id, order_status, order_date` |

`QUARANTINE_ORDERS` has the same columns and holds rows that failed the quality rules.

**Data quality rules:** `order_id` must not be null, and `order_status` must be one of `DELIVERED, SHIPPED, PENDING, CANCELLED, PROCESSING`.

## Pipeline walkthrough

### Task 1: `ETL_Raw_to_Snowflake`

1. **Read** `raw_orders` from PostgreSQL over JDBC and **repartition** the data into 8 partitions.
2. **Clean and hash** (shared function in `config`): rename `status` to `order_status`, upper-case it, convert the date format, add the MD5 fingerprint.
3. **Broadcast join** with a small user-to-region lookup, so no shuffle of the large table is needed.
4. **Salted join** with a status-to-SLA lookup to spread a skewed join key across partitions (random salt 0-4 on the large side, lookup exploded 5x on the small side).
5. **Quarantine pattern:** rows failing the quality rules are written to `QUARANTINE_ORDERS`, valid rows continue.
6. **Load** valid rows to `TARGET_ORDERS` (truncate and reload, so re-runs give the same result).

### Task 2: `Data_Reconciliation`

1. Rebuild the **expected** result from the source using the same cleaning function and quality rules (so the quarantine offset is accounted for).
2. Read the **actual** result from Snowflake.
3. Compare **row counts** and use `exceptAll` on the **MD5 hashes** to find missing or unexpected rows.
4. On a mismatch: send an **email alert** through Mailtrap and **raise an exception**, so the job run is marked failed.

### Shared notebook: `config`

Holds connection settings (passwords read from the secret scope), the quality rules, the final column order, and the `clean_and_hash` function. Both tasks load it with `%run ./config`, so the ETL and the audit can never disagree on logic.

## Repository structure

```
.
├── README.md
├── docs/
│   └── architecture.svg
├── notebooks/
│   ├── config.py
│   ├── ETL_Raw_to_Snowflake.py
│   └── Data_Reconciliation.py
└── sql/                      (optional: put the DDL scripts below here)
    ├── postgres_setup.sql
    └── snowflake_setup.sql
```


