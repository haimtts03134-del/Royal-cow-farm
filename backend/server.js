require('dotenv').config();
const express = require('express');
const sql = require('mssql');
const cors = require('cors');

const app = express();
app.use(cors());
app.use(express.json());

// SQL Server Configuration
const config = {
  server: process.env.DB_SERVER,
  database: process.env.DB_DATABASE,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  port: parseInt(process.env.DB_PORT),
  options: {
    encrypt: true,
    trustServerCertificate: true,
    enableKeepAlive: true
  }
};

let pool = null;

async function initializePool() {
  try {
    pool = await sql.connect(config);
    console.log('Connected to SQL Server successfully!');
  } catch (err) {
    console.error('Database connection failed:', err);
    process.exit(1);
  }
}

// API: Get Dashboard Data
app.get('/api/dashboard', async (req, res) => {
  try {
    const request = pool.request();
    
    const revenue = await request.query(`
      SELECT TOP 1 current_amount FROM dbo.revenue
    `);
    
    const cattleCount = await request.query(`
      SELECT SUM(quantity) as total FROM dbo.breed_counts
    `);
    
    const orders = await request.query(`
      SELECT COUNT(*) as count FROM dbo.orders
    `);
    
    const partners = await request.query(`
      SELECT COUNT(*) as count FROM dbo.partners
    `);
    
    const breeds = await request.query(`
      SELECT b.id, b.name, bc.quantity 
      FROM dbo.breeds b 
      LEFT JOIN dbo.breed_counts bc ON b.id = bc.breed_id
    `);
    
    res.json({
      revenue: revenue.recordset[0]?.current_amount || 0,
      totalCattle: cattleCount.recordset[0]?.total || 0,
      orders: orders.recordset[0]?.count || 0,
      partners: partners.recordset[0]?.count || 0,
      breeds: breeds.recordset || []
    });
  } catch (err) {
    console.error('Error fetching dashboard:', err);
    res.status(500).json({ error: 'Failed to fetch dashboard data' });
  }
});

// API: Get Breeds
app.get('/api/breeds', async (req, res) => {
  try {
    const request = pool.request();
    const result = await request.query(`
      SELECT b.id, b.name, b.subtitle, bc.quantity
      FROM dbo.breeds b
      LEFT JOIN dbo.breed_counts bc ON b.id = bc.breed_id
    `);
    res.json(result.recordset);
  } catch (err) {
    console.error('Error fetching breeds:', err);
    res.status(500).json({ error: 'Failed to fetch breeds' });
  }
});

// API: Get Cattle Records
app.get('/api/cattle', async (req, res) => {
  try {
    const request = pool.request();
    const result = await request.query(`
      SELECT cr.tag, b.name as breed, cr.weight, cr.health, cr.status, cr.inspected_date
      FROM dbo.cattle_records cr
      JOIN dbo.breeds b ON cr.breed_id = b.id
    `);
    res.json(result.recordset);
  } catch (err) {
    console.error('Error fetching cattle:', err);
    res.status(500).json({ error: 'Failed to fetch cattle records' });
  }
});

// API: Get Orders
app.get('/api/orders', async (req, res) => {
  try {
    const request = pool.request();
    const result = await request.query(`
      SELECT * FROM dbo.orders ORDER BY id DESC
    `);
    res.json(result.recordset);
  } catch (err) {
    console.error('Error fetching orders:', err);
    res.status(500).json({ error: 'Failed to fetch orders' });
  }
});

// API: Customer login
app.post('/api/customers/login', async (req, res) => {
  try {
    const { email, password } = req.body;
    if (!email || !password) {
      return res.status(400).json({ error: 'Email và mật khẩu bắt buộc.' });
    }

    const request = pool.request();
    const result = await request
      .input('email', sql.NVarChar, email)
      .input('password', sql.NVarChar, password)
      .query(`
        SELECT email, role FROM dbo.users WHERE email = @email AND password = @password
      `);

    if (!result.recordset.length) {
      return res.status(401).json({ error: 'Đăng nhập thất bại.' });
    }

    res.json(result.recordset[0]);
  } catch (err) {
    console.error('Error customer login:', err);
    res.status(500).json({ error: 'Failed to login user' });
  }
});

// API: Customer register
app.post('/api/customers/register', async (req, res) => {
  try {
    const { email, password } = req.body;
    if (!email || !password) {
      return res.status(400).json({ error: 'Email và mật khẩu bắt buộc.' });
    }

    const request = pool.request();
    const existing = await request
      .input('email', sql.NVarChar, email)
      .query(`
        SELECT 1 FROM dbo.users WHERE email = @email
      `);

    if (existing.recordset.length) {
      return res.status(409).json({ error: 'Email đã được sử dụng.' });
    }

    await request
      .input('email', sql.NVarChar, email)
      .input('password', sql.NVarChar, password)
      .input('role', sql.NVarChar, 'customer')
      .query(`
        INSERT INTO dbo.users (email, password, role)
        VALUES (@email, @password, @role)
      `);

    res.json({ email, role: 'customer' });
  } catch (err) {
    console.error('Error customer register:', err);
    res.status(500).json({ error: 'Failed to register user' });
  }
});

// API: Get Vaccine Schedules
app.get('/api/vaccine-schedules', async (req, res) => {
  try {
    const request = pool.request();
    const result = await request.query(`
      SELECT * FROM dbo.vaccine_schedules ORDER BY id DESC
    `);
    res.json(result.recordset);
  } catch (err) {
    console.error('Error fetching vaccine schedules:', err);
    res.status(500).json({ error: 'Failed to fetch vaccine schedules' });
  }
});

// API: Get Partners
app.get('/api/partners', async (req, res) => {
  try {
    const request = pool.request();
    const result = await request.query(`
      SELECT * FROM dbo.partners ORDER BY id DESC
    `);
    res.json(result.recordset);
  } catch (err) {
    console.error('Error fetching partners:', err);
    res.status(500).json({ error: 'Failed to fetch partners' });
  }
});

// API: Add New Order
app.post('/api/orders', async (req, res) => {
  try {
    const { customer, status, amount, breedRequired, note } = req.body;
    const request = pool.request();
    
    // Get next order ID
    const idResult = await request.query(`
      SELECT CAST(MAX(CAST(SUBSTRING(id, 4, 3) AS INT)) AS VARCHAR(3)) as maxNum 
      FROM dbo.orders WHERE id LIKE 'DH-%'
    `);
    
    const nextNum = (parseInt(idResult.recordset[0]?.maxNum || 900) + 1).toString().padStart(3, '0');
    const newId = `DH-${nextNum}`;
    
    const insertResult = await request
      .input('id', sql.VarChar, newId)
      .input('customer', sql.VarChar, customer)
      .input('status', sql.VarChar, status || 'Đang xử lý')
      .input('amount', sql.BigInt, parseInt(amount))
      .input('breedRequired', sql.VarChar, breedRequired || '')
      .input('note', sql.VarChar, note || '')
      .query(`
        INSERT INTO dbo.orders (id, customer, status, amount, breed_required, note, proposed_by_staff)
        VALUES (@id, @customer, @status, @amount, @breedRequired, @note, 0)
      `);
    
    res.json({ success: true, id: newId });
  } catch (err) {
    console.error('Error adding order:', err);
    res.status(500).json({ error: 'Failed to add order' });
  }
});

// API: Add Cattle Record
app.post('/api/cattle', async (req, res) => {
  try {
    const { tag, breed, weight, health, status, inspected } = req.body;
    const request = pool.request();
    
    // Get breed ID
    const breedResult = await request.input('breedName', sql.VarChar, breed).query(`
      SELECT id FROM dbo.breeds WHERE name = @breedName
    `);
    
    if (!breedResult.recordset[0]) {
      return res.status(400).json({ error: 'Breed not found' });
    }
    
    const breedId = breedResult.recordset[0].id;
    
    await request
      .input('tag', sql.VarChar, tag)
      .input('breedId', sql.Int, breedId)
      .input('weight', sql.VarChar, weight)
      .input('health', sql.VarChar, health)
      .input('status', sql.VarChar, status || 'Đã ghi nhận')
      .input('inspected', sql.VarChar, inspected || new Date().toLocaleDateString('vi-VN'))
      .query(`
        INSERT INTO dbo.cattle_records (tag, breed_id, weight, health, status, inspected_date)
        VALUES (@tag, @breedId, @weight, @health, @status, @inspected)
      `);
    
    res.json({ success: true, tag });
  } catch (err) {
    console.error('Error adding cattle record:', err);
    res.status(500).json({ error: 'Failed to add cattle record' });
  }
});

// Health Check
app.get('/health', (req, res) => {
  res.json({ status: 'API is running' });
});

const PORT = process.env.API_PORT || 3000;

async function startServer() {
  await initializePool();
  app.listen(PORT, () => {
    console.log(`API Server running on http://localhost:${PORT}`);
  });
}

startServer().catch(err => {
  console.error('Failed to start server:', err);
  process.exit(1);
});
