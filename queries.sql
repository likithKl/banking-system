USE bankease;

-- 1. Customer account details (3 relations)
SELECT c.CustomerID,c.FullName,a.AccountNumber,a.AccountType,a.Balance
FROM Customer c
JOIN Account_Holder ah ON ah.CustomerID=c.CustomerID
JOIN Account a ON a.AccountID=ah.AccountID
ORDER BY c.CustomerID;

-- 2. Total balance per customer (3 relations)
SELECT c.CustomerID,c.FullName,SUM(a.Balance) AS TotalBalance
FROM Customer c
JOIN Account_Holder ah ON ah.CustomerID=c.CustomerID
JOIN Account a ON a.AccountID=ah.AccountID
GROUP BY c.CustomerID,c.FullName
ORDER BY TotalBalance DESC;

-- 3. Credit/debit totals per account (2 relations)
SELECT a.AccountNumber,
 SUM(CASE WHEN t.TransactionType IN ('DEPOSIT','TRANSFER_IN') THEN t.Amount ELSE 0 END) AS TotalCredits,
 SUM(CASE WHEN t.TransactionType IN ('WITHDRAWAL','TRANSFER_OUT') THEN t.Amount ELSE 0 END) AS TotalDebits
FROM Account a LEFT JOIN Bank_Transaction t ON t.AccountID=a.AccountID
GROUP BY a.AccountID,a.AccountNumber;

-- 4. Customers with active loans (3 relations)
SELECT c.FullName,l.LoanType,l.PrincipalAmount,l.InterestRate
FROM Customer c JOIN Loan_Applicant la ON la.CustomerID=c.CustomerID
JOIN Loan l ON l.LoanID=la.LoanID WHERE l.LoanStatus='ACTIVE';

-- 5. Branch-wise account count and balance (2 relations)
SELECT b.BranchName,COUNT(a.AccountID) AS NumberOfAccounts,
 COALESCE(SUM(a.Balance),0) AS TotalAccountBalance
FROM Branch b LEFT JOIN Account a ON a.BranchID=b.BranchID
GROUP BY b.BranchID,b.BranchName;

-- 6. Accounts above average balance (3 relations + subquery)
SELECT DISTINCT c.CustomerID,c.FullName,a.AccountNumber,a.Balance
FROM Customer c JOIN Account_Holder ah ON ah.CustomerID=c.CustomerID
JOIN Account a ON a.AccountID=ah.AccountID
WHERE a.Balance>(SELECT AVG(Balance) FROM Account);

-- 7. Customers with more than one account (2 relations + HAVING)
SELECT c.CustomerID,c.FullName,COUNT(ah.AccountID) AS AccountCount
FROM Customer c JOIN Account_Holder ah ON ah.CustomerID=c.CustomerID
GROUP BY c.CustomerID,c.FullName HAVING COUNT(ah.AccountID)>1;

-- 8. Transactions in the last 30 days (2 relations)
SELECT a.AccountNumber,t.TransactionType,t.Amount,t.TransactionDate
FROM Account a JOIN Bank_Transaction t ON t.AccountID=a.AccountID
WHERE t.TransactionDate>=CURRENT_DATE-INTERVAL 30 DAY
ORDER BY t.TransactionDate DESC;
