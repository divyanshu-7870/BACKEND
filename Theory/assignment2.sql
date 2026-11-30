-- ============================================================================
-- Assignment 2: PostgreSQL as SQL + NoSQL: Working with JSONB
-- Student Name: Divyanshu Kumar | SAP ID: 590018926
-- UPES School of Computer Science | Backend Development (THEORY)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Task 1: Schema Creation
-- ----------------------------------------------------------------------------
DROP TABLE IF EXISTS products;

CREATE TABLE products (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    category VARCHAR(50) NOT NULL,
    price NUMERIC(10,2) NOT NULL,
    attributes JSONB
);

-- ----------------------------------------------------------------------------
-- Task 2: Insert 5 Products Across 3 Categories with Different Attribute Keys
-- ----------------------------------------------------------------------------
INSERT INTO products (name, category, price, attributes) VALUES
('Clean Code', 'book', 499.00, 
    '{"author": "Robert C. Martin", "pages": 464, "publisher": "Prentice Hall"}'),

('Designing Data-Intensive Applications', 'book', 899.00, 
    '{"author": "Martin Kleppmann", "pages": 616, "publisher": "O''Reilly"}'),

('MacBook Pro 14', 'laptop', 1999.00, 
    '{"cpu": "Apple M3 Pro", "ram_gb": 18, "storage_ssd_gb": 512}'),

('Dell XPS 15', 'laptop', 1699.00, 
    '{"cpu": "Intel Core i7-13700H", "ram_gb": 16, "storage_ssd_gb": 1024}'),

('Wireless Mouse', 'accessory', 29.99, 
    '{"color": "Graphite Black", "wireless": true, "dpi": 4000}');

-- Verify table data
SELECT id, name, category, price, attributes FROM products;

-- ----------------------------------------------------------------------------
-- Task 3: Query by Category-Specific Attribute (One per category)
-- ----------------------------------------------------------------------------
-- 1. Book category (Filter on pages > 500)
SELECT name, attributes ->> 'author' AS author, (attributes ->> 'pages')::int AS pages
FROM products
WHERE (attributes ->> 'pages')::int > 500;

-- 2. Laptop category (Filter on ram_gb >= 16)
SELECT name, attributes ->> 'cpu' AS cpu, (attributes ->> 'ram_gb')::int AS ram_gb
FROM products
WHERE (attributes ->> 'ram_gb')::int >= 16;

-- 3. Accessory category (Filter on dpi >= 3000)
SELECT name, attributes ->> 'color' AS color, (attributes ->> 'dpi')::int AS dpi
FROM products
WHERE (attributes ->> 'dpi')::int >= 3000;

-- ----------------------------------------------------------------------------
-- Task 4: Containment Query
-- ----------------------------------------------------------------------------
SELECT name, category, price, attributes
FROM products
WHERE attributes @> '{"wireless": true}';

-- ----------------------------------------------------------------------------
-- Task 5: Update JSONB In-Place Without Altering Table Schema
-- ----------------------------------------------------------------------------
UPDATE products
SET attributes = attributes || '{"discount_pct": 10}'
WHERE name = 'Wireless Mouse';

-- Verify update
SELECT name, attributes FROM products WHERE name = 'Wireless Mouse';

-- ----------------------------------------------------------------------------
-- Task 6: Index and Compare (GIN Index & Execution Plans)
-- ----------------------------------------------------------------------------
-- Execution plan before index
EXPLAIN ANALYZE
SELECT name FROM products WHERE attributes @> '{"wireless": true}';

-- Create GIN index
CREATE INDEX idx_products_attributes ON products USING GIN (attributes);

-- Execution plan with index (forcing index scan to inspect Bitmap Index Scan)
SET enable_seqscan = off;
EXPLAIN ANALYZE
SELECT name FROM products WHERE attributes @> '{"wireless": true}';
SET enable_seqscan = on;
