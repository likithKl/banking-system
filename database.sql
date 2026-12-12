CREATE DATABASE IF NOT EXISTS bankease;
USE bankease;

DROP TABLE IF EXISTS Loan_Applicant;
DROP TABLE IF EXISTS Bank_Transaction;
DROP TABLE IF EXISTS Account_Holder;
DROP TABLE IF EXISTS Loan;
DROP TABLE IF EXISTS Account;
DROP TABLE IF EXISTS Customer_Details;
DROP TABLE IF EXISTS Branch;
DROP TABLE IF EXISTS Customer;

CREATE TABLE Customer (
  CustomerID INT AUTO_INCREMENT PRIMARY KEY,
  FullName VARCHAR(100) NOT NULL,
  Email VARCHAR(120) NOT NULL UNIQUE,
  Phone VARCHAR(15) NOT NULL UNIQUE,
  DateOfBirth DATE,
  Address VARCHAR(255)
) ENGINE=InnoDB;

CREATE TABLE Customer_Details (
  CustomerID INT PRIMARY KEY,
  AadhaarLast4 CHAR(4),
  Occupation VARCHAR(60),
  NomineeName VARCHAR(100),
  CONSTRAINT fk_details_customer FOREIGN KEY (CustomerID)
    REFERENCES Customer(CustomerID) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE Branch (
  BranchID INT AUTO_INCREMENT PRIMARY KEY,
  BranchName VARCHAR(100) NOT NULL,
  IFSC VARCHAR(15) NOT NULL UNIQUE,
  City VARCHAR(60) NOT NULL,
  Address VARCHAR(255)
) ENGINE=InnoDB;

CREATE TABLE Account (
  AccountID INT AUTO_INCREMENT PRIMARY KEY,
  BranchID INT NOT NULL,
  AccountNumber VARCHAR(20) NOT NULL UNIQUE,
  AccountType ENUM('SAVINGS','CURRENT') NOT NULL,
  Balance DECIMAL(12,2) NOT NULL DEFAULT 0.00,
  OpenDate DATE NOT NULL,
  Status ENUM('ACTIVE','CLOSED') NOT NULL DEFAULT 'ACTIVE',
  CONSTRAINT chk_account_balance CHECK (Balance >= 0),
  CONSTRAINT fk_account_branch FOREIGN KEY (BranchID) REFERENCES Branch(BranchID)
) ENGINE=InnoDB;

CREATE TABLE Account_Holder (
  CustomerID INT NOT NULL,
  AccountID INT NOT NULL,
  HolderSince DATE NOT NULL,
  HolderRole ENUM('PRIMARY','JOINT') NOT NULL DEFAULT 'PRIMARY',
  PRIMARY KEY (CustomerID, AccountID),
  FOREIGN KEY (CustomerID) REFERENCES Customer(CustomerID),
  FOREIGN KEY (AccountID) REFERENCES Account(AccountID)
) ENGINE=InnoDB;

CREATE TABLE Bank_Transaction (
  TransactionID BIGINT AUTO_INCREMENT PRIMARY KEY,
  AccountID INT NOT NULL,
  TransactionType ENUM('DEPOSIT','WITHDRAWAL','TRANSFER_IN','TRANSFER_OUT') NOT NULL,
  Amount DECIMAL(12,2) NOT NULL,
  TransactionDate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  Description VARCHAR(255),
  CONSTRAINT chk_transaction_amount CHECK (Amount > 0),
  FOREIGN KEY (AccountID) REFERENCES Account(AccountID)
) ENGINE=InnoDB;

CREATE TABLE Loan (
  LoanID INT AUTO_INCREMENT PRIMARY KEY,
  BranchID INT NOT NULL,
  LoanType ENUM('HOME','EDUCATION','PERSONAL','VEHICLE') NOT NULL,
  PrincipalAmount DECIMAL(12,2) NOT NULL,
  InterestRate DECIMAL(5,2) NOT NULL,
  StartDate DATE NOT NULL,
  LoanStatus ENUM('ACTIVE','CLOSED','PENDING') NOT NULL DEFAULT 'PENDING',
  CONSTRAINT chk_loan_amount CHECK (PrincipalAmount > 0),
  FOREIGN KEY (BranchID) REFERENCES Branch(BranchID)
) ENGINE=InnoDB;

CREATE TABLE Loan_Applicant (
  CustomerID INT NOT NULL,
  LoanID INT NOT NULL,
  ApplicantRole ENUM('PRIMARY','CO_APPLICANT') NOT NULL,
  PRIMARY KEY (CustomerID, LoanID),
  FOREIGN KEY (CustomerID) REFERENCES Customer(CustomerID),
  FOREIGN KEY (LoanID) REFERENCES Loan(LoanID)
) ENGINE=InnoDB;

DELIMITER //

CREATE TRIGGER trg_validate_transaction
BEFORE INSERT ON Bank_Transaction
FOR EACH ROW
BEGIN
  DECLARE current_balance DECIMAL(12,2);
  IF NEW.Amount <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Transaction amount must be positive';
  END IF;
  SELECT Balance INTO current_balance
  FROM Account WHERE AccountID = NEW.AccountID FOR UPDATE;
  IF NEW.TransactionType IN ('WITHDRAWAL','TRANSFER_OUT')
     AND current_balance < NEW.Amount THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Insufficient account balance';
  END IF;
END//

CREATE TRIGGER trg_update_balance
AFTER INSERT ON Bank_Transaction
FOR EACH ROW
BEGIN
  IF NEW.TransactionType IN ('DEPOSIT','TRANSFER_IN') THEN
    UPDATE Account SET Balance = Balance + NEW.Amount WHERE AccountID = NEW.AccountID;
  ELSE
    UPDATE Account SET Balance = Balance - NEW.Amount WHERE AccountID = NEW.AccountID;
  END IF;
END//

CREATE PROCEDURE sp_open_account(
  IN p_customer_id INT,
  IN p_branch_id INT,
  IN p_account_number VARCHAR(20),
  IN p_account_type VARCHAR(10),
  IN p_opening_balance DECIMAL(12,2)
)
BEGIN
  DECLARE new_account_id INT;
  IF p_opening_balance < 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Opening balance cannot be negative';
  END IF;
  INSERT INTO Account(BranchID,AccountNumber,AccountType,Balance,OpenDate)
  VALUES(p_branch_id,p_account_number,p_account_type,p_opening_balance,CURDATE());
  SET new_account_id = LAST_INSERT_ID();
  INSERT INTO Account_Holder(CustomerID,AccountID,HolderSince,HolderRole)
  VALUES(p_customer_id,new_account_id,CURDATE(),'PRIMARY');
  SELECT new_account_id AS NewAccountID;
END//

CREATE PROCEDURE sp_transfer_funds(
  IN p_from_account INT,
  IN p_to_account INT,
  IN p_amount DECIMAL(12,2)
)
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;
  IF p_from_account = p_to_account OR p_amount <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Use two different accounts and a positive amount';
  END IF;
  START TRANSACTION;
  INSERT INTO Bank_Transaction(AccountID,TransactionType,Amount,Description)
  VALUES(p_from_account,'TRANSFER_OUT',p_amount,'BankEase demo transfer');
  INSERT INTO Bank_Transaction(AccountID,TransactionType,Amount,Description)
  VALUES(p_to_account,'TRANSFER_IN',p_amount,'BankEase demo transfer');
  COMMIT;
END//

DELIMITER ;

INSERT INTO Customer(FullName,Email,Phone,DateOfBirth,Address) VALUES
('Aarav Rao','aarav@example.com','9000000001','2003-04-12','Tumakuru'),
('Diya Shetty','diya@example.com','9000000002','2002-08-21','Bengaluru'),
('Kabir Nair','kabir@example.com','9000000003','2003-01-15','Tumakuru');

INSERT INTO Customer_Details VALUES
(1,'1234','Student','Meera Rao'),
(2,'5678','Engineer','Anil Shetty'),
(3,'9012','Student','Ravi Nair');

INSERT INTO Branch(BranchName,IFSC,City,Address) VALUES
('SIT Main Branch','BKES0001001','Tumakuru','SIT Road'),
('Bengaluru Central','BKES0001002','Bengaluru','MG Road');

INSERT INTO Account(BranchID,AccountNumber,AccountType,Balance,OpenDate) VALUES
(1,'BE100001','SAVINGS',5000.00,'2026-01-10'),
(1,'BE100002','CURRENT',12000.00,'2026-02-05'),
(2,'BE100003','SAVINGS',8000.00,'2026-03-01');

INSERT INTO Account_Holder VALUES
(1,1,'2026-01-10','PRIMARY'),
(2,1,'2026-01-10','JOINT'),
(2,2,'2026-02-05','PRIMARY'),
(3,3,'2026-03-01','PRIMARY');

INSERT INTO Loan(BranchID,LoanType,PrincipalAmount,InterestRate,StartDate,LoanStatus) VALUES
(1,'EDUCATION',150000.00,8.50,'2026-04-01','ACTIVE'),
(2,'VEHICLE',300000.00,9.25,'2026-05-10','PENDING');

INSERT INTO Loan_Applicant VALUES
(1,1,'PRIMARY'),(2,1,'CO_APPLICANT'),(3,2,'PRIMARY');
