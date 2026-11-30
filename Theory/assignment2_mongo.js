// ============================================================================
// Assignment 2: Task 7 - MongoDB Comparison Script (mongosh)
// Student Name: Divyanshu Kumar | SAP ID: 590018926
// UPES School of Computer Science | Backend Development (THEORY)
// ============================================================================

db = db.getSiblingDB("catalog_assignment2");
db.products.drop();

// Task 7.1: Insert documents equivalent to PostgreSQL products table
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

console.log("Inserted 5 documents into MongoDB catalog_assignment2.products\n");

// Task 7.2: Equivalent queries for each category (Task 3)
console.log("--- 1. Book Query (pages > 500) ---");
printjson(db.products.find(
  { "attributes.pages": { $gt: 500 } },
  { name: 1, "attributes.author": 1, "attributes.pages": 1, _id: 0 }
).toArray());

console.log("\n--- 2. Laptop Query (ram_gb >= 16) ---");
printjson(db.products.find(
  { "attributes.ram_gb": { $gte: 16 } },
  { name: 1, "attributes.cpu": 1, "attributes.ram_gb": 1, _id: 0 }
).toArray());

console.log("\n--- 3. Accessory Query (dpi >= 3000) ---");
printjson(db.products.find(
  { "attributes.dpi": { $gte: 3000 } },
  { name: 1, "attributes.color": 1, "attributes.dpi": 1, _id: 0 }
).toArray());

// Task 7.3: Equivalent Containment Query (Task 4)
console.log("\n--- 4. Containment Query (wireless: true) ---");
printjson(db.products.find(
  { "attributes.wireless": true },
  { name: 1, _id: 0 }
).toArray());

// Task 7.4: Equivalent In-place Update (Task 5)
console.log("\n--- 5. In-Place Document Update ($set discount_pct) ---");
db.products.updateOne(
  { name: "Wireless Mouse" },
  { $set: { "attributes.discount_pct": 10 } }
);
printjson(db.products.findOne({ name: "Wireless Mouse" }, { name: 1, attributes: 1, _id: 0 }));

// Task 7.5: Indexing and Explain (Task 6)
console.log("\n--- 6. MongoDB Indexing & Execution Stats ---");
db.products.createIndex({ "attributes.wireless": 1 });
const explainStats = db.products.find({ "attributes.wireless": true }).explain("executionStats").executionStats;
console.log("Execution Stage:", explainStats.executionStages.stage);
console.log("Input Stage:", explainStats.executionStages.inputStage.stage);
console.log("Index Name:", explainStats.executionStages.inputStage.indexName);
console.log("Total Keys Examined:", explainStats.totalKeysExamined);
console.log("Total Docs Examined:", explainStats.totalDocsExamined);
