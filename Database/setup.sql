/* Run the entire file in SSMS (F5). SQL Server 2019+.
   Six models use Ozon product IDs. All market data is simulated.
   Re-running is safe: existing products and their history are preserved. */
USE [master];
GO
IF DB_ID(N'OzonTrackerDemo') IS NULL
    CREATE DATABASE [OzonTrackerDemo];
GO
USE [OzonTrackerDemo];
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.Products', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Products
    (
        Id uniqueidentifier NOT NULL CONSTRAINT PK_Products PRIMARY KEY DEFAULT NEWID(),
        OzonProductId bigint NOT NULL CONSTRAINT UQ_Products_OzonProductId UNIQUE,
        Name nvarchar(200) NOT NULL,
        Description nvarchar(1000) NOT NULL,
        ImageUrl nvarchar(1000) NULL,
        IsTracked bit NOT NULL DEFAULT 0,
        AddedAt datetimeoffset(7) NOT NULL DEFAULT SYSDATETIMEOFFSET(),
        CONSTRAINT CK_Products_OzonProductId CHECK (OzonProductId > 0)
    );
END;

IF OBJECT_ID(N'dbo.ProductSnapshots', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ProductSnapshots
    (
        Id bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ProductSnapshots PRIMARY KEY,
        ProductId uniqueidentifier NOT NULL,
        CapturedAt datetimeoffset(7) NOT NULL,
        Price decimal(18,2) NOT NULL,
        OzonCardPrice decimal(18,2) NOT NULL,
        Stocks int NOT NULL,
        SoldUnits int NOT NULL,
        Rating decimal(3,2) NOT NULL,
        ReviewCount int NOT NULL,
        CONSTRAINT FK_ProductSnapshots_Products FOREIGN KEY (ProductId) REFERENCES dbo.Products(Id),
        CONSTRAINT CK_ProductSnapshots_Price CHECK (Price > 0 AND OzonCardPrice >= 0 AND OzonCardPrice <= Price),
        CONSTRAINT CK_ProductSnapshots_Counters CHECK (Stocks >= 0 AND SoldUnits >= 0 AND ReviewCount >= 0),
        CONSTRAINT CK_ProductSnapshots_Rating CHECK (Rating BETWEEN 0 AND 5)
    );
    CREATE INDEX IX_ProductSnapshots_Product_Time
        ON dbo.ProductSnapshots(ProductId, CapturedAt DESC, Id DESC)
        INCLUDE (Price, OzonCardPrice, Stocks, SoldUnits, Rating, ReviewCount);
END;

DECLARE @Catalog TABLE
(
    OzonProductId bigint, Name nvarchar(200), Description nvarchar(1000),
    BasePrice decimal(18,2), InitialStock int, Number int
);
INSERT @Catalog VALUES
(100000001, N'Беспроводные наушники AirSound Pro', N'Демо · Электроника · Bluetooth 5.3, шумоподавление, 30 часов работы', 5990, 85, 1),
(100000002, N'Смартфон Nova X12 256 ГБ', N'Демо · Электроника · AMOLED 6.7, 8 ГБ RAM, аккумулятор 5000 мА·ч', 32990, 48, 2),
(100000003, N'Кофемашина Barista Home', N'Демо · Бытовая техника · 15 бар, капучинатор, резервуар 1.5 л', 18990, 36, 3),
(100000004, N'Робот-пылесос CleanBot S5', N'Демо · Бытовая техника · Влажная уборка, лидар, 120 минут работы', 24990, 60, 4),
(100000005, N'Кроссовки Urban Run', N'Демо · Спорт · Размер 42, амортизирующая подошва, сетчатый верх', 4590, 120, 5),
(100000006, N'Рюкзак CityPack 25 л', N'Демо · Аксессуары · Отделение для ноутбука 15.6, влагостойкая ткань', 2790, 30, 6),
(100000007, N'Монитор ViewMax 27 дюймов', N'Демо · Компьютеры · IPS, 2560×1440, 165 Гц', 21990, 44, 7),
(100000008, N'Клавиатура Mechanical K87', N'Демо · Компьютеры · Механические переключатели, RGB, USB-C', 6490, 95, 8),
(100000009, N'Фитнес-браслет Pulse Fit', N'Демо · Спорт · Пульс, шаги, сон, защита IP68', 3490, 130, 9),
(100000010, N'Настольная лампа LightDesk', N'Демо · Дом · Три температуры света, диммер, USB', 1990, 72, 10),
(100000011, N'Набор посуды Chef Set', N'Демо · Кухня · Нержавеющая сталь, 6 предметов, индукция', 7990, 40, 11),
(100000012, N'Портативная колонка BassGo', N'Демо · Электроника · 20 Вт, Bluetooth, влагозащита IPX7', 4290, 110, 12);

DECLARE @Inserted TABLE (Id uniqueidentifier, OzonProductId bigint);
DECLARE @Now datetimeoffset(7) = SYSDATETIMEOFFSET();
INSERT dbo.Products(OzonProductId, Name, Description, IsTracked, AddedAt)
OUTPUT inserted.Id, inserted.OzonProductId INTO @Inserted
SELECT c.OzonProductId, c.Name, c.Description, IIF(c.Number <= 6, 1, 0), DATEADD(day, -29, @Now)
FROM @Catalog c
WHERE NOT EXISTS (SELECT 1 FROM dbo.Products p WITH (UPDLOCK, HOLDLOCK) WHERE p.OzonProductId = c.OzonProductId);

;WITH Days AS
(
    SELECT 0 AS DayNumber
    UNION ALL SELECT DayNumber + 1 FROM Days WHERE DayNumber < 29
)
INSERT dbo.ProductSnapshots(ProductId, CapturedAt, Price, OzonCardPrice, Stocks, SoldUnits, Rating, ReviewCount)
SELECT i.Id, DATEADD(day, d.DayNumber - 29, @Now), price.Value, ROUND(price.Value * 0.94, 2),
       CASE WHEN c.Number = 6 AND d.DayNumber >= 27 THEN 0
            ELSE c.InitialStock + (d.DayNumber / 10) * 30 - (d.DayNumber % 10) * 3 END,
       100 * c.Number + d.DayNumber * (c.Number % 4 + 2),
       CAST(4.2 + (c.Number % 8) * 0.1 AS decimal(3,2)),
       20 * c.Number + d.DayNumber / 2
FROM @Inserted i
JOIN @Catalog c ON c.OzonProductId = i.OzonProductId
CROSS JOIN Days d
CROSS APPLY (SELECT CAST(ROUND(c.BasePrice *
    (1.0 + (c.Number % 3 - 1) * d.DayNumber * 0.003 + ((d.DayNumber + c.Number) % 7 - 3) * 0.012), 2)
    AS decimal(18,2)) AS Value) price;

COMMIT;

GO

-- Profile, demo subscriptions and chat (also available separately in profile.sql).
USE [OzonTrackerDemo];
GO
SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.UserProfiles', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.UserProfiles
    (
        Id tinyint NOT NULL CONSTRAINT PK_UserProfiles PRIMARY KEY,
        DisplayName nvarchar(60) NOT NULL,
        FullName nvarchar(200) NOT NULL DEFAULT N'',
        Phone nvarchar(25) NOT NULL DEFAULT N'',
        About nvarchar(1000) NOT NULL DEFAULT N'',
        Email nvarchar(254) NULL,
        Subscription nvarchar(5) NOT NULL DEFAULT N'Basic',
        AvatarData varbinary(max) NULL,
        AvatarContentType varchar(10) NULL,
        UpdatedAt datetimeoffset(7) NOT NULL DEFAULT SYSDATETIMEOFFSET(),
        CONSTRAINT CK_UserProfiles_SingleDemo CHECK (Id = 1),
        CONSTRAINT CK_UserProfiles_Subscription CHECK (Subscription IN (N'Basic', N'Plus', N'Pro')),
        CONSTRAINT CK_UserProfiles_Avatar CHECK (
            (AvatarData IS NULL AND AvatarContentType IS NULL) OR
            (AvatarData IS NOT NULL AND AvatarContentType IS NOT NULL
             AND AvatarContentType IN ('image/png', 'image/jpeg', 'image/webp')
             AND DATALENGTH(AvatarData) BETWEEN 1 AND 2097152))
    );
END;

IF NOT EXISTS (SELECT 1 FROM dbo.UserProfiles WITH (UPDLOCK, HOLDLOCK) WHERE Id = 1)
    INSERT dbo.UserProfiles(Id, DisplayName) VALUES (1, N'Пользователь');

IF OBJECT_ID(N'dbo.ChatMessages', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ChatMessages
    (
        Id bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ChatMessages PRIMARY KEY,
        ProfileId tinyint NOT NULL DEFAULT 1,
        Role varchar(9) NOT NULL,
        Text nvarchar(2000) NOT NULL,
        CreatedAt datetimeoffset(7) NOT NULL DEFAULT SYSDATETIMEOFFSET(),
        CONSTRAINT FK_ChatMessages_Profile FOREIGN KEY (ProfileId) REFERENCES dbo.UserProfiles(Id),
        CONSTRAINT CK_ChatMessages_Role CHECK (Role IN ('user', 'assistant'))
    );
END;

COMMIT;
GO

-- Registered accounts, isolated tracking and notifications.
USE [OzonTrackerDemo];
GO
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF OBJECT_ID(N'dbo.Accounts', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Accounts (
        Id int IDENTITY PRIMARY KEY,
        Email nvarchar(254) NOT NULL,
        NormalizedEmail nvarchar(254) NOT NULL UNIQUE,
        PasswordHash nvarchar(500) NOT NULL,
        CreatedAt datetimeoffset NOT NULL DEFAULT SYSDATETIMEOFFSET()
    );
    CREATE TABLE dbo.AccountProfiles (
        AccountId int PRIMARY KEY REFERENCES dbo.Accounts(Id),
        DisplayName nvarchar(60) NOT NULL,
        FullName nvarchar(200) NOT NULL DEFAULT N'',
        Phone nvarchar(25) NOT NULL DEFAULT N'',
        About nvarchar(1000) NOT NULL DEFAULT N'',
        Email nvarchar(254) NULL,
        Subscription nvarchar(5) NOT NULL DEFAULT N'Basic' CHECK (Subscription IN (N'Basic',N'Plus',N'Pro')),
        AvatarData varbinary(max) NULL,
        AvatarContentType varchar(10) NULL,
        RefreshMinutes int NOT NULL DEFAULT 60 CHECK (RefreshMinutes BETWEEN 5 AND 1440),
        UpdatedAt datetimeoffset(7) NOT NULL DEFAULT SYSDATETIMEOFFSET(),
        CHECK ((AvatarData IS NULL AND AvatarContentType IS NULL) OR
            (AvatarData IS NOT NULL AND AvatarContentType IS NOT NULL AND AvatarContentType IN ('image/png','image/jpeg','image/webp') AND DATALENGTH(AvatarData) BETWEEN 1 AND 2097152))
    );
    CREATE TABLE dbo.AccountProducts (
        AccountId int NOT NULL REFERENCES dbo.Accounts(Id),
        ProductId uniqueidentifier NOT NULL REFERENCES dbo.Products(Id),
        IsTracked bit NOT NULL DEFAULT 1,
        AddedAt datetimeoffset NOT NULL DEFAULT SYSDATETIMEOFFSET(),
        IsFavorite bit NOT NULL DEFAULT 0,
        TargetPrice decimal(18,2) NULL CHECK (TargetPrice > 0),
        TargetTriggered bit NOT NULL DEFAULT 0,
        PRIMARY KEY (AccountId,ProductId)
    );
    CREATE TABLE dbo.AccountSnapshots (
        Id bigint IDENTITY PRIMARY KEY,
        AccountId int NOT NULL,
        ProductId uniqueidentifier NOT NULL,
        CapturedAt datetimeoffset(7) NOT NULL,
        Price decimal(18,2) NOT NULL CHECK (Price > 0),
        OzonCardPrice decimal(18,2) NOT NULL,
        Stocks int NOT NULL CHECK (Stocks >= 0),
        SoldUnits int NOT NULL CHECK (SoldUnits >= 0),
        Rating decimal(3,2) NOT NULL CHECK (Rating BETWEEN 0 AND 5),
        ReviewCount int NOT NULL CHECK (ReviewCount >= 0),
        FOREIGN KEY (AccountId,ProductId) REFERENCES dbo.AccountProducts(AccountId,ProductId),
        CHECK (OzonCardPrice BETWEEN 0 AND Price)
    );
    CREATE INDEX IX_AccountSnapshots_Time ON dbo.AccountSnapshots(AccountId,ProductId,CapturedAt DESC,Id DESC)
        INCLUDE (Price,OzonCardPrice,Stocks,SoldUnits,Rating,ReviewCount);
    CREATE TABLE dbo.AccountChatMessages (
        Id bigint IDENTITY PRIMARY KEY,
        AccountId int NOT NULL REFERENCES dbo.Accounts(Id),
        Role varchar(9) NOT NULL CHECK (Role IN ('user','assistant')),
        Text nvarchar(2000) NOT NULL,
        CreatedAt datetimeoffset NOT NULL DEFAULT SYSDATETIMEOFFSET()
    );
    CREATE INDEX IX_AccountChat ON dbo.AccountChatMessages(AccountId,Id DESC);
    CREATE TABLE dbo.PriceNotifications (
        Id bigint IDENTITY PRIMARY KEY,
        AccountId int NOT NULL,
        ProductId uniqueidentifier NOT NULL,
        Price decimal(18,2) NOT NULL,
        TargetPrice decimal(18,2) NOT NULL,
        CreatedAt datetimeoffset NOT NULL DEFAULT SYSDATETIMEOFFSET(),
        ReadAt datetimeoffset NULL,
        FOREIGN KEY (AccountId,ProductId) REFERENCES dbo.AccountProducts(AccountId,ProductId)
    );
    CREATE INDEX IX_PriceNotifications_Account ON dbo.PriceNotifications(AccountId,Id DESC);
END;
-- Additive settings upgrade, including databases prepared by an earlier build.
IF COL_LENGTH(N'dbo.AccountProfiles', N'NotificationsEnabled') IS NULL
    ALTER TABLE dbo.AccountProfiles ADD NotificationsEnabled bit NOT NULL DEFAULT 1;
IF COL_LENGTH(N'dbo.AccountProfiles', N'CompactTable') IS NULL
    ALTER TABLE dbo.AccountProfiles ADD CompactTable bit NOT NULL DEFAULT 0;
COMMIT;
GO

-- Модели и артикулы взяты из карточек Ozon. Все числовые показатели смоделированы.
USE [OzonTrackerDemo];
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRANSACTION;

DECLARE @Now datetimeoffset(7) = SYSDATETIMEOFFSET();
DECLARE @Items TABLE (Sku bigint PRIMARY KEY, Title nvarchar(200), BasePrice int, N int);
INSERT @Items VALUES
(195665051, N'Игровая мышь Logitech G102 LIGHTSYNC', 2190, 1),
(20063208, N'Клавиатура Logitech K120', 1490, 2),
(1835265253, N'SSD Kingston NV3 1 ТБ', 6790, 3),
(895366703, N'Наушники Sony WH-CH520', 4990, 4),
(1587196706, N'USB-микрофон FIFINE K669B', 3190, 5),
(3136910020, N'Веб-камера Logitech C270 HD', 2490, 6);

-- Работаем только с новыми записями. Уже добавленные товары и личные настройки сохраняются.
DECLARE @New TABLE (ProductId uniqueidentifier PRIMARY KEY, Sku bigint);
INSERT dbo.Products(OzonProductId,Name,Description,IsTracked,AddedAt)
OUTPUT inserted.Id,inserted.OzonProductId INTO @New
SELECT i.Sku,i.Title,CONCAT(N'Демо · Цены, продажи, остатки и отзывы смоделированы. https://www.ozon.ru/product/',i.Sku,N'/'),
       1,DATEADD(day,-60,@Now)
FROM @Items i
WHERE NOT EXISTS (SELECT 1 FROM dbo.Products WITH (UPDLOCK,HOLDLOCK) WHERE OzonProductId=i.Sku);

-- 30 дней + предыдущие 30 дней + точка отсчёта для продаж.
;WITH Days AS (
    SELECT 0 AS D
    UNION ALL SELECT D+1 FROM Days WHERE D<60
)
INSERT dbo.ProductSnapshots(ProductId,CapturedAt,Price,OzonCardPrice,Stocks,SoldUnits,Rating,ReviewCount)
SELECT p.ProductId,DATEADD(day,d.D-60,@Now),v.Price,ROUND(v.Price*0.94,2),
       120 + 5*i.N - (v.Sold % 100),v.Sold,
       4.50 + 0.05*((d.D/3+i.N)%8), 75*i.N + v.Sold/6
FROM @New p
JOIN @Items i ON i.Sku=p.Sku
CROSS JOIN Days d
CROSS APPLY (SELECT
    ROUND(i.BasePrice * (1.0 + ((d.D*3+i.N)%11-5)*0.009
        - CASE WHEN (d.D+i.N*2)%17 BETWEEN 0 AND 3 THEN 0.14 ELSE 0 END),0) AS Price,
    150*i.N + d.D*(3+i.N) + ((d.D+i.N)/4)*5 + ((d.D+2*i.N)/7)*9 AS Sold
) v;

INSERT dbo.AccountProducts(AccountId,ProductId,AddedAt)
SELECT a.Id,p.ProductId,@Now FROM dbo.Accounts a CROSS JOIN @New p;

INSERT dbo.AccountSnapshots(AccountId,ProductId,CapturedAt,Price,OzonCardPrice,Stocks,SoldUnits,Rating,ReviewCount)
SELECT a.AccountId,s.ProductId,s.CapturedAt,s.Price,s.OzonCardPrice,s.Stocks,s.SoldUnits,s.Rating,s.ReviewCount
FROM @New p
JOIN dbo.AccountProducts a ON a.ProductId=p.ProductId
JOIN dbo.ProductSnapshots s ON s.ProductId=p.ProductId;

IF (SELECT COUNT(*) FROM dbo.ProductSnapshots s JOIN @New p ON p.ProductId=s.ProductId)
   <> 61*(SELECT COUNT(*) FROM @New)
    THROW 51001, N'Не удалось создать историю товаров.', 1;
COMMIT;

SELECT p.Name, COUNT(s.Id) AS Snapshots, MIN(s.CapturedAt) AS FirstPoint, MAX(s.CapturedAt) AS LastPoint
FROM dbo.Products p JOIN @Items i ON i.Sku=p.OzonProductId
LEFT JOIN dbo.ProductSnapshots s ON s.ProductId=p.Id
GROUP BY p.Id,p.Name;
GO
