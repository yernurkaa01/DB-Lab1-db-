# Laboratory Work №10 — SQL Transactions and Isolation Levels

**DBMS:** PostgreSQL
**SQL code:** [`10.sql`](10.sql)

Tasks that need two sessions are marked `[T1]` / `[T2]` in the SQL file, with `STEP` numbers that show the order of execution.

> **Note about PostgreSQL.** PostgreSQL is stricter than the SQL standard in two places, and this changes some results:
> - `READ UNCOMMITTED` behaves exactly like `READ COMMITTED`, so **dirty reads never happen** (Task 6).
> - `REPEATABLE READ` uses one snapshot for the whole transaction, so **phantom reads do not happen** at this level either (Task 5).

---

## Task 1: Basic Transaction with COMMIT

| Account | Before | After |
|---|---|---|
| Alice | 1000.00 | **900.00** |
| Bob | 500.00 | **600.00** |
| Wally | 750.00 | 750.00 |

**a) What are the balances of Alice and Bob after the transaction?**
Alice = 900.00, Bob = 600.00.

**b) Why is it important to group these two UPDATE statements in a single transaction?**
A transfer is one logical operation: money leaves one account and arrives in another. If the two updates are in one transaction, they are atomic: either both happen or neither happens. Money cannot disappear or appear from nowhere, and other users never see the moment when Alice has already been debited but Bob has not yet been credited.

**c) What would happen if the system crashed between the two UPDATE statements without a transaction?**
The first UPDATE would already be saved, and the second one would never run. Alice would lose 100.00, Bob would not receive it, and 100.00 would disappear from the system. With a transaction, the unfinished work is rolled back after the restart and both balances stay as they were.

---

## Task 2: Using ROLLBACK

**a) What was Alice's balance after the UPDATE but before ROLLBACK?**
400.00 (900.00 − 500.00). This value was visible only inside this transaction.

**b) What is Alice's balance after ROLLBACK?**
900.00. ROLLBACK undid the UPDATE.

**c) In what situations would you use ROLLBACK in a real application?**
- An error happened in the middle of a multi-step operation (for example, a failed constraint or a server error).
- A business rule is violated: not enough money, product out of stock, wrong amount.
- The user cancelled the operation before confirming it.
- An exception was caught in the application code and the data must return to the previous consistent state.

---

## Task 3: Working with SAVEPOINTs

**a) After COMMIT, what are the balances of Alice, Bob, and Wally?**

| Account | Before | After |
|---|---|---|
| Alice | 900.00 | **800.00** |
| Bob | 600.00 | **600.00** |
| Wally | 750.00 | **850.00** |

**b) Was Bob's account ever credited? Why or why not in the final state?**
Inside the transaction, yes: Bob had 700.00 for a moment. But `ROLLBACK TO my_savepoint` undid every change made after the savepoint, including Bob's credit. Only the changes made before the savepoint (Alice −100) and after the rollback (Wally +100) were committed. So in the final state Bob was not credited.

**c) What is the advantage of using SAVEPOINT over starting a new transaction?**
A savepoint undoes only part of the transaction. The work done before the savepoint stays, and the whole operation is still one atomic unit. If we used a full ROLLBACK and a new transaction, we would lose Alice's debit and have to do it again. If we committed the first part separately, the data would be in a half-finished state between the two transactions, and other users could see it.

---

## Task 4: Isolation Level Demonstration

**a) In Scenario A, what data does Terminal 1 see before and after Terminal 2 commits?**

| Moment | Terminal 1 sees |
|---|---|
| Before T2 commits | Coke 2.50, Pepsi 3.00 |
| After T2 commits | Fanta 3.50 |

Inside one transaction, Terminal 1 got different results for the same query. This is a non-repeatable read and a phantom.

**b) In Scenario B, what data does Terminal 1 see?**
Before the second scenario the table was reset to Coke and Pepsi.

| Moment | Terminal 1 sees |
|---|---|
| Before T2 commits | Coke 2.50, Pepsi 3.00 |
| After T2 commits | Coke 2.50, Pepsi 3.00 (same) |
| After T1 commits (new query) | Fanta 3.50 |

**c) Explain the difference in behavior between READ COMMITTED and SERIALIZABLE.**
- **READ COMMITTED** takes a new snapshot for **every statement**. Each SELECT sees all data committed before that SELECT started, so a second SELECT can see other transactions' changes.
- **SERIALIZABLE** takes one snapshot at the **first statement of the transaction** and uses it until the end. Changes committed by others later are invisible, so the transaction works as if it ran alone. If concurrent transactions could produce a result that is impossible in any serial order, PostgreSQL aborts one of them with a serialization error, and it must be retried.

---

## Task 5: Phantom Read Demonstration

| Moment | MAX(price) | MIN(price) |
|---|---|---|
| T1, first query | 3.50 | 3.50 |
| T1, after T2 inserted Sprite (4.00) | 3.50 | 3.50 |
| After T1 commits | 4.00 | 3.50 |

**a) Does Terminal 1 see the new product inserted by Terminal 2?**
No. In PostgreSQL, REPEATABLE READ uses one snapshot for the whole transaction, so the new row (Sprite) is invisible until Terminal 1 finishes. Under the SQL standard, REPEATABLE READ **allows** phantoms, so in some other DBMSs Terminal 1 could see MAX = 4.00 in the second query.

**b) What is a phantom read?**
A transaction runs the same query with a condition (`WHERE shop = 'Joe''s Shop'`) twice and gets a different **set of rows**, because another transaction committed an INSERT or DELETE of rows that match this condition. The new rows are the "phantoms". It differs from a non-repeatable read, where an **existing** row changes its values.

**c) Which isolation level prevents phantom reads?**
By the SQL standard, only **SERIALIZABLE**. In PostgreSQL, **REPEATABLE READ** prevents them too.

---

## Task 6: Dirty Read Demonstration

| Moment | Fanta price seen by T1 |
|---|---|
| Before T2's UPDATE | 3.50 |
| T2 updated to 99.99, not committed | 3.50 |
| After T2's ROLLBACK | 3.50 |

**a) Did Terminal 1 see the price of 99.99? Why is this problematic?**
No. PostgreSQL accepts `READ UNCOMMITTED` (`SHOW transaction_isolation` returns `read uncommitted`), but it runs it as `READ COMMITTED`, so uncommitted data is never visible.
In a DBMS that really allows dirty reads, T1 would see 99.99, a price that was **never committed** and was rolled back a moment later. If T1 used this value (charged a customer, made a report, made a decision), it would act on data that never existed in the database.

**b) What is a dirty read?**
Reading data that another transaction has changed but **not committed yet**. If that transaction rolls back, the reader has used values that never officially existed.

**c) Why should READ UNCOMMITTED be avoided in most applications?**
It allows dirty reads, non-repeatable reads and phantoms, so results can be based on data that will be rolled back. Calculations, reports and decisions can become wrong. Its only benefit is fewer locks, and that is acceptable only for rough statistics where accuracy does not matter. In PostgreSQL it gives no benefit at all, because it works the same as READ COMMITTED.

---

## Independent Exercises

### Exercise 1: Transfer $200 from Bob to Wally only if Bob has enough money

The transfer is done in a `DO` block inside a transaction:
1. The block reads Bob's balance into a variable.
2. If the balance is less than the amount, `RAISE EXCEPTION` stops the block.
3. Otherwise both UPDATEs run, and the transaction is committed.

If an exception is raised, PostgreSQL puts the transaction in the aborted state. After that, `COMMIT` cannot save anything: PostgreSQL answers `ROLLBACK` and cancels the whole transaction, so a half-done transfer is impossible. The second test block shows this.

| Run | Bob | Wally | Result |
|---|---|---|---|
| Before | 600.00 | 850.00 | |
| Transfer 200.00 | **400.00** | **1050.00** | committed |
| Transfer 1000.00 (test) | 400.00 | 1050.00 | `ERROR: Insufficient funds`, then `COMMIT` → `ROLLBACK`, nothing changed |

### Exercise 2: Transaction with multiple savepoints

| Step | Action | Water inside the transaction |
|---|---|---|
| 1 | INSERT Water 1.00 | exists, 1.00 |
| 2 | SAVEPOINT `sp1` | |
| 3 | UPDATE price to 1.50 | exists, 1.50 |
| 4 | SAVEPOINT `sp2` | |
| 5 | DELETE Water | does not exist |
| 6 | ROLLBACK TO `sp1` | exists, 1.00 |
| 7 | COMMIT | saved |

Rolling back to `sp1` cancels the UPDATE and the DELETE, and it also destroys the later savepoint `sp2`. Only the INSERT stays.

**Final state of the `products` table:**

| id | shop | product | price |
|---|---|---|---|
| 3 | Joe's Shop | Fanta | 3.50 |
| 4 | Joe's Shop | Sprite | 4.00 |
| 5 | Joe's Shop | Water | **1.00** |

### Exercise 3: Two users withdraw from the same account at the same time

**Setup:** account `Shared` has 1000.00. Two users each want to withdraw 800.00. Each one first checks the balance, then withdraws. The correct result is that only one withdrawal succeeds and the balance is **200.00**.

**Order of steps (the same in all scenarios):** T1 reads the balance → T2 reads the balance → T1 updates → T2 updates (waits for T1's row lock) → T1 commits → T2 finishes.

| Scenario | What happens with T2 | Final balance | Correct? |
|---|---|---|---|
| A. READ COMMITTED | Both read 1000.00, so both checks pass. After T1 commits, T2's UPDATE continues on the new value: 200 − 800 | **−600.00** | ❌ overdraft |
| B. REPEATABLE READ | `ERROR: could not serialize access due to concurrent update` → ROLLBACK | **200.00** | ✅ |
| C. SERIALIZABLE | `ERROR: could not serialize access due to concurrent update` → ROLLBACK | **200.00** | ✅ |
| D. READ COMMITTED + `SELECT ... FOR UPDATE` | T2's SELECT waits for T1, then returns 200.00 → not enough money → ROLLBACK | **200.00** | ✅ |

**Conclusions:**
- In **READ COMMITTED**, a check made by one SELECT and a later UPDATE are not protected from each other. Both users pass the check with an old value, and the account goes negative (a race condition).
- **REPEATABLE READ** and **SERIALIZABLE** do not let T2 change a row that was changed after T2's snapshot. T2 gets an error and must retry. On retry it sees 200.00 and refuses the withdrawal.
- **SELECT ... FOR UPDATE** fixes the problem even in READ COMMITTED: the second user waits for the lock and then reads the actual balance. No error or retry is needed.

### Exercise 4: Sally sees MAX < MIN

The `sells` table at the start: Joe's Shop sells Coke 2.50 and Pepsi 3.00.
- **Sally** runs two queries: `(max)` = `SELECT MAX(price)`, `(min)` = `SELECT MIN(price)`.
- **Joe** replaces his products: `(del)` deletes all his rows, `(ins)` inserts Fanta 3.50.

**Part 1: the problem (no transactions).** Order of steps: `(max)` → `(del)` → `(ins)` → `(min)`.

| Query | Result |
|---|---|
| Sally `(max)` | 3.00 (old data) |
| Sally `(min)` | 3.50 (new data) |

Sally gets **MAX = 3.00 < MIN = 3.50**, which is impossible for any real state of the table. Her queries saw two different states of the database.

**Part 2: the fix.** Joe puts `(del)` and `(ins)` in **one transaction**, and Sally puts `(max)` and `(min)` in one **REPEATABLE READ** transaction.

| Query | Result |
|---|---|
| Sally `(max)` | 3.00 |
| Joe's transaction commits | |
| Sally `(min)` | 2.50 |
| Sally, new transaction | MAX = 3.50, MIN = 3.50 |

Now both of Sally's queries see the same snapshot (the state before Joe's change), so MAX ≥ MIN. Her next transaction sees Joe's change as a whole.

Both parts of the fix are needed:
- Joe's transaction makes sure nobody sees his half-finished change (shop with no products).
- Sally's REPEATABLE READ makes both of her queries use one snapshot. If Sally used a **READ COMMITTED** transaction, the result would still be 3.00 / 3.50 (checked in practice), because each statement would take a new snapshot.

---

## Self-Assessment Questions

**1. Explain each ACID property with a practical example.**
- **Atomicity:** a bank transfer either debits Alice **and** credits Bob, or does nothing. If the second UPDATE fails, the first is undone.
- **Consistency:** a transaction moves the database from one valid state to another. If there is a rule `CHECK (balance >= 0)`, a withdrawal that breaks it is rejected, and the total amount of money stays correct after a transfer.
- **Isolation:** while Joe updates his prices, Sally's report does not see a half-finished change. Concurrent transactions behave as if they ran one after another.
- **Durability:** after an online shop shows "Order confirmed" (COMMIT), the order is not lost even if the server crashes a second later, because it is already written to the log (WAL) on disk.

**2. What is the difference between COMMIT and ROLLBACK?**
COMMIT ends the transaction and makes all its changes permanent and visible to other transactions. ROLLBACK ends the transaction and cancels all its changes, so the database returns to the state before BEGIN.

**3. When would you use a SAVEPOINT instead of a full ROLLBACK?**
When only the last part of a long transaction failed, and the earlier work is correct and must be kept. For example, in an order with several items, if one item is out of stock, you roll back only this item to the savepoint and continue with the others, instead of cancelling the whole order. It is also used to try a risky step and continue after an error.

**4. Compare and contrast the four SQL isolation levels.**

| Level | Dirty read | Non-repeatable read | Phantom read | Notes |
|---|---|---|---|---|
| READ UNCOMMITTED | possible | possible | possible | fastest, least safe; in PostgreSQL works as READ COMMITTED |
| READ COMMITTED | ❌ | possible | possible | new snapshot for each statement; default in PostgreSQL |
| REPEATABLE READ | ❌ | ❌ | possible (standard); ❌ in PostgreSQL | one snapshot for the whole transaction |
| SERIALIZABLE | ❌ | ❌ | ❌ | the result is the same as some serial order; may abort with a serialization error |

The higher the level, the more anomalies are prevented, but the more waiting, aborts and retries happen, so throughput is lower.

**5. What is a dirty read and which isolation level allows it?**
A dirty read means reading data changed by another transaction that has **not committed yet**. If that transaction rolls back, the reader has used non-existent data. Only **READ UNCOMMITTED** allows it (in PostgreSQL even this level does not).

**6. What is a non-repeatable read? Give an example scenario.**
A transaction reads the same row twice and gets different values, because another transaction changed and committed this row between the two reads.
Example: T1 reads Fanta's price, 3.50. T2 runs `UPDATE products SET price = 4.00 WHERE product = 'Fanta'` and commits. T1 reads Fanta again and gets 4.00. This is possible in READ COMMITTED, but not in REPEATABLE READ.

**7. What is a phantom read? Which isolation levels prevent it?**
A transaction runs the same query with a condition twice and gets a different set of rows, because another transaction inserted or deleted matching rows and committed. Example: T1 counts Joe's products (2), T2 inserts Sprite and commits, T1 counts again (3).
By the SQL standard, only **SERIALIZABLE** prevents phantoms. In PostgreSQL, **REPEATABLE READ** prevents them too.

**8. Why might you choose READ COMMITTED over SERIALIZABLE in a high-traffic application?**
SERIALIZABLE has extra overhead for tracking dependencies between transactions, and under heavy concurrent load many transactions are aborted with serialization errors. Every such transaction must be retried, which wastes time and makes the application code more complex. READ COMMITTED never gives serialization errors and has better throughput. Most operations do not need full isolation, and the critical places (for example, balance checks) can be protected with row locks (`SELECT ... FOR UPDATE`) or atomic conditional updates like `UPDATE ... WHERE balance >= amount`.

**9. Explain how transactions help maintain database consistency during concurrent access.**
- **Atomicity:** other users never see half of a multi-step change (Joe's shop with no products, money debited but not credited).
- **Isolation:** each transaction works with a consistent snapshot or with locks, so anomalies like MAX < MIN (Exercise 4) or two withdrawals from the same money (Exercise 3) do not happen.
- If a conflict cannot be resolved safely, the DBMS makes one transaction wait or aborts it, instead of letting both write incorrect data.

**10. What happens to uncommitted changes if the database system crashes?**
They are lost, and this is correct behavior. When the DBMS restarts, it recovers from its write-ahead log (WAL): changes of committed transactions are restored (Durability), and changes of transactions that did not commit are ignored (Atomicity). The database returns to the last consistent state, as if the unfinished transactions had never started.

---

## Conclusion

In this lab I learned how to group SQL statements into transactions with `BEGIN` and `COMMIT`, and how to cancel them fully with `ROLLBACK` or partly with `SAVEPOINT` / `ROLLBACK TO`. The money transfer tasks showed why atomicity matters: without a transaction, a crash or an error between two updates leaves the data inconsistent.

With two sessions I compared the isolation levels in practice. READ COMMITTED shows other transactions' committed changes in every new statement. REPEATABLE READ and SERIALIZABLE keep one snapshot for the whole transaction. I also found that PostgreSQL is stricter than the SQL standard: READ UNCOMMITTED never allows dirty reads, and REPEATABLE READ also prevents phantoms.

The independent exercises showed real concurrency problems. In READ COMMITTED, two simultaneous withdrawals made the balance −600.00. REPEATABLE READ and SERIALIZABLE prevented this with a serialization error, and `SELECT ... FOR UPDATE` prevented it by making the second user wait. In the Sells example, Sally saw MAX < MIN without transactions, and the problem disappeared only when both Joe and Sally used transactions with a suitable isolation level.

The main takeaway: the isolation level is a trade-off between correctness and performance, and you should choose it based on which anomalies are acceptable for each operation.
