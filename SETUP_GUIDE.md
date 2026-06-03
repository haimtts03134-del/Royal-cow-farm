# Hướng dẫn Setup và Test Royal Cow Farm API

## 1. Tạo Database trong SQL Server

- Mở SQL Server Management Studio
- Chạy script: `royal_cow_farm_db_mssql.sql`
- Kiểm tra: Mở Query Window và chạy:
  ```sql
  SELECT * FROM dbo.users;
  SELECT * FROM dbo.breeds;
  SELECT * FROM dbo.cattle_records;
  ```

## 2. Setup Backend (PowerShell API)

### Bước 1: Cập nhật thông tin SQL Server

1. Mở file `backend/server.ps1`
2. Tìm dòng: `[string]$Password = "your_password_here"`
3. Thay bằng mật khẩu SQL Server của bạn

Ví dụ:
```powershell
[string]$Password = "12345"
```

### Bước 2: Chạy backend server

**Cách 1: Dùng batch file (dễ nhất)**
```powershell
cd c:\Users\ad\Downloads\DOMAINS-SOF\backend
run.bat
```

**Cách 2: Chạy trực tiếp**
```powershell
cd c:\Users\ad\Downloads\DOMAINS-SOF\backend
powershell -NoProfile -ExecutionPolicy Bypass -File server.ps1
```

**Kết quả nếu thành công:**
```
Royal Cow Farm API Server (PowerShell)
======================================

Server started successfully!
Waiting for requests...
```

## 3. Test API Endpoints

Mở browser hoặc Postman và test các URL:

- **Dashboard**: http://localhost:3000/api/dashboard
- **Breeds**: http://localhost:3000/api/breeds
- **Cattle**: http://localhost:3000/api/cattle
- **Orders**: http://localhost:3000/api/orders
- **Health Check**: http://localhost:3000/health

## 4. Truy cập Dashboard

1. Mở file `index.html` trong browser (http://localhost:3000 nếu setup được)
2. Đăng nhập bằng:
   - Email: `admin@gmail.com`
   - Mật khẩu: `admin123`
3. Dữ liệu từ database sẽ tải lên tự động

## Troubleshooting

### Lỗi: "Cannot connect to database"
- Kiểm tra SQL Server service đang chạy
- Kiểm tra tài khoản SQL Server trong `.env`
- Kiểm tra mật khẩu

### Lỗi: "API not responding"
- Kiểm tra backend server có đang chạy không
- Kiểm tra port 3000 có available không
- Kiểm tra CORS settings

### Dashboard không hiển thị dữ liệu
- Mở Developer Console (F12) kiểm tra lỗi
- Kiểm tra Network tab xem API call có thành công không
- Kiểm tra backend logs để thấy lỗi từ server

## Cách thêm dữ liệu mới

### Thêm Cattle Record
POST http://localhost:3000/api/cattle
```json
{
  "tag": "TAG-999",
  "breed": "Angus",
  "weight": "650 kg",
  "health": "Tốt",
  "status": "Tốt",
  "inspected": "03/06/2026"
}
```

### Thêm Order
POST http://localhost:3000/api/orders
```json
{
  "customer": "Khách hàng mới",
  "status": "Đang xử lý",
  "amount": 500000000,
  "breedRequired": "Angus",
  "note": "Ghi chú gì đó"
}
```
