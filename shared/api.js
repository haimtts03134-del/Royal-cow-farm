// API Client for Royal Cow Farm
const API_URL = 'http://localhost:8080/api';

async function fetchWithErrorHandling(url, options = {}) {
  try {
    const response = await fetch(url, options);
    if (!response.ok) {
      console.error(`API Error: ${response.status} ${response.statusText}`);
      return { error: `API Error: ${response.status}` };
    }
    return await response.json();
  } catch (err) {
    console.error(`Network Error: ${err.message}`);
    return { error: `Network Error: ${err.message}` };
  }
}

async function fetchDashboard() {
  return fetchWithErrorHandling(`${API_URL}/dashboard`);
}

async function fetchBreeds() {
  const result = await fetchWithErrorHandling(`${API_URL}/breeds`);
  return result.error ? [] : result;
}

async function fetchCattle() {
  const result = await fetchWithErrorHandling(`${API_URL}/cattle`);
  return result.error ? [] : result;
}

async function fetchOrders() {
  const result = await fetchWithErrorHandling(`${API_URL}/orders`);
  return result.error ? [] : result;
}

async function fetchVaccineSchedules() {
  const result = await fetchWithErrorHandling(`${API_URL}/vaccine-schedules`);
  return result.error ? [] : result;
}

async function fetchPartners() {
  const result = await fetchWithErrorHandling(`${API_URL}/partners`);
  return result.error ? [] : result;
}

async function addOrder(orderData) {
  return fetchWithErrorHandling(`${API_URL}/orders`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body: JSON.stringify(orderData)
  });
}

async function loginUser(credentials) {
  return fetchWithErrorHandling(`${API_URL}/customers/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body: JSON.stringify(credentials)
  });
}

async function registerUser(userData) {
  return fetchWithErrorHandling(`${API_URL}/customers/register`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body: JSON.stringify(userData)
  });
}

async function addCattle(cattleData) {
  return fetchWithErrorHandling(`${API_URL}/cattle`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body: JSON.stringify(cattleData)
  });
}

async function addBreed(breedData) {
  return fetchWithErrorHandling(`${API_URL}/breeds`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body: JSON.stringify(breedData)
  });
}

async function updateRevenue(amount) {
  return fetchWithErrorHandling(`${API_URL}/revenue`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body: JSON.stringify({ amount })
  });
}

async function addPartner(partnerData) {
  return fetchWithErrorHandling(`${API_URL}/partners`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body: JSON.stringify(partnerData)
  });
}

async function updateOrder(orderId, orderData) {
  return fetchWithErrorHandling(`${API_URL}/orders?id=${encodeURIComponent(orderId)}`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body: JSON.stringify(orderData)
  });
}

async function deleteOrder(orderId) {
  return fetchWithErrorHandling(`${API_URL}/orders?id=${encodeURIComponent(orderId)}`, {
    method: 'DELETE',
    headers: { 'Content-Type': 'application/json; charset=utf-8' }
  });
}

// Approve an order (marks as confirmed and flags it for transaction history)
async function approveOrder(orderId) {
  return fetchWithErrorHandling(`${API_URL}/orders?id=${encodeURIComponent(orderId)}`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body: JSON.stringify({ status: 'Đã xác nhận', proposedByStaff: true })
  });
}

async function updatePartner(partnerId, partnerData) {
  return fetchWithErrorHandling(`${API_URL}/partners?id=${encodeURIComponent(partnerId)}`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body: JSON.stringify(partnerData)
  });
}

async function deletePartner(partnerId) {
  return fetchWithErrorHandling(`${API_URL}/partners?id=${encodeURIComponent(partnerId)}`, {
    method: 'DELETE',
    headers: { 'Content-Type': 'application/json; charset=utf-8' }
  });
}

async function updateCattle(tag, cattleData) {
  return fetchWithErrorHandling(`${API_URL}/cattle?tag=${encodeURIComponent(tag)}`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body: JSON.stringify(cattleData)
  });
}

async function deleteCattle(tag) {
  return fetchWithErrorHandling(`${API_URL}/cattle?tag=${encodeURIComponent(tag)}`, {
    method: 'DELETE',
    headers: { 'Content-Type': 'application/json; charset=utf-8' }
  });
}

async function fetchTransactions() {
  const result = await fetchWithErrorHandling(`${API_URL}/transactions`);
  return result.error ? [] : result;
}

function formatCurrency(amount) {
  return new Intl.NumberFormat('vi-VN', {
    style: 'currency',
    currency: 'VND',
    maximumFractionDigits: 0
  }).format(amount);
}

function formatRevenueReadable(amount) {
  const value = Number(amount) || 0;
  if (value >= 1000000000) {
    const result = value / 1000000000;
    return `${result % 1 === 0 ? result.toFixed(0) : result.toFixed(1)} tỷ`;
  }
  if (value >= 1000000) {
    const result = value / 1000000;
    return `${result % 1 === 0 ? result.toFixed(0) : result.toFixed(1)} triệu`;
  }
  return `${value} đ`;
}
