import os
from decimal import Decimal, InvalidOperation
from flask import Flask, render_template, request, redirect, url_for, flash, jsonify
import mysql.connector
from mysql.connector import Error

app = Flask(__name__)
app.secret_key = os.getenv("FLASK_SECRET", "change-this-demo-secret")

DB_CONFIG = {
    "host": os.getenv("DB_HOST", "localhost"),
    "port": int(os.getenv("DB_PORT", "3306")),
    "user": os.getenv("DB_USER", "root"),
    "password": os.getenv("DB_PASSWORD", ""),
    "database": os.getenv("DB_NAME", "bankease"),
}

def get_db():
    return mysql.connector.connect(**DB_CONFIG)

def fetch_all(sql, params=()):
    conn = get_db()
    cur = conn.cursor(dictionary=True)
    try:
        cur.execute(sql, params)
        return cur.fetchall()
    finally:
        cur.close()
        conn.close()

def fetch_one(sql, params=()):
    rows = fetch_all(sql, params)
    return rows[0] if rows else None

def run_sql(sql, params=()):
    conn = get_db()
    cur = conn.cursor()
    try:
        cur.execute(sql, params)
        conn.commit()
        return cur.lastrowid
    except Exception:
        conn.rollback()
        raise
    finally:
        cur.close()
        conn.close()

def money(value):
    try:
        amount = Decimal(str(value))
        if amount <= 0:
            raise ValueError("Amount must be greater than zero.")
        return amount
    except (InvalidOperation, TypeError):
        raise ValueError("Enter a valid amount.")

@app.route("/")
def dashboard():
    stats = fetch_one("""
        SELECT
          (SELECT COUNT(*) FROM Customer) AS customers,
          (SELECT COUNT(*) FROM Account WHERE Status='ACTIVE') AS active_accounts,
          (SELECT COALESCE(SUM(Balance),0) FROM Account WHERE Status='ACTIVE') AS total_balance,
          (SELECT COUNT(*) FROM Bank_Transaction) AS transactions,
          (SELECT COUNT(*) FROM Loan) AS loans
    """)
    recent = fetch_all("""
        SELECT t.TransactionID, t.TransactionType, t.Amount, t.TransactionDate,
               a.AccountNumber, c.FullName
        FROM Bank_Transaction t
        JOIN Account a ON a.AccountID=t.AccountID
        LEFT JOIN Account_Holder ah ON ah.AccountID=a.AccountID AND ah.HolderRole='PRIMARY'
        LEFT JOIN Customer c ON c.CustomerID=ah.CustomerID
        ORDER BY t.TransactionDate DESC LIMIT 8
    """)
    return render_template("dashboard.html", stats=stats, recent=recent)

@app.route("/customers", methods=["GET", "POST"])
def customers():
    if request.method == "POST":
        try:
            conn = get_db()
            cur = conn.cursor()
            cur.execute("""INSERT INTO Customer(FullName,Email,Phone,DateOfBirth,Address)
                           VALUES(%s,%s,%s,%s,%s)""",
                        (request.form["name"].strip(), request.form["email"].strip(),
                         request.form["phone"].strip(), request.form.get("dob") or None,
                         request.form.get("address","").strip()))
            customer_id = cur.lastrowid
            cur.execute("""INSERT INTO Customer_Details(CustomerID,AadhaarLast4,Occupation,NomineeName)
                           VALUES(%s,%s,%s,%s)""",
                        (customer_id, request.form.get("last4") or None,
                         request.form.get("occupation") or None,
                         request.form.get("nominee") or None))
            conn.commit()
            flash("Customer registered successfully.", "success")
        except Exception as e:
            if 'conn' in locals(): conn.rollback()
            flash(f"Could not register customer: {e}", "error")
        finally:
            if 'cur' in locals(): cur.close()
            if 'conn' in locals(): conn.close()
        return redirect(url_for("customers"))
    rows = fetch_all("""SELECT c.*, d.Occupation, d.NomineeName
                        FROM Customer c LEFT JOIN Customer_Details d ON d.CustomerID=c.CustomerID
                        ORDER BY c.CustomerID DESC""")
    return render_template("customers.html", customers=rows)

@app.route("/accounts", methods=["GET", "POST"])
def accounts():
    if request.method == "POST":
        try:
            opening = money(request.form["opening_balance"]) if request.form.get("opening_balance") else Decimal("0.00")
            conn = get_db()
            cur = conn.cursor(buffered=True)
            cur.callproc("sp_open_account", (
                int(request.form["customer_id"]), int(request.form["branch_id"]),
                request.form["account_number"].strip(), request.form["account_type"],
                opening
            ))
            for result in cur.stored_results():
                result.fetchall()
            conn.commit()
            flash("Account opened and primary holder linked.", "success")
        except Exception as e:
            if 'conn' in locals(): conn.rollback()
            flash(f"Could not open account: {e}", "error")
        finally:
            if 'cur' in locals(): cur.close()
            if 'conn' in locals(): conn.close()
        return redirect(url_for("accounts"))
    rows = fetch_all("""SELECT a.AccountID,a.AccountNumber,a.AccountType,a.Balance,a.OpenDate,a.Status,
                               b.BranchName,GROUP_CONCAT(c.FullName SEPARATOR ', ') AS Holders
                        FROM Account a JOIN Branch b ON b.BranchID=a.BranchID
                        LEFT JOIN Account_Holder ah ON ah.AccountID=a.AccountID
                        LEFT JOIN Customer c ON c.CustomerID=ah.CustomerID
                        GROUP BY a.AccountID ORDER BY a.AccountID DESC""")
    people = fetch_all("SELECT CustomerID,FullName FROM Customer ORDER BY FullName")
    branches = fetch_all("SELECT BranchID,BranchName FROM Branch ORDER BY BranchName")
    return render_template("accounts.html", accounts=rows, customers=people, branches=branches)

@app.route("/transactions", methods=["GET", "POST"])
def transactions():
    if request.method == "POST":
        kind = request.form["kind"]
        try:
            amount = money(request.form["amount"])
            account_id = int(request.form["account_id"])
            if kind == "TRANSFER":
                target = int(request.form["to_account_id"])
                conn = get_db()
                cur = conn.cursor(buffered=True)
                cur.callproc("sp_transfer_funds", (account_id, target, amount))
                for result in cur.stored_results():
                    result.fetchall()
                conn.commit()
                flash("Transfer completed successfully.", "success")
                cur.close(); conn.close()
            else:
                if kind not in ("DEPOSIT", "WITHDRAWAL"):
                    raise ValueError("Choose a valid transaction type.")
                run_sql("""INSERT INTO Bank_Transaction(AccountID,TransactionType,Amount,Description)
                           VALUES(%s,%s,%s,%s)""",
                        (account_id, kind, amount, request.form.get("description","Demo transaction")))
                flash(f"{kind.title()} recorded successfully.", "success")
        except Exception as e:
            if 'conn' in locals():
                try: conn.rollback()
                except Exception: pass
            flash(f"Transaction failed: {e}", "error")
        return redirect(url_for("transactions"))
    accounts = fetch_all("SELECT AccountID,AccountNumber,Balance FROM Account WHERE Status='ACTIVE' ORDER BY AccountNumber")
    rows = fetch_all("""SELECT t.*,a.AccountNumber FROM Bank_Transaction t
                        JOIN Account a ON a.AccountID=t.AccountID
                        ORDER BY t.TransactionDate DESC LIMIT 100""")
    return render_template("transactions.html", accounts=accounts, transactions=rows)

@app.route("/loans", methods=["GET", "POST"])
def loans():
    if request.method == "POST":
        try:
            conn = get_db(); cur = conn.cursor()
            cur.execute("""INSERT INTO Loan(BranchID,LoanType,PrincipalAmount,InterestRate,StartDate,LoanStatus)
                           VALUES(%s,%s,%s,%s,%s,'PENDING')""",
                        (int(request.form["branch_id"]), request.form["loan_type"],
                         money(request.form["principal"]), Decimal(request.form["interest"]),
                         request.form["start_date"]))
            loan_id = cur.lastrowid
            cur.execute("""INSERT INTO Loan_Applicant(CustomerID,LoanID,ApplicantRole)
                           VALUES(%s,%s,'PRIMARY')""", (int(request.form["customer_id"]), loan_id))
            conn.commit()
            flash("Loan application created.", "success")
        except Exception as e:
            if 'conn' in locals(): conn.rollback()
            flash(f"Could not create loan: {e}", "error")
        finally:
            if 'cur' in locals(): cur.close()
            if 'conn' in locals(): conn.close()
        return redirect(url_for("loans"))
    rows = fetch_all("""SELECT l.*,b.BranchName,GROUP_CONCAT(c.FullName SEPARATOR ', ') AS Applicants
                        FROM Loan l JOIN Branch b ON b.BranchID=l.BranchID
                        LEFT JOIN Loan_Applicant la ON la.LoanID=l.LoanID
                        LEFT JOIN Customer c ON c.CustomerID=la.CustomerID
                        GROUP BY l.LoanID ORDER BY l.LoanID DESC""")
    people = fetch_all("SELECT CustomerID,FullName FROM Customer ORDER BY FullName")
    branches = fetch_all("SELECT BranchID,BranchName FROM Branch ORDER BY BranchName")
    return render_template("loans.html", loans=rows, customers=people, branches=branches)

@app.route("/reports")
def reports():
    branch_summary = fetch_all("""SELECT b.BranchName, COUNT(a.AccountID) AS AccountCount,
                                  COALESCE(SUM(a.Balance),0) AS TotalBalance
                                  FROM Branch b LEFT JOIN Account a ON a.BranchID=b.BranchID
                                  GROUP BY b.BranchID,b.BranchName""")
    customer_balances = fetch_all("""SELECT c.FullName, COUNT(DISTINCT a.AccountID) AS AccountCount,
                                     COALESCE(SUM(a.Balance),0) AS TotalBalance
                                     FROM Customer c
                                     LEFT JOIN Account_Holder ah ON ah.CustomerID=c.CustomerID
                                     LEFT JOIN Account a ON a.AccountID=ah.AccountID
                                     GROUP BY c.CustomerID,c.FullName ORDER BY TotalBalance DESC""")
    return render_template("reports.html", branches=branch_summary, customers=customer_balances)

@app.errorhandler(Error)
def handle_db_error(error):
    return render_template("error.html", message=str(error)), 500

if __name__ == "__main__":
    app.run(debug=True)
