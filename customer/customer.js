const customerSessionKey = 'royalCowCustomerSession';
const customerCartKey = 'royalCowCustomerCart';
let customerBreeds = [];

function getCustomerSession() {
  const raw = localStorage.getItem(customerSessionKey);
  if (!raw) return null;
  try {
    return JSON.parse(raw);
  } catch {
    return null;
  }
}

function saveCustomerSession(session) {
  localStorage.setItem(customerSessionKey, JSON.stringify(session));
}

function clearCustomerSession() {
  localStorage.removeItem(customerSessionKey);
}

function getCustomerCart() {
  try {
    return JSON.parse(localStorage.getItem(customerCartKey)) || [];
  } catch {
    return [];
  }
}

function saveCustomerCart(cart) {
  localStorage.setItem(customerCartKey, JSON.stringify(cart));
}

function showCustomerAlert(message) {
  const alertElement = document.getElementById('customerAlert');
  if (!alertElement) return;
  alertElement.textContent = message;
  alertElement.classList.add('show');
  setTimeout(() => alertElement.classList.remove('show'), 3200);
}

function getBreedPrice(name) {
  const prices = {
    Angus: 25000000,
    Brahman: 19000000,
    Local: 12000000,
    Charolais: 22000000,
    Hereford: 21000000,
    'Black Angus': 28000000
  };
  return prices[name] || 15000000;
}

async function handleLogin(event) {
  event.preventDefault();
  const email = document.getElementById('emailInput').value.trim().toLowerCase();
  const password = document.getElementById('passwordInput').value.trim();
  const errorMessage = document.getElementById('errorMessage');
  errorMessage.textContent = '';

  if (!email || !password) {
    errorMessage.textContent = 'Vui lòng nhập email và mật khẩu.';
    return;
  }

  const result = await loginUser({ email, password });
  if (result?.error) {
    errorMessage.textContent = 'Đăng nhập thất bại, kiểm tra lại thông tin.';
    return;
  }

  saveCustomerSession(result);
  window.location.href = 'shop.html';
}

async function handleRegister(event) {
  event.preventDefault();
  const email = document.getElementById('emailInput').value.trim().toLowerCase();
  const password = document.getElementById('passwordInput').value.trim();
  const confirmPassword = document.getElementById('confirmPasswordInput').value.trim();
  const errorMessage = document.getElementById('errorMessage');
  errorMessage.textContent = '';

  if (!email || !password || !confirmPassword) {
    errorMessage.textContent = 'Vui lòng điền đầy đủ thông tin.';
    return;
  }
  if (password !== confirmPassword) {
    errorMessage.textContent = 'Mật khẩu xác nhận không khớp.';
    return;
  }

  const result = await registerUser({ email, password });
  if (result?.error) {
    errorMessage.textContent = result.error || 'Đăng ký thất bại.';
    return;
  }

  saveCustomerSession({ email, role: 'customer' });
  window.location.href = 'shop.html';
}

async function initLoginPage() {
  const form = document.getElementById('loginForm');
  if (form) {
    form.addEventListener('submit', handleLogin);
  }
}

async function initRegisterPage() {
  const form = document.getElementById('registerForm');
  if (form) {
    form.addEventListener('submit', handleRegister);
  }
}

function redirectIfNotLoggedIn() {
  const session = getCustomerSession();
  if (!session || !session.email) {
    window.location.href = 'login.html';
  }
}

function logoutCustomer() {
  clearCustomerSession();
  localStorage.removeItem(customerCartKey);
  window.location.href = 'login.html';
}

function renderCart() {
  const cartItems = getCustomerCart();
  const container = document.getElementById('cartItems');
  const totalElement = document.getElementById('cartTotal');
  if (!container || !totalElement) return;

  if (cartItems.length === 0) {
    container.innerHTML = '<p class="card-subtitle">Giỏ hàng đang trống.</p>';
    totalElement.textContent = '0 đ';
    return;
  }

  container.innerHTML = cartItems
    .map((item, index) => `
      <div class="cart-item">
        <div>
          <p class="cart-item-name">${item.name}</p>
          <p class="card-subtitle">Số lượng: ${item.quantity}</p>
        </div>
        <div class="cart-item-actions">
          <span>${formatCurrency(item.price * item.quantity)}</span>
          <button class="action-pill delete" type="button" onclick="removeFromCart(${index})">Xóa</button>
        </div>
      </div>
    `)
    .join('');

  const total = cartItems.reduce((sum, item) => sum + item.price * item.quantity, 0);
  totalElement.textContent = formatCurrency(total);
}

function addToCart(breed) {
  const cartItems = getCustomerCart();
  const name = breed.name;
  const price = getBreedPrice(name);
  const existing = cartItems.find((item) => item.name === name);
  if (existing) {
    existing.quantity += 1;
  } else {
    cartItems.push({ name, price, quantity: 1 });
  }
  saveCustomerCart(cartItems);
  renderCart();
  showCustomerAlert(`Đã thêm ${name} vào giỏ hàng.`);
}

function removeFromCart(index) {
  const cartItems = getCustomerCart();
  cartItems.splice(index, 1);
  saveCustomerCart(cartItems);
  renderCart();
}

async function buyNow(breed) {
  const session = getCustomerSession();
  if (!session?.email) {
    window.location.href = 'login.html';
    return;
  }

  const amount = getBreedPrice(breed.name);
  const result = await addOrder({
    customer: session.email,
    status: 'Đang xử lý',
    amount,
    breedRequired: breed.name,
    note: 'Mua ngay từ trang khách hàng'
  });

  if (result?.error) {
    showCustomerAlert('Không thể thanh toán ngay. Vui lòng thử lại.');
    return;
  }

  showCustomerAlert('Thanh toán thành công. Đơn hàng đang được xử lý.');
}

async function checkoutCart() {
  const session = getCustomerSession();
  if (!session?.email) {
    window.location.href = 'login.html';
    return;
  }

  const cartItems = getCustomerCart();
  if (!cartItems.length) {
    showCustomerAlert('Giỏ hàng trống. Vui lòng chọn sản phẩm.');
    return;
  }

  const totalAmount = cartItems.reduce((sum, item) => sum + item.price * item.quantity, 0);
  const breeds = cartItems.map((item) => item.name).join(', ');

  const result = await addOrder({
    customer: session.email,
    status: 'Đang xử lý',
    amount: totalAmount,
    breedRequired: breeds,
    note: 'Thanh toán giỏ hàng khách hàng'
  });

  if (result?.error) {
    showCustomerAlert('Không thể thanh toán giỏ hàng. Vui lòng thử lại.');
    return;
  }

  saveCustomerCart([]);
  renderCart();
  showCustomerAlert('Thanh toán giỏ hàng thành công!');
}

async function loadShopPage() {
  redirectIfNotLoggedIn();
  const session = getCustomerSession();
  const userName = session?.email || 'Khách hàng';
  document.getElementById('welcomeName').textContent = userName;
  document.getElementById('logoutButton')?.addEventListener('click', logoutCustomer);
  document.getElementById('checkoutButton')?.addEventListener('click', checkoutCart);

  const searchInput = document.getElementById('searchInput');
  const breeds = await fetchBreeds();
  customerBreeds = breeds;
  const grid = document.getElementById('breedStoreGrid');

  const renderList = (items) => {
    if (!grid) return;
    grid.innerHTML = items
      .map((breed, index) => {
        const price = getBreedPrice(breed.name);
        return `
          <article class="breed-card customer-breed-card">
            <p class="breed-name">${breed.name}</p>
            <p class="breed-subtitle">${breed.subtitle || 'Giống bò chất lượng cao.'}</p>
            <div class="breed-meta">
              <span>Kho: ${breed.quantity ?? 0} con</span>
              <span>${formatCurrency(price)}</span>
            </div>
            <div class="customer-card-actions">
              <button class="button button-secondary" type="button" data-index="${index}" data-action="add">Thêm vào giỏ</button>
              <button class="button button-primary" type="button" data-index="${index}" data-action="buy">Thanh toán ngay</button>
            </div>
          </article>
        `;
      })
      .join('');

    grid.querySelectorAll('[data-action]').forEach((button) => {
      button.addEventListener('click', () => {
        const index = Number(button.dataset.index);
        const breed = customerBreeds[index];
        if (!breed) return;
        if (button.dataset.action === 'add') {
          addToCart(breed);
        } else {
          buyNow(breed);
        }
      });
    });
  };

  searchInput?.addEventListener('input', (event) => {
    const query = event.target.value.trim().toLowerCase();
    const filtered = customerBreeds.filter((breed) =>
      breed.name.toLowerCase().includes(query) ||
      (breed.subtitle || '').toLowerCase().includes(query)
    );
    renderList(filtered);
  });

  renderList(customerBreeds);
  renderCart();
}

function initShopPage() {
  if (document.getElementById('breedStoreGrid')) {
    loadShopPage();
  }
}

function initCustomerPages() {
  initLoginPage();
  initRegisterPage();
  initShopPage();
}

document.addEventListener('DOMContentLoaded', initCustomerPages);
