-- Script tạo database SQL Server cho ứng dụng Quản lý bò Royal Cow Farm
-- Mở trong SQL Server Management Studio hoặc dùng sqlcmd.

IF DB_ID(N'royal_cow_farm') IS NULL
BEGIN
    CREATE DATABASE royal_cow_farm;
END
GO

USE royal_cow_farm;
GO

IF OBJECT_ID(N'dbo.users', N'U') IS NOT NULL DROP TABLE dbo.users;
IF OBJECT_ID(N'dbo.orders', N'U') IS NOT NULL DROP TABLE dbo.orders;
IF OBJECT_ID(N'dbo.partners', N'U') IS NOT NULL DROP TABLE dbo.partners;
IF OBJECT_ID(N'dbo.vaccine_schedules', N'U') IS NOT NULL DROP TABLE dbo.vaccine_schedules;
IF OBJECT_ID(N'dbo.cattle_records', N'U') IS NOT NULL DROP TABLE dbo.cattle_records;
IF OBJECT_ID(N'dbo.breed_counts', N'U') IS NOT NULL DROP TABLE dbo.breed_counts;
IF OBJECT_ID(N'dbo.breeds', N'U') IS NOT NULL DROP TABLE dbo.breeds;
IF OBJECT_ID(N'dbo.revenue_history', N'U') IS NOT NULL DROP TABLE dbo.revenue_history;
IF OBJECT_ID(N'dbo.revenue', N'U') IS NOT NULL DROP TABLE dbo.revenue;
GO

CREATE TABLE dbo.users (
  id INT IDENTITY(1,1) PRIMARY KEY,
  email NVARCHAR(255) NOT NULL UNIQUE,
  password NVARCHAR(255) NOT NULL,
  role NVARCHAR(20) NOT NULL,
  created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

CREATE TABLE dbo.breeds (
  id INT IDENTITY(1,1) PRIMARY KEY,
  name NVARCHAR(100) NOT NULL UNIQUE,
  subtitle NVARCHAR(255) NULL
);
GO

CREATE TABLE dbo.breed_counts (
  id INT IDENTITY(1,1) PRIMARY KEY,
  breed_id INT NOT NULL,
  quantity INT NOT NULL DEFAULT 0,
  CONSTRAINT FK_BreedCounts_Breeds FOREIGN KEY (breed_id) REFERENCES dbo.breeds(id) ON DELETE CASCADE
);
GO

CREATE TABLE dbo.revenue (
  id INT IDENTITY(1,1) PRIMARY KEY,
  current_amount BIGINT NOT NULL DEFAULT 0,
  updated_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

CREATE TABLE dbo.revenue_history (
  id INT IDENTITY(1,1) PRIMARY KEY,
  month NVARCHAR(20) NOT NULL,
  amount BIGINT NOT NULL,
  recorded_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

CREATE TABLE dbo.cattle_records (
  tag NVARCHAR(50) PRIMARY KEY,
  breed_id INT NOT NULL,
  weight NVARCHAR(50) NOT NULL,
  health NVARCHAR(100) NOT NULL,
  status NVARCHAR(100) NOT NULL,
  inspected_date NVARCHAR(50) NOT NULL,
  CONSTRAINT FK_CattleRecords_Breeds FOREIGN KEY (breed_id) REFERENCES dbo.breeds(id) ON DELETE NO ACTION
);
GO

CREATE TABLE dbo.vaccine_schedules (
  id NVARCHAR(50) PRIMARY KEY,
  cattle_tag NVARCHAR(50) NOT NULL,
  vaccine_name NVARCHAR(255) NOT NULL,
  vaccination_date NVARCHAR(50) NULL,
  next_due_date NVARCHAR(50) NULL,
  status NVARCHAR(100) NOT NULL,
  CONSTRAINT FK_VaccineSchedules_CattleRecords FOREIGN KEY (cattle_tag) REFERENCES dbo.cattle_records(tag) ON DELETE CASCADE
);
GO

CREATE TABLE dbo.partners (
  id NVARCHAR(50) PRIMARY KEY,
  name NVARCHAR(255) NOT NULL,
  type NVARCHAR(100) NOT NULL,
  contact NVARCHAR(255) NULL,
  created_date NVARCHAR(50) NULL
);
GO

CREATE TABLE dbo.orders (
  id NVARCHAR(50) PRIMARY KEY,
  customer NVARCHAR(255) NOT NULL,
  status NVARCHAR(100) NOT NULL,
  amount BIGINT NOT NULL,
  breed_required NVARCHAR(100) NULL,
  estimated_delivery_date NVARCHAR(50) NULL,
  proposed_by_staff BIT NOT NULL DEFAULT 0,
  note NVARCHAR(MAX) NULL
);
GO

INSERT INTO dbo.users (email, password, role) VALUES
('admin@gmail.com', 'admin123', 'admin'),
('staf@gmail.com', 'staff123', 'staff');
GO

INSERT INTO dbo.breeds (name, subtitle) VALUES
(N'Angus', N'Tiêu chuẩn thịt mềm, sức khỏe ổn định.'),
(N'Brahman', N'Chịu nhiệt tốt, phù hợp chuồng trại.'),
(N'Local', N'Giống bản địa, dễ chăm sóc.');
GO

INSERT INTO dbo.breed_counts (breed_id, quantity) VALUES
((SELECT id FROM dbo.breeds WHERE name = N'Angus'), 560),
((SELECT id FROM dbo.breeds WHERE name = N'Brahman'), 430),
((SELECT id FROM dbo.breeds WHERE name = N'Local'), 710);
GO

INSERT INTO dbo.revenue (current_amount) VALUES (2400000000);
GO

INSERT INTO dbo.revenue_history (month, amount) VALUES
(N'02/2026', 1850000000),
(N'03/2026', 1980000000),
(N'04/2026', 2170000000),
(N'05/2026', 2400000000);
GO

INSERT INTO dbo.cattle_records (tag, breed_id, weight, health, status, inspected_date) VALUES
(N'TAG-901', (SELECT id FROM dbo.breeds WHERE name = N'Angus'), N'612 kg', N'Rất tốt', N'Tốt', N'30/05/2026'),
(N'TAG-914', (SELECT id FROM dbo.breeds WHERE name = N'Brahman'), N'588 kg', N'Ổn định', N'Ổn định', N'29/05/2026'),
(N'TAG-927', (SELECT id FROM dbo.breeds WHERE name = N'Local'), N'534 kg', N'Cần theo dõi', N'Cần theo dõi', N'28/05/2026');
GO

INSERT INTO dbo.vaccine_schedules (id, cattle_tag, vaccine_name, vaccination_date, next_due_date, status) VALUES
(N'VAX-001', N'TAG-901', N'Bệnh ngoại hình gia súc', N'01/06/2026', N'01/08/2026', N'Hoàn thành'),
(N'VAX-002', N'TAG-914', N'Thương hàn cấp tính', NULL, N'05/06/2026', N'Đang chờ');
GO

INSERT INTO dbo.partners (id, name, type, contact, created_date) VALUES
(N'PT-001', N'Hệ thống nhà hàng', N'Nhà hàng', NULL, N'01/06/2026'),
(N'PT-002', N'Đối tác miền Bắc', N'Distributor', NULL, N'01/06/2026');
GO

INSERT INTO dbo.orders (id, customer, status, amount, breed_required, estimated_delivery_date, proposed_by_staff, note) VALUES
(N'DH-881', N'Hệ thống nhà hàng', N'Đang duyệt', 1100000000, N'Angus', NULL, 0, NULL),
(N'DH-892', N'Đối tác miền Bắc', N'Đã xác nhận', 310000000, N'Brahman', NULL, 0, NULL);
GO

-- Kiểm tra dữ liệu
SELECT TOP 10 * FROM dbo.users;
SELECT TOP 10 * FROM dbo.breeds;
SELECT TOP 10 * FROM dbo.breed_counts;
SELECT TOP 10 * FROM dbo.revenue;
SELECT TOP 10 * FROM dbo.revenue_history;
SELECT TOP 10 * FROM dbo.cattle_records;
SELECT TOP 10 * FROM dbo.vaccine_schedules;
SELECT TOP 10 * FROM dbo.partners;
SELECT TOP 10 * FROM dbo.orders;
GO
