# BankEase – Banking Management System (Web Demonstration)

A local academic demo application for the DBMS ABL 2 micro-project. It uses Flask + MySQL 8.0 and includes eight relational tables, 1:1 / 1:N / M:N relationships, eight sample complex SQL queries in the report, two triggers and two stored procedures.

**Important:** This is a classroom simulation only. Do not enter real customer identity, bank, card, password or financial information. It does not connect to any real bank.

## 1. Install prerequisites

1. Install Python 3.10 or newer.
2. Install MySQL Community Server 8.0 and MySQL Workbench (Workbench is optional but useful).
3. During MySQL setup, remember the `root` password you choose.
4. Start the MySQL server.

## 2. Create the database

Open MySQL Workbench, connect to your local MySQL server, open `database.sql`, and execute the entire script (lightning icon). It creates the `bankease` database, eight tables, sample data, two triggers and two stored procedures.

The script drops and recreates the project's tables. **Do not run it against a database containing data you need.**

## 3. Install Python packages

Open Command Prompt / Terminal in the `BankEase_Web_Project` folder:

```bash
python -m venv .venv
```

Windows:
```bash
.venv\Scripts\activate
```

macOS/Linux:
```bash
source .venv/bin/activate
```

Then:
```bash
pip install -r requirements.txt
```

## 4. Configure database login

Set environment variables before running the app.

Windows Command Prompt:
```bat
set DB_HOST=localhost
set DB_PORT=3306
set DB_USER=root
set DB_PASSWORD=YOUR_MYSQL_ROOT_PASSWORD
set DB_NAME=bankease
```

PowerShell:
```powershell
$env:DB_HOST="localhost"
$env:DB_PORT="3306"
$env:DB_USER="root"
$env:DB_PASSWORD="YOUR_MYSQL_ROOT_PASSWORD"
$env:DB_NAME="bankease"
```

macOS/Linux:
```bash
export DB_HOST=localhost
export DB_PORT=3306
export DB_USER=root
export DB_PASSWORD='YOUR_MYSQL_ROOT_PASSWORD'
export DB_NAME=bankease
```

Replace the password placeholder with the password you created during MySQL installation. Do not share it or put it in screenshots.

## 5. Run the web application

```bash
python app.py
```

Open this address in Chrome:
`http://127.0.0.1:5000`

Keep the terminal open while demonstrating the app. Press Ctrl+C to stop the server.

## 6. Demo flow for faculty

1. Dashboard – show total customers, accounts, balances and transactions.
2. Customers – register a new customer. This inserts into `Customer` and `Customer_Details` (1:1).
3. Accounts – open an account. This calls `sp_open_account`; show `Account`, `Branch` and `Account_Holder`.
4. Transactions – deposit a small amount. `trg_validate_transaction` validates it and `trg_update_balance` updates the account.
5. Try a withdrawal larger than the balance. The validation trigger should reject it.
6. Transfer – select two different accounts and transfer a small amount. `sp_transfer_funds` records both sides within a transaction.
7. Loans – create a loan application and show the `Loan_Applicant` junction table.
8. Reports – show branch-wise totals and customer summaries.

## 7. Verify DBMS objects in MySQL Workbench

```sql
USE bankease;
SHOW TABLES;
SHOW TRIGGERS;
SHOW PROCEDURE STATUS WHERE Db = 'bankease';
```

Check balances and transaction history:
```sql
SELECT AccountID, AccountNumber, Balance FROM Account;
SELECT * FROM Bank_Transaction ORDER BY TransactionDate DESC;
```

## 8. ER diagram

The [BankEase Chen ER diagram](./BankEase_ER_Diagram.svg) documents the existing schema and the requested cardinalities:

- Customer–Account (`Has`): M:N through `Account_Holder`.
- Account–Branch (`Maintains`): N:1.
- Account–Bank_Transaction (`Records`): 1:N.
- Branch–Loan (`Provides`): 1:N.
- Customer–Loan (`Applies`): M:N through `Loan_Applicant`.
- Customer–Customer_Details (`Has_Details`): 1:1; `Customer_Details.CustomerID` is both its primary key and a foreign key to `Customer`.

The supplied `database.sql` already implements these relationships. It is intentionally unchanged; it drops and recreates tables, so use it only for a fresh demo database. Do not execute it against a database containing data you need.

## 9. Notes / troubleshooting

- `Can't connect to MySQL`: start the MySQL80 service and verify port 3306 and credentials.
- `Unknown database 'bankease'`: execute `database.sql` in Workbench.
- `Access denied`: check DB_USER and DB_PASSWORD environment variables.
- `No customers in dropdown`: register a customer first.
- If port 5000 is busy, change the final line in `app.py` to `app.run(debug=True, port=5001)` and open `http://127.0.0.1:5001`.
- If MySQL rejects a trigger or procedure, confirm you imported the full `database.sql` using a MySQL 8.0 server.

## Included ABL criteria

- 8 relations: Customer, Customer_Details, Branch, Account, Account_Holder, Bank_Transaction, Loan, Loan_Applicant.
- 1:1: Customer–Customer_Details.
- 1:N: Branch–Account and Account–Bank_Transaction.
- M:N: Customer–Account through Account_Holder; Customer–Loan through Loan_Applicant.
- 2 triggers: transaction validation and balance maintenance.
- 2 stored procedures: account opening and fund transfer.
- The accompanying project report contains eight multi-table SQL queries and normalization discussion up to 2NF.
