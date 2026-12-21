# Why an IndexedDB index on a checkbox can look empty

My little todo database used the title as its primary key. By version 4 I wanted to add an index on `completed` without asking anyone to clear the database.

The sample stored `completed: false`. That works as a property of a stored object. A boolean isn't a valid IndexedDB key, though. A record with that value gets no entry in the index, and passing false to `IDBKeyRange.only` raises DataError. A successful write and a successful store scan can hide the problem.

Here's a reconstruction using 0 and 1 for the indexed field. It also upgrades old boolean rows. If version 4 already exists, opening version 4 again won't trigger the upgrade, so use 5.

```javascript
function openTodos() {
  return new Promise((resolve, reject) => {
    const request = indexedDB.open("MyDatabase", 5)
    request.onblocked = () => console.warn("Close older tabs using MyDatabase")
    request.onerror = () => reject(request.error)
    request.onupgradeneeded = () => {
      const db = request.result
      const store = db.objectStoreNames.contains("todos")
        ? request.transaction.objectStore("todos")
        : db.createObjectStore("todos", { keyPath: "title" })

      if (!store.indexNames.contains("todos_completed_idx")) {
        store.createIndex("todos_completed_idx", "completed")
      }
      const scan = store.openCursor()
      scan.onsuccess = () => {
        const cursor = scan.result
        if (!cursor) return
        const row = cursor.value
        if (typeof row.completed === "boolean") {
          cursor.update({ ...row, completed: Number(row.completed) })
        }
        cursor.continue()
      }
    }
    request.onsuccess = () => {
      const db = request.result
      db.onversionchange = () => db.close()
      resolve(db)
    }
  })
}

function run(db, mode, operation) {
  return new Promise((resolve, reject) => {
    const tx = db.transaction("todos", mode)
    tx.onabort = () => reject(tx.error)
    const request = operation(tx.objectStore("todos"))
    tx.oncomplete = () => resolve(request.result)
  })
}

const db = await openTodos()
await run(db, "readwrite", s => s.put({ title: "Learn IndexedDB", completed: 0 }))
const pending = await run(db, "readonly", s => s.index("todos_completed_idx").getAll(0))
console.log(pending)
db.close()
```

Run this as a module on a test origin. The upgrade uses the transaction already open inside `onupgradeneeded`. The ordinary write waits for transaction completion because an individual request can succeed before the transaction aborts.

With title as the key, repeating `put` replaces the same row. Use `add` to catch duplicate titles, or give tasks stable IDs if titles can change. At the UI boundary convert a checkbox with `Number(checkbox.checked)` on every write.
