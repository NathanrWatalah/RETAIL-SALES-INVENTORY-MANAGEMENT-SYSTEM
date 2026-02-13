/*
   RETAIL SALES & INVENTORY MANAGEMENT SYSTEM
   SQL Server - Complete Portfolio Project
    */

-- 
-- 1. CREATE DATABASE
-- 

IF DB_ID('RetailDB') IS NOT NULL
    DROP DATABASE RetailDB;
GO

CREATE DATABASE RetailDB;
GO

USE RetailDB;
GO

-- =========================================================
-- 2. TABLES (3NF DESIGN)
-- =========================================================

CREATE TABLE Category (
    CategoryID INT IDENTITY PRIMARY KEY,
    CategoryName NVARCHAR(100) NOT NULL UNIQUE,
    CreatedAt DATETIME2 DEFAULT SYSDATETIME()
);

CREATE TABLE Supplier (
    SupplierID INT IDENTITY PRIMARY KEY,
    SupplierName NVARCHAR(150) NOT NULL,
    Email NVARCHAR(150),
    Phone NVARCHAR(20),
    CreatedAt DATETIME2 DEFAULT SYSDATETIME()
);

CREATE TABLE Product (
    ProductID INT IDENTITY PRIMARY KEY,
    ProductName NVARCHAR(150) NOT NULL,
    CategoryID INT NOT NULL,
    SupplierID INT NOT NULL,
    Price DECIMAL(10,2) NOT NULL CHECK (Price > 0),
    CreatedAt DATETIME2 DEFAULT SYSDATETIME(),
    CONSTRAINT FK_Product_Category FOREIGN KEY (CategoryID)
        REFERENCES Category(CategoryID),
    CONSTRAINT FK_Product_Supplier FOREIGN KEY (SupplierID)
        REFERENCES Supplier(SupplierID)
);

CREATE TABLE Customer (
    CustomerID INT IDENTITY PRIMARY KEY,
    FirstName NVARCHAR(100) NOT NULL,
    LastName NVARCHAR(100) NOT NULL,
    Email NVARCHAR(150) UNIQUE,
    Phone NVARCHAR(20),
    CreatedAt DATETIME2 DEFAULT SYSDATETIME()
);

CREATE TABLE Orders (
    OrderID INT IDENTITY PRIMARY KEY,
    CustomerID INT NOT NULL,
    OrderDate DATETIME2 DEFAULT SYSDATETIME(),
    OrderStatus NVARCHAR(50) DEFAULT 'Pending',
    CONSTRAINT FK_Order_Customer FOREIGN KEY (CustomerID)
        REFERENCES Customer(CustomerID)
);

CREATE TABLE OrderItem (
    OrderItemID INT IDENTITY PRIMARY KEY,
    OrderID INT NOT NULL,
    ProductID INT NOT NULL,
    Quantity INT NOT NULL CHECK (Quantity > 0),
    UnitPrice DECIMAL(10,2) NOT NULL,
    CONSTRAINT FK_OrderItem_Order FOREIGN KEY (OrderID)
        REFERENCES Orders(OrderID),
    CONSTRAINT FK_OrderItem_Product FOREIGN KEY (ProductID)
        REFERENCES Product(ProductID)
);

CREATE TABLE Payment (
    PaymentID INT IDENTITY PRIMARY KEY,
    OrderID INT NOT NULL,
    PaymentDate DATETIME2 DEFAULT SYSDATETIME(),
    Amount DECIMAL(12,2) NOT NULL CHECK (Amount > 0),
    PaymentMethod NVARCHAR(50),
    CONSTRAINT FK_Payment_Order FOREIGN KEY (OrderID)
        REFERENCES Orders(OrderID)
);

CREATE TABLE Inventory (
    ProductID INT PRIMARY KEY,
    QuantityInStock INT NOT NULL CHECK (QuantityInStock >= 0),
    LastUpdated DATETIME2 DEFAULT SYSDATETIME(),
    CONSTRAINT FK_Inventory_Product FOREIGN KEY (ProductID)
        REFERENCES Product(ProductID)
);

-- =========================================================
-- 3. INDEXES (PERFORMANCE)
-- =========================================================

CREATE INDEX IX_Product_CategoryID ON Product(CategoryID);
CREATE INDEX IX_Product_SupplierID ON Product(SupplierID);
CREATE INDEX IX_Order_CustomerID ON Orders(CustomerID);
CREATE INDEX IX_OrderItem_ProductID ON OrderItem(ProductID);
CREATE INDEX IX_Payment_OrderID ON Payment(OrderID);

-- =========================================================
-- 4. SAMPLE DATA
-- =========================================================

INSERT INTO Category (CategoryName)
VALUES ('Electronics'), ('Clothing'), ('Books');

INSERT INTO Supplier (SupplierName, Email, Phone)
VALUES
('Tech Supplier', 'tech@email.com', '111222333'),
('Fashion Supplier', 'fashion@email.com', '444555666'),
('Book Supplier', 'book@email.com', '777888999');

INSERT INTO Product (ProductName, CategoryID, SupplierID, Price)
VALUES
('Laptop', 1, 1, 1200),
('Smartphone', 1, 1, 800),
('T-Shirt', 2, 2, 25),
('SQL Book', 3, 3, 50);

INSERT INTO Inventory (ProductID, QuantityInStock)
VALUES (1,50),(2,100),(3,200),(4,75);

INSERT INTO Customer (FirstName, LastName, Email, Phone)
VALUES
('John','Doe','john@email.com','123123123'),
('Alice','Smith','alice@email.com','456456456');

INSERT INTO Orders (CustomerID) VALUES (1),(2);

INSERT INTO OrderItem (OrderID, ProductID, Quantity, UnitPrice)
VALUES
(1,1,1,1200),
(1,3,2,25),
(2,2,1,800);

INSERT INTO Payment (OrderID, Amount, PaymentMethod)
VALUES
(1,1250,'Credit Card'),
(2,800,'Debit Card');

-- =========================================================
-- 5. STORED PROCEDURES
-- =========================================================

GO
CREATE PROCEDURE CreateOrder
    @CustomerID INT
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO Orders (CustomerID)
    VALUES (@CustomerID);

    SELECT SCOPE_IDENTITY() AS NewOrderID;
END;
GO

CREATE PROCEDURE AddOrderItem
    @OrderID INT,
    @ProductID INT,
    @Quantity INT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRAN;

    DECLARE @Price DECIMAL(10,2);

    SELECT @Price = Price FROM Product WHERE ProductID = @ProductID;

    IF (SELECT QuantityInStock FROM Inventory WHERE ProductID = @ProductID) < @Quantity
    BEGIN
        RAISERROR('Not enough stock',16,1);
        ROLLBACK TRAN;
        RETURN;
    END

    INSERT INTO OrderItem (OrderID, ProductID, Quantity, UnitPrice)
    VALUES (@OrderID, @ProductID, @Quantity, @Price);

    UPDATE Inventory
    SET QuantityInStock = QuantityInStock - @Quantity,
        LastUpdated = SYSDATETIME()
    WHERE ProductID = @ProductID;

    COMMIT TRAN;
END;
GO

-- =========================================================
-- 6. TRIGGER (AUTO UPDATE STOCK CHECK)
-- =========================================================

GO
CREATE TRIGGER trg_PreventNegativeStock
ON Inventory
AFTER UPDATE
AS
BEGIN
    IF EXISTS (SELECT 1 FROM inserted WHERE QuantityInStock < 0)
    BEGIN
        RAISERROR('Stock cannot be negative.',16,1);
        ROLLBACK TRANSACTION;
    END
END;
GO

-- =========================================================
-- 7. VIEWS (REPORTING)
-- =========================================================

CREATE VIEW vw_MonthlySales AS
SELECT 
    FORMAT(o.OrderDate,'yyyy-MM') AS SalesMonth,
    SUM(oi.Quantity * oi.UnitPrice) AS TotalRevenue
FROM Orders o
JOIN OrderItem oi ON o.OrderID = oi.OrderID
GROUP BY FORMAT(o.OrderDate,'yyyy-MM');

CREATE VIEW vw_TopProducts AS
SELECT
    p.ProductName,
    SUM(oi.Quantity) AS TotalSold
FROM OrderItem oi
JOIN Product p ON oi.ProductID = p.ProductID
GROUP BY p.ProductName;

-- =========================================================
-- 8. ADVANCED ANALYTICS
-- =========================================================

-- Top 3 Customers by Spending
SELECT TOP 3
    c.FirstName,
    c.LastName,
    SUM(oi.Quantity * oi.UnitPrice) AS TotalSpent
FROM Customer c
JOIN Orders o ON c.CustomerID = o.CustomerID
JOIN OrderItem oi ON o.OrderID = oi.OrderID
GROUP BY c.FirstName, c.LastName
ORDER BY TotalSpent DESC;

-- Running Revenue Total
SELECT 
    o.OrderDate,
    SUM(oi.Quantity * oi.UnitPrice) AS DailyRevenue,
    SUM(SUM(oi.Quantity * oi.UnitPrice))
        OVER (ORDER BY o.OrderDate) AS RunningTotal
FROM Orders o
JOIN OrderItem oi ON o.OrderID = oi.OrderID
GROUP BY o.OrderDate
ORDER BY o.OrderDate;

-- Low Stock Alert
SELECT p.ProductName, i.QuantityInStock
FROM Inventory i
JOIN Product p ON i.ProductID = p.ProductID
WHERE i.QuantityInStock < 20;

PRINT 'RetailDB Setup Completed Successfully!';
