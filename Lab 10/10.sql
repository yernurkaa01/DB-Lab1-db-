DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS products;

CREATE TABLE accounts (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    balance DECIMAL(10, 2) DEFAULT 0.00
);

CREATE TABLE products (
    id SERIAL PRIMARY KEY,
    shop VARCHAR(100) NOT NULL,
    product VARCHAR(100) NOT NULL,
    price DECIMAL(10, 2) NOT NULL
);

INSERT INTO accounts (name, balance) VALUES
    ('Alice', 1000.00),
    ('Bob', 500.00),
    ('Wally', 750.00);

INSERT INTO products (shop, product, price) VALUES
    ('Joe''s Shop', 'Coke', 2.50),
    ('Joe''s Shop', 'Pepsi', 3.00);

SELECT * FROM accounts;
SELECT * FROM products;

-- Task 1
BEGIN;
UPDATE accounts SET balance = balance - 100.00 WHERE name = 'Alice';
UPDATE accounts SET balance = balance + 100.00 WHERE name = 'Bob';
COMMIT;

SELECT * FROM accounts;

-- Task 2
BEGIN;
UPDATE accounts SET balance = balance - 500.00 WHERE name = 'Alice';
SELECT * FROM accounts WHERE name = 'Alice';
ROLLBACK;
SELECT * FROM accounts WHERE name = 'Alice';

-- Task 3
BEGIN;
UPDATE accounts SET balance = balance - 100.00 WHERE name = 'Alice';
SAVEPOINT my_savepoint;
UPDATE accounts SET balance = balance + 100.00 WHERE name = 'Bob';
ROLLBACK TO my_savepoint;
UPDATE accounts SET balance = balance + 100.00 WHERE name = 'Wally';
COMMIT;

SELECT * FROM accounts;

-- Task 4
-- Scenario A
-- T1
BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT * FROM products WHERE shop = 'Joe''s Shop';

-- T2
BEGIN;
DELETE FROM products WHERE shop = 'Joe''s Shop';
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Fanta', 3.50);
COMMIT;

-- T1
SELECT * FROM products WHERE shop = 'Joe''s Shop';
COMMIT;

-- reset
TRUNCATE products RESTART IDENTITY;
INSERT INTO products (shop, product, price) VALUES
    ('Joe''s Shop', 'Coke', 2.50),
    ('Joe''s Shop', 'Pepsi', 3.00);

-- Scenario B
-- T1
BEGIN TRANSACTION ISOLATION LEVEL SERIALIZABLE;
SELECT * FROM products WHERE shop = 'Joe''s Shop';

-- T2
BEGIN;
DELETE FROM products WHERE shop = 'Joe''s Shop';
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Fanta', 3.50);
COMMIT;

-- T1
SELECT * FROM products WHERE shop = 'Joe''s Shop';
COMMIT;

SELECT * FROM products WHERE shop = 'Joe''s Shop';

-- Task 5
-- T1
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT MAX(price), MIN(price) FROM products WHERE shop = 'Joe''s Shop';

-- T2
BEGIN;
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Sprite', 4.00);
COMMIT;

-- T1
SELECT MAX(price), MIN(price) FROM products WHERE shop = 'Joe''s Shop';
COMMIT;

SELECT MAX(price), MIN(price) FROM products WHERE shop = 'Joe''s Shop';

-- Task 6
-- T1
BEGIN TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
SELECT * FROM products WHERE shop = 'Joe''s Shop';

-- T2
BEGIN;
UPDATE products SET price = 99.99 WHERE product = 'Fanta';

-- T1
SELECT * FROM products WHERE shop = 'Joe''s Shop';

-- T2
ROLLBACK;

-- T1
SELECT * FROM products WHERE shop = 'Joe''s Shop';
SHOW transaction_isolation;
COMMIT;

-- Exercise 1
BEGIN;
DO $$
DECLARE
    amount DECIMAL(10, 2) := 200.00;
    bal DECIMAL(10, 2);
BEGIN
    SELECT balance INTO bal FROM accounts WHERE name = 'Bob';
    IF bal < amount THEN
        RAISE EXCEPTION 'Insufficient funds';
    END IF;
    UPDATE accounts SET balance = balance - amount WHERE name = 'Bob';
    UPDATE accounts SET balance = balance + amount WHERE name = 'Wally';
END $$;
COMMIT;

SELECT * FROM accounts;

-- test insufficient funds
BEGIN;
DO $$
DECLARE
    amount DECIMAL(10, 2) := 1000.00;
    bal DECIMAL(10, 2);
BEGIN
    SELECT balance INTO bal FROM accounts WHERE name = 'Bob';
    IF bal < amount THEN
        RAISE EXCEPTION 'Insufficient funds';
    END IF;
    UPDATE accounts SET balance = balance - amount WHERE name = 'Bob';
    UPDATE accounts SET balance = balance + amount WHERE name = 'Wally';
END $$;
COMMIT;

SELECT * FROM accounts;

-- Exercise 2
BEGIN;
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Water', 1.00);
SAVEPOINT sp1;
UPDATE products SET price = 1.50 WHERE product = 'Water';
SAVEPOINT sp2;
DELETE FROM products WHERE product = 'Water';
SELECT * FROM products;
ROLLBACK TO sp1;
SELECT * FROM products;
COMMIT;

SELECT * FROM products;

-- Exercise 3
INSERT INTO accounts (name, balance) VALUES ('Shared', 1000.00);

-- Scenario A
UPDATE accounts SET balance = 1000.00 WHERE name = 'Shared';

-- T1
BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT balance FROM accounts WHERE name = 'Shared';

-- T2
BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT balance FROM accounts WHERE name = 'Shared';

-- T1
UPDATE accounts SET balance = balance - 800.00 WHERE name = 'Shared';

-- T2
UPDATE accounts SET balance = balance - 800.00 WHERE name = 'Shared';

-- T1
COMMIT;

-- T2
COMMIT;

SELECT balance FROM accounts WHERE name = 'Shared';

-- Scenario B
UPDATE accounts SET balance = 1000.00 WHERE name = 'Shared';

-- T1
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT balance FROM accounts WHERE name = 'Shared';

-- T2
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT balance FROM accounts WHERE name = 'Shared';

-- T1
UPDATE accounts SET balance = balance - 800.00 WHERE name = 'Shared';

-- T2
UPDATE accounts SET balance = balance - 800.00 WHERE name = 'Shared';

-- T1
COMMIT;

-- T2
ROLLBACK;

SELECT balance FROM accounts WHERE name = 'Shared';

-- Scenario C
UPDATE accounts SET balance = 1000.00 WHERE name = 'Shared';

-- T1
BEGIN TRANSACTION ISOLATION LEVEL SERIALIZABLE;
SELECT balance FROM accounts WHERE name = 'Shared';

-- T2
BEGIN TRANSACTION ISOLATION LEVEL SERIALIZABLE;
SELECT balance FROM accounts WHERE name = 'Shared';

-- T1
UPDATE accounts SET balance = balance - 800.00 WHERE name = 'Shared';

-- T2
UPDATE accounts SET balance = balance - 800.00 WHERE name = 'Shared';

-- T1
COMMIT;

-- T2
ROLLBACK;

SELECT balance FROM accounts WHERE name = 'Shared';

-- Scenario D
UPDATE accounts SET balance = 1000.00 WHERE name = 'Shared';

-- T1
BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT balance FROM accounts WHERE name = 'Shared' FOR UPDATE;

-- T2
BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT balance FROM accounts WHERE name = 'Shared' FOR UPDATE;

-- T1
UPDATE accounts SET balance = balance - 800.00 WHERE name = 'Shared';
COMMIT;

-- T2
ROLLBACK;

SELECT balance FROM accounts WHERE name = 'Shared';

-- Exercise 4
DROP TABLE IF EXISTS sells;

CREATE TABLE sells (
    shop VARCHAR(100) NOT NULL,
    product VARCHAR(100) NOT NULL,
    price DECIMAL(10, 2) NOT NULL
);

INSERT INTO sells (shop, product, price) VALUES
    ('Joe''s Shop', 'Coke', 2.50),
    ('Joe''s Shop', 'Pepsi', 3.00);

-- without transactions
-- Sally
SELECT MAX(price) FROM sells WHERE shop = 'Joe''s Shop';

-- Joe
DELETE FROM sells WHERE shop = 'Joe''s Shop';
INSERT INTO sells (shop, product, price) VALUES ('Joe''s Shop', 'Fanta', 3.50);

-- Sally
SELECT MIN(price) FROM sells WHERE shop = 'Joe''s Shop';

-- reset
TRUNCATE sells;
INSERT INTO sells (shop, product, price) VALUES
    ('Joe''s Shop', 'Coke', 2.50),
    ('Joe''s Shop', 'Pepsi', 3.00);

-- with transactions
-- Sally
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT MAX(price) FROM sells WHERE shop = 'Joe''s Shop';

-- Joe
BEGIN;
DELETE FROM sells WHERE shop = 'Joe''s Shop';
INSERT INTO sells (shop, product, price) VALUES ('Joe''s Shop', 'Fanta', 3.50);
COMMIT;

-- Sally
SELECT MIN(price) FROM sells WHERE shop = 'Joe''s Shop';
COMMIT;

SELECT MAX(price), MIN(price) FROM sells WHERE shop = 'Joe''s Shop';