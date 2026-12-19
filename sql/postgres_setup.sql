-- Source system (simulated legacy warehouse)
-- Run once on the PostgreSQL database.

CREATE TABLE raw_orders (
  order_id   VARCHAR(50),
  user_id    VARCHAR(50),
  status     VARCHAR(50),
  order_date VARCHAR(50)      -- format MM-dd-yyyy
);

INSERT INTO raw_orders VALUES
('1001','U554','Delivered',    '11-25-2023'),
('1002','U982','CartAbandoned','11-25-2023'),   -- invalid status -> quarantine
('1003','U104','Delivered',    '11-26-2023'),
('1004','U554','Pending',      '11-26-2023'),
(NULL,  'U700','Delivered',    '11-27-2023'),   -- null order_id  -> quarantine
('1006','U555','Refunded',     '11-27-2023');   -- invalid status -> quarantine

-- Optional: reference table in the legacy format (dd-MM-yyyy), not used by the ETL
CREATE TABLE legacy_greenplum_orders (
  order_id VARCHAR(50), user_id VARCHAR(50), status VARCHAR(50), order_date VARCHAR(50)
);
INSERT INTO legacy_greenplum_orders VALUES
('1001','U554','Delivered',    '25-11-2023'),
('1002','U982','CartAbandoned','25-11-2023'),
('1003','U104','Delivered',    '26-11-2023'),
('1004','U554','Pending',      '26-11-2023');
