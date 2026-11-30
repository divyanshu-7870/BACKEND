# Assignment 2 — PostgreSQL as SQL + NoSQL: Working with JSONB

**Course:** Backend Development (THEORY)  
**Student Name:** Divyanshu Kumar  
**SAP ID / Roll Number:** 590018926  
**Institution:** School of Computer Science, University of Petroleum and Energy Studies (UPES)  
**Date:** November 2026  

---

## Overview

The purpose of this assignment is to explore how PostgreSQL's native `jsonb` data type allows a single relational database to act as both a traditional SQL engine and a document-style NoSQL database. We evaluate how hybrid tables work, examine the difference between text and binary JSON storage, test query operators and GIN indexing, and compare the implementation with MongoDB.

---

## Part A — Conceptual Questions

### Question 1: What is `jsonb` in PostgreSQL, and how does it differ from the plain `json` type?

#### Answer
PostgreSQL supports two ways to store JSON data: `json` and `jsonb`. The biggest difference between them comes down to how they are stored on disk, which directly affects write performance versus query performance.

The plain `json` type simply stores an exact copy of the input text as a raw string. When you insert data, Postgres only checks whether the JSON syntax is valid, without parsing it into any internal structure. As a result, it preserves everything exactly as typed—including whitespace, indentations, duplicate object keys, and the original key ordering. Because very little processing happens on ingest, **writes and insertions are very fast**. The downside is retrieval: whenever you query or extract a specific field, Postgres must re-parse the entire JSON string from scratch every single time. It also cannot be indexed using GIN, making lookups on large datasets slow.

`jsonb`, which stands for "JSON Binary", works differently. During insertion, Postgres parses the JSON string into an internal, decomposed binary format. It strips out unnecessary whitespace, sorts the keys internally for faster lookup, and deduplicates keys by keeping only the last value provided. This parsing step introduces a slight **write overhead**, making insertions slightly slower than with plain `json`. However, `jsonb` is **dramatically faster for reads and queries** because Postgres can traverse the binary tree without re-parsing. More importantly, `jsonb` supports GIN indexes and specialized operators like `@>` and `?`.

#### SQL Demonstration
```sql
-- Comparison table for json vs jsonb storage
CREATE TABLE json_storage_test (
    id SERIAL PRIMARY KEY,
    raw_json JSON,
    binary_json JSONB
);

-- Insert identical JSON payloads with spaces and duplicate keys
INSERT INTO json_storage_test (raw_json, binary_json)
VALUES (
    '{"title":  "SQL Guide", "pages": 300, "pages": 350}',
    '{"title":  "SQL Guide", "pages": 300, "pages": 350}'
);

-- Inspect how each column stored the data
SELECT raw_json, binary_json FROM json_storage_test;

/* Result:
raw_json:    {"title":  "SQL Guide", "pages": 300, "pages": 350}  (retains whitespace & duplicates)
binary_json: {"pages": 350, "title": "SQL Guide"}                 (normalized, deduplicated, sorted keys)
*/
```

---

### Question 2: How can PostgreSQL work as both a SQL and a NoSQL database in the same table?

#### Answer
Traditionally, databases are treated as either strictly relational (SQL) or document-oriented (NoSQL). PostgreSQL bridges this gap by allowing us to combine both styles within the same physical table.

In a typical product catalog, most items share fundamental properties like an ID, a name, a category, and a base price. In SQL, we define these as fixed, typed columns (`id`, `name`, `price`). This provides relational benefits: strict type enforcement, primary keys, `NOT NULL` constraints, check constraints (such as `price >= 0`), and fast B-Tree indexing.

However, different products have completely different technical attributes. Books have authors and page counts; laptops have RAM and processor models; clothes have sizes and colors. In a purely relational schema, you either have to add dozens of nullable columns (causing wide, sparse tables with lots of `NULL` values) or build a complicated Entity-Attribute-Value (EAV) table.

With PostgreSQL, we can simply add an `attributes` column with the `jsonb` data type. The fixed columns handle the structured, universal data, while the `jsonb` column holds the dynamic, category-specific attributes without requiring any table migrations (`ALTER TABLE`). This lets us write single SQL queries that filter on both relational columns (`WHERE price <= 1000`) and nested JSON attributes (`AND attributes @> '{"wireless": true}'`) at the same time, all backed by standard ACID transactions and foreign key support.

#### SQL Demonstration
```sql
-- Hybrid product catalog table
CREATE TABLE products (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY, -- Relational PK
    name VARCHAR(100) NOT NULL,                           -- Relational strict string
    category VARCHAR(50) NOT NULL,                       -- Relational category
    price NUMERIC(10,2) NOT NULL CHECK (price >= 0),     -- Relational domain constraint
    attributes JSONB                                     -- NoSQL schemaless attributes
);

-- Insert records with varying dynamic attributes
INSERT INTO products (name, category, price, attributes) VALUES
('Clean Code', 'book', 499.00, '{"author": "Robert C. Martin", "pages": 464}'),
('Wireless Mouse', 'accessory', 29.99, '{"wireless": true, "dpi": 4000, "color": "Black"}');

-- Query combining relational filters and NoSQL JSON containment
SELECT name, price, attributes ->> 'dpi' AS dpi
FROM products
WHERE category = 'accessory'
  AND price < 50.00
  AND attributes @> '{"wireless": true}';
```

---

### Question 3: Give an example of a `jsonb` query using each of these operators, with the value it returns: `->`, `->>`, `@>`, `?`, and explain the difference between the first two.

#### Answer
PostgreSQL provides several operators for querying and extracting data from `jsonb` columns:

1. **`->` (Get JSON element/object):** Extracts a field by key or array element by index, and returns the result as **`jsonb`**. Because it returns JSON, string values remain enclosed in double quotes.
2. **`->>` (Get JSON value as Text):** Extracts a field or array element and returns the result as plain SQL **`text`**, stripping away surrounding JSON quotes.
3. **Difference between `->` and `->>`:**  
   The difference is the returned data type. `->` returns `jsonb`, which is useful when you want to chain operators to drill deeper into nested structures (for example, `attributes -> 'dimensions' ->> 'width'`). In contrast, `->>` returns terminal `text`. This is required whenever you want to compare strings, use `LIKE`, or cast the value into SQL types such as `::int`, `::numeric`, or `::date`. You cannot cast the output of `->` directly to an integer without extracting it as text first.
4. **`@>` (Contains):** Checks whether the JSONB document on the left contains the JSONB structure on the right. Returns a boolean (`true` or `false`) and works with GIN indexes.
5. **`?` (Key exists):** Checks whether a specific top-level text key exists inside the JSONB object. Returns a boolean (`true` or `false`).

#### SQL Demonstration & Output Values
```sql
-- Given row: ('Clean Code', 'book', 499.00, '{"author": "Robert C. Martin", "pages": 464}')

-- 1. Operator -> (Returns value as jsonb with quotes)
SELECT attributes -> 'author' AS author_jsonb FROM products WHERE name = 'Clean Code';
-- Value returned: "Robert C. Martin" (type: jsonb)

-- 2. Operator ->> (Returns value as plain text without quotes)
SELECT attributes ->> 'author' AS author_text FROM products WHERE name = 'Clean Code';
-- Value returned: Robert C. Martin (type: text)

-- 3. Operator @> (Containment check)
SELECT name FROM products WHERE attributes @> '{"author": "Robert C. Martin"}';
-- Value returned: Clean Code (condition evaluates to TRUE)

-- 4. Operator ? (Top-level key existence)
SELECT name FROM products WHERE attributes ? 'pages';
-- Value returned: Clean Code (condition evaluates to TRUE because key 'pages' exists)
```

---

### Question 4: How can a GIN index on a `jsonb` column change query performance? State what kind of query it speeds up and one query it does not help with.

#### Answer
Without an index, querying inside a `jsonb` column forces PostgreSQL to run a Sequential Scan (`Seq Scan`). The engine must read every row from disk and parse the binary data, causing noticeable latency on tables with thousands or millions of records.

A Generalized Inverted Index (GIN) dramatically speeds this up. It unpacks every key and leaf value inside the JSON documents into an inverted index. Each distinct key/value points directly to the physical row IDs (TIDs) where it appears. This lets Postgres use a `Bitmap Index Scan` to fetch matching rows in logarithmic time, touching only the relevant disk pages.

**What it speeds up:**  
A standard GIN index (`USING GIN (attributes)`) speeds up containment and key-existence queries:
- Containment searches using `@>` (e.g., `WHERE attributes @> '{"wireless": true}'`)
- Key existence searches using `?`, `?|`, and `?&`
- JSON path searches using `@@`.

**One query it does NOT help with:**  
A default GIN index does not help with scalar range queries using `->>`, such as:
```sql
WHERE (attributes ->> 'ram_gb')::int >= 16;
```
Because the default GIN operator class indexes structural keys and elements for presence rather than ordered numbers, Postgres cannot use it for comparisons (`>`, `<`, `>=`) and reverts to a full table scan. To speed up range filters on extracted attributes, you must create a dedicated B-Tree expression index instead.

#### SQL Demonstration
```sql
-- Create GIN index on the attributes column
CREATE INDEX idx_products_attributes ON products USING GIN (attributes);

-- Speeds up: Containment query (Uses Bitmap Index Scan)
EXPLAIN ANALYZE
SELECT name FROM products WHERE attributes @> '{"wireless": true}';

-- Does NOT use GIN index: Range comparison (Requires B-Tree index, otherwise Seq Scan)
EXPLAIN ANALYZE
SELECT name FROM products WHERE (attributes ->> 'ram_gb')::int >= 16;

-- To fix the range comparison query:
CREATE INDEX idx_products_ram ON products (((attributes ->> 'ram_gb')::int));
```

---

### Question 5: Where could PostgreSQL + `jsonb` replace a MongoDB deployment, and where would MongoDB still be the better fit?

#### Answer
PostgreSQL with `jsonb` and MongoDB both store JSON documents, but they serve different architectural needs:

1. **Transactions & Joins:** PostgreSQL offers full ACID transactions with serializable isolation across relational tables and `jsonb` documents, plus powerful relational joins (`JOIN`). MongoDB supports multi-document transactions and `$lookup`, but they add noticeable coordination overhead across clusters and are slower for complex relational models.
2. **Schema Enforcement:** PostgreSQL gives you the best of both worlds: strict relational checks (`NOT NULL`, foreign keys) on core columns with flexible `jsonb` for variable attributes. MongoDB is schemaless by default, relying on application-level or optional validator rules.
3. **Horizontal Scaling:** **This is where MongoDB is clearly better.** MongoDB was engineered for native horizontal scale-out. It provides automated sharding, rebalancing, and replica failover out of the box. Scaling PostgreSQL horizontally across clusters usually requires extra extensions like Citus.

**Summary:** PostgreSQL + `jsonb` is a great replacement for MongoDB when your application is predominantly relational with some dynamic attributes (like e-commerce catalogs or user profiles), letting you avoid running two databases. MongoDB is still the better fit for high-throughput, purely document-based workloads that need elastic horizontal scaling across commodity servers (like IoT sensor streams or real-time event logs).

#### SQL Demonstration
```sql
-- Cross-table JOIN and transactional update with JSONB attributes
BEGIN;

SELECT p.name, p.price, p.attributes ->> 'author' AS author
FROM products p
WHERE p.category = 'book'
  AND p.attributes @> '{"publisher": "Prentice Hall"}'
FOR UPDATE;

UPDATE products
SET price = price * 0.90
WHERE attributes @> '{"publisher": "Prentice Hall"}';

COMMIT;
```

---

## Part B — Hands-on Exercise: Product Catalog

All steps below were tested and executed on live instances of **PostgreSQL 16** and **MongoDB 7.0**.

---

### Task 1 — Schema Creation

We create the `products` table containing fixed relational columns and one flexible `attributes JSONB` column:

```sql
DROP TABLE IF EXISTS products;

CREATE TABLE products (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    category VARCHAR(50) NOT NULL,
    price NUMERIC(10,2) NOT NULL,
    attributes JSONB
);
```

---

### Task 2 — Insert Data

We insert **5 products across 3 distinct categories** (`book`, `laptop`, and `accessory`). Each category has its own distinct set of attribute keys:
- **`book`**: keys `author`, `pages`, `publisher`
- **`laptop`**: keys `cpu`, `ram_gb`, `storage_ssd_gb`
- **`accessory`**: keys `color`, `wireless`, `dpi`

```sql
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
```

#### Verification Query:
```sql
SELECT id, name, category, price, attributes FROM products;
```

#### Execution Output:
```text
 id |                 name                  | category  |  price  |                                 attributes                                 
----+---------------------------------------+-----------+---------+----------------------------------------------------------------------------
  1 | Clean Code                            | book      |  499.00 | {"pages": 464, "author": "Robert C. Martin", "publisher": "Prentice Hall"}
  2 | Designing Data-Intensive Applications | book      |  899.00 | {"pages": 616, "author": "Martin Kleppmann", "publisher": "O'Reilly"}
  3 | MacBook Pro 14                        | laptop    | 1999.00 | {"cpu": "Apple M3 Pro", "ram_gb": 18, "storage_ssd_gb": 512}
  4 | Dell XPS 15                           | laptop    | 1699.00 | {"cpu": "Intel Core i7-13700H", "ram_gb": 16, "storage_ssd_gb": 1024}
  5 | Wireless Mouse                        | accessory |   29.99 | {"dpi": 4000, "color": "Graphite Black", "wireless": true}
(5 rows)
```

---

### Task 3 — Query by Category-Specific Attribute

Here we write **one query per category**, filtering solely on an attribute unique to that category (without filtering on `name`, `category`, or `price`):

#### 1. Book Query (Filter on `pages > 500`):
```sql
SELECT name, attributes ->> 'author' AS author, (attributes ->> 'pages')::int AS pages
FROM products
WHERE (attributes ->> 'pages')::int > 500;
```
**Output:**
```text
                 name                  |      author      | pages 
---------------------------------------+------------------+-------
 Designing Data-Intensive Applications | Martin Kleppmann |   616
(1 row)
```

#### 2. Laptop Query (Filter on `ram_gb >= 16`):
```sql
SELECT name, attributes ->> 'cpu' AS cpu, (attributes ->> 'ram_gb')::int AS ram_gb
FROM products
WHERE (attributes ->> 'ram_gb')::int >= 16;
```
**Output:**
```text
      name      |         cpu          | ram_gb 
----------------+----------------------+--------
 MacBook Pro 14 | Apple M3 Pro         |     18
 Dell XPS 15    | Intel Core i7-13700H |     16
(2 rows)
```

#### 3. Accessory Query (Filter on `dpi >= 3000`):
```sql
SELECT name, attributes ->> 'color' AS color, (attributes ->> 'dpi')::int AS dpi
FROM products
WHERE (attributes ->> 'dpi')::int >= 3000;
```
**Output:**
```text
      name      |     color      | dpi  
----------------+----------------+------
 Wireless Mouse | Graphite Black | 4000
(1 row)
```

---

### Task 4 — Containment Query

Using the containment operator `@>`, we find any product that contains `{"wireless": true}` inside its `attributes`:

```sql
SELECT name, category, price, attributes
FROM products
WHERE attributes @> '{"wireless": true}';
```

#### Execution Output:
```text
      name      | category  | price |                         attributes                         
----------------+-----------+-------+------------------------------------------------------------
 Wireless Mouse | accessory | 29.99 | {"dpi": 4000, "color": "Graphite Black", "wireless": true}
(1 row)
```

---

### Task 5 — Update JSONB Without Altering the Table

We add a new key `discount_pct: 10` to the Wireless Mouse record using the concatenation operator `||`. Because the column is `jsonb`, no `ALTER TABLE` statement or schema change is needed:

```sql
UPDATE products
SET attributes = attributes || '{"discount_pct": 10}'
WHERE name = 'Wireless Mouse';

-- Verify the update
SELECT name, attributes 
FROM products 
WHERE name = 'Wireless Mouse';
```

#### Execution Output:
```text
UPDATE 1

      name      |                                   attributes                                   
----------------+--------------------------------------------------------------------------------
 Wireless Mouse | {"dpi": 4000, "color": "Graphite Black", "wireless": true, "discount_pct": 10}
(1 row)
```

---

### Task 6 — Index and Compare

We create a GIN index on the `attributes` column and compare execution plans using `EXPLAIN ANALYZE`:

```sql
-- 1. Explain analyze before creating the index
EXPLAIN ANALYZE
SELECT name FROM products WHERE attributes @> '{"wireless": true}';
```
**Plan Before Index:**
```text
                                             QUERY PLAN                                              
-----------------------------------------------------------------------------------------------------
 Seq Scan on products  (cost=0.00..12.38 rows=2 width=218) (actual time=0.027..0.029 rows=1 loops=1)
   Filter: (attributes @> '{"wireless": true}'::jsonb)
   Rows Removed by Filter: 4
 Planning Time: 0.100 ms
 Execution Time: 0.071 ms
```

```sql
-- 2. Create the GIN index
CREATE INDEX idx_products_attributes ON products USING GIN (attributes);
```

#### Query Optimizer Notes:
Because our sample table only has 5 rows, all rows fit easily inside a single 8KB disk page. The PostgreSQL query planner recognizes that reading that single page sequentially is faster than reading the GIN index pages, building a bitmap, and then looking up the heap block. 

To observe how the GIN index works on larger datasets or when index scans are prioritized, we run `EXPLAIN ANALYZE` with `SET enable_seqscan = off`:

```sql
SET enable_seqscan = off;
EXPLAIN ANALYZE
SELECT name FROM products WHERE attributes @> '{"wireless": true}';
SET enable_seqscan = on;
```

**Plan After Index (Using GIN Index):**
```text
                                                           QUERY PLAN                                                            
---------------------------------------------------------------------------------------------------------------------------------
 Bitmap Heap Scan on products  (cost=12.93..16.94 rows=1 width=218) (actual time=0.045..0.046 rows=1 loops=1)
   Recheck Cond: (attributes @> '{"wireless": true}'::jsonb)
   Heap Blocks: exact=1
   ->  Bitmap Index Scan on idx_products_attributes  (cost=0.00..12.93 rows=1 width=0) (actual time=0.029..0.029 rows=1 loops=1)
         Index Cond: (attributes @> '{"wireless": true}'::jsonb)
 Planning Time: 0.593 ms
 Execution Time: 0.122 ms
```

**Observations:**
1. The GIN index performs a **Bitmap Index Scan**, checking only the relevant inverted index entry instead of inspecting every tuple.
2. In production databases with millions of documents, this turns an $O(N)$ sequential table scan into an $O(\log N)$ index lookup.

---

### Task 7 — MongoDB Comparison

We recreate the exact same 5 products as documents in a MongoDB collection (`products`) using `mongosh`, execute the equivalent queries, and observe the differences.

#### 1. Ingestion in MongoDB (`mongosh`):
```javascript
db.products.insertMany([
  {
    name: "Clean Code",
    category: "book",
    price: 499.00,
    attributes: {
      author: "Robert C. Martin",
      pages: 464,
      publisher: "Prentice Hall"
    }
  },
  {
    name: "Designing Data-Intensive Applications",
    category: "book",
    price: 899.00,
    attributes: {
      author: "Martin Kleppmann",
      pages: 616,
      publisher: "O'Reilly"
    }
  },
  {
    name: "MacBook Pro 14",
    category: "laptop",
    price: 1999.00,
    attributes: {
      cpu: "Apple M3 Pro",
      ram_gb: 18,
      storage_ssd_gb: 512
    }
  },
  {
    name: "Dell XPS 15",
    category: "laptop",
    price: 1699.00,
    attributes: {
      cpu: "Intel Core i7-13700H",
      ram_gb: 16,
      storage_ssd_gb: 1024
    }
  },
  {
    name: "Wireless Mouse",
    category: "accessory",
    price: 29.99,
    attributes: {
      color: "Graphite Black",
      wireless: true,
      dpi: 4000
    }
  }
]);
```

#### 2. Equivalent Category Queries (Task 3 in Mongo):

- **Book Query (`pages > 500`):**
  ```javascript
  db.products.find(
    { "attributes.pages": { $gt: 500 } },
    { name: 1, "attributes.author": 1, "attributes.pages": 1, _id: 0 }
  );
  ```
  *Output:*
  ```json
  [
    {
      "name": "Designing Data-Intensive Applications",
      "attributes": {
        "author": "Martin Kleppmann",
        "pages": 616
      }
    }
  ]
  ```

- **Laptop Query (`ram_gb >= 16`):**
  ```javascript
  db.products.find(
    { "attributes.ram_gb": { $gte: 16 } },
    { name: 1, "attributes.cpu": 1, "attributes.ram_gb": 1, _id: 0 }
  );
  ```
  *Output:*
  ```json
  [
    {
      "name": "MacBook Pro 14",
      "attributes": {
        "cpu": "Apple M3 Pro",
        "ram_gb": 18
      }
    },
    {
      "name": "Dell XPS 15",
      "attributes": {
        "cpu": "Intel Core i7-13700H",
        "ram_gb": 16
      }
    }
  ]
  ```

- **Accessory Query (`dpi >= 3000`):**
  ```javascript
  db.products.find(
    { "attributes.dpi": { $gte: 3000 } },
    { name: 1, "attributes.color": 1, "attributes.dpi": 1, _id: 0 }
  );
  ```
  *Output:*
  ```json
  [
    {
      "name": "Wireless Mouse",
      "attributes": {
        "color": "Graphite Black",
        "dpi": 4000
      }
    }
  ]
  ```

#### 3. Equivalent Containment Query (Task 4 in Mongo):
```javascript
db.products.find(
  { "attributes.wireless": true },
  { name: 1, _id: 0 }
);
```
*Output:*
```json
[ { "name": "Wireless Mouse" } ]
```

#### 4. Equivalent In-Place Update (Task 5 in Mongo):
```javascript
db.products.updateOne(
  { name: "Wireless Mouse" },
  { $set: { "attributes.discount_pct": 10 } }
);

db.products.findOne(
  { name: "Wireless Mouse" },
  { name: 1, attributes: 1, _id: 0 }
);
```
*Output:*
```json
{
  "name": "Wireless Mouse",
  "attributes": {
    "color": "Graphite Black",
    "wireless": true,
    "dpi": 4000,
    "discount_pct": 10
  }
}
```

#### 5. Indexing and Execution Stats in Mongo:
```javascript
db.products.createIndex({ "attributes.wireless": 1 });
db.products.find({ "attributes.wireless": true }).explain("executionStats");
```
*Output stats:* Confirms an `IXSCAN` on index `attributes.wireless_1` followed by a `FETCH` stage, examining exactly 1 key and 1 document (`totalKeysExamined: 1, totalDocsExamined: 1`).

---

### Practical Comparison: PostgreSQL + JSONB vs. MongoDB

| Aspect | PostgreSQL + `jsonb` | MongoDB (`mongosh`) |
| :--- | :--- | :--- |
| **Query Syntax** | Standard SQL with JSON operators (`->`, `->>`, `@>`) and `jsonpath`. | JSON query documents with filter operators (`$gt`, `$gte`, `$set`). |
| **Field Access** | Extracted via operators like `attributes ->> 'ram_gb'`. | Direct dot-notation like `"attributes.ram_gb"`. |
| **Indexing Approach** | A single **GIN index** indexes all nested keys and values for containment. B-tree expression indexes are used for range queries. | Uses individual B-tree single-field or compound indexes on specific paths. Wildcard indexes also available. |
| **Data Integrity** | Combines strict SQL constraints (`NOT NULL`, foreign keys) with flexible JSONB data. | Schemaless documents by default; optional JSON Schema validation. |
| **Transactions & Joins** | Enterprise ACID transactions and relational joins (`JOIN`) across multiple tables. | Multi-document transactions supported, but joins (`$lookup`) are more limited. |
| **When to Use** | When most of your data is relational, but some entities need flexible attributes. | When your application is purely document-based and requires heavy horizontal scaling across clusters. |

---

## Conclusion

PostgreSQL's `jsonb` feature provides a practical middle ground between relational databases and document stores. For projects that need the safety of SQL alongside the flexibility of NoSQL attributes, using PostgreSQL with `jsonb` offers the functionality of MongoDB without the complexity of managing two separate database systems.
