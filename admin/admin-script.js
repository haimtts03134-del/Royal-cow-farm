const adminState = {
  breeds: [],
  cattle: [],
  orders: [],
  partners: []
};

function showAdminAlert(message) {
  const alertElement = document.getElementById('breedAlert');
  if (!alertElement) return;
  alertElement.textContent = message;
  alertElement.classList.add('show');
  setTimeout(() => alertElement.classList.remove('show'), 3200);
}

function logout() {
  localStorage.removeItem('royalCowSession');
  window.location.href = '../index.html';
}

function ensureAdminSession() {
  const session = JSON.parse(localStorage.getItem('royalCowSession') || 'null');
  if (!session || session.role !== 'admin' || session.expires < Date.now()) {
    localStorage.removeItem('royalCowSession');
    window.location.href = '../index.html';
  }
}

function setActivePage(page) {
  document.querySelectorAll('.page-panel').forEach((panel) => {
    panel.classList.toggle('hidden', panel.id !== `page-${page}`);
  });
  document.querySelectorAll('.nav-item').forEach((item) => {
    item.classList.toggle('active', item.dataset.page === page);
  });
}

function renderBreedCards() {
  const grid = document.getElementById('adminBreedGrid');
  if (!grid) return;
  grid.innerHTML = adminState.breeds
    .map((breed) => `
      <button type="button" class="breed-card" onclick="showBreedInfo('${breed.name}')">
        <p class="breed-name">${breed.name}</p>
        <p class="breed-subtitle">${breed.subtitle || ''}</p>
      </button>
    `)
    .join('');
}

function renderBreedManagementTable() {
  const tbody = document.getElementById('breedManagementBody');
  if (!tbody) return;
  tbody.innerHTML = adminState.breeds
    .map((breed) => {
      const count = breed.quantity || 0;
      return `
        <tr class="table-row">
          <td>${breed.name}</td>
          <td><input class="input input-inline" type="number" min="0" value="${count}" disabled /></td>
          <td><input class="input input-inline" type="text" value="${breed.subtitle || ''}" disabled /></td>
          <td class="table-actions">
            <button class="action-pill edit" type="button" disabled>Không hỗ trợ</button>
          </td>
        </tr>
      `;
    })
    .join('');

  const summary = document.getElementById('adminBreedCountSummary');
  if (summary) {
    const total = adminState.breeds.reduce((sum, breed) => sum + (breed.quantity || 0), 0);
    summary.textContent = `${total} con bò`;
  }
}

function renderAdminFleetRecords() {
  const tbody = document.getElementById('adminFleetTableBody');
  if (!tbody) return;
  tbody.innerHTML = adminState.cattle
    .map(
      (record) => `
        <tr class="table-row">
          <td>${record.tag}</td>
          <td>${record.breed}</td>
          <td>${record.weight}</td>
          <td>${record.health}</td>
          <td>${record.status || 'Đã ghi nhận'}</td>
          <td>${record.inspected_date || ''}</td>
          <td class="table-actions">
            <button class="action-pill edit" type="button" disabled>Chưa hỗ trợ</button>
          </td>
        </tr>
      `
    )
    .join('');
}

function renderAdminOrders() {
  const tbody = document.getElementById('ordersTableBody');
  if (!tbody) return;
  tbody.innerHTML = adminState.orders
    .map((order, index) => {
      const breedDisplay = order.breed_required || '-';
      const dateDisplay = order.estimated_delivery_date ? new Date(order.estimated_delivery_date).toLocaleDateString('vi-VN') : '-';
      return `
        <tr class="table-row">
          <td>${order.id}</td>
          <td>${order.customer}</td>
          <td>${breedDisplay}</td>
          <td>${dateDisplay}</td>
          <td><span class="status-badge">${order.status}</span></td>
          <td>${formatRevenueReadable(order.amount)}</td>
          <td>${order.note || '-'}</td>
          <td class="table-actions">
            <button class="action-pill edit" type="button" onclick="openContractModal(${index})">Sửa</button>
            <button class="action-pill delete" type="button" onclick="deleteOrderRecord(${index})">Xóa</button>
          </td>
        </tr>
      `;
    })
    .join('');
}

function renderPartners() {
  const tbody = document.getElementById('partnersTableBody');
  if (!tbody) return;
  tbody.innerHTML = adminState.partners
    .map((partner, index) => {
      const safeText = (val) => {
        if (val === null || val === undefined) return '-';
        const s = String(val).trim();
        if (/^(true|false)$/i.test(s)) return '-';
        return s || '-';
      };
      return `
      <tr class="table-row" data-index="${index}">
        <td>${partner.id}</td>
        <td>${partner.name}</td>
        <td>${partner.type}</td>
        <td>${safeText(partner.contact)}</td>
        <td>${safeText(partner.created_date)}</td>
        <td class="table-actions">
          <button class="action-pill edit" type="button" onclick="openPartnerModal(${index})">Sửa</button>
          <button class="action-pill delete" type="button" onclick="deletePartnerRecord(${index})">Xóa</button>
        </td>
      </tr>
    `
    })
    .join('');
}

function renderDashboardMetrics(dashboardData) {
  const revenueElement = document.getElementById('revenueValue');
  const cattleElement = document.getElementById('dashboardTotalCattle');
  if (revenueElement) revenueElement.textContent = formatRevenueReadable(dashboardData.revenue || 0);
  if (cattleElement) cattleElement.textContent = `${dashboardData.totalCattle || 0} con bò`;
}

function showBreedInfo(breed) {
  const found = adminState.breeds.find((item) => item.name.toLowerCase() === breed.toLowerCase());
  const message = found?.subtitle || 'Thông tin giống không xác định.';
  const alertElement = document.getElementById('breedAlert');
  if (!alertElement) return;
  alertElement.textContent = message;
  alertElement.classList.add('show');
  setTimeout(() => alertElement.classList.remove('show'), 3800);
}

function openContractModal(index = null) {
  const contractModal = document.getElementById('contractModal');
  const orderIndexInput = document.getElementById('contractIndex');
  const customerInput = document.getElementById('contractCustomer');
  const amountInput = document.getElementById('contractAmount');
  const breedInput = document.getElementById('contractBreedRequired');
  const dateInput = document.getElementById('contractEstimatedDeliveryDate');
  const statusInput = document.getElementById('contractStatus');

  breedInput.innerHTML = '<option value="">-- Chọn giống --</option>' +
    adminState.breeds.map((b) => `<option value="${b.name}">${b.name}</option>`).join('');

  const noteInput = document.getElementById('contractNote');
  if (index === null) {
    orderIndexInput.value = '';
    customerInput.value = '';
    amountInput.value = '';
    breedInput.value = '';
    dateInput.value = '';
    statusInput.value = 'Đang xử lý';
    if (noteInput) noteInput.value = '';
  } else {
    const order = adminState.orders[index];
    if (!order) return;
    orderIndexInput.value = index;
    customerInput.value = order.customer;
    amountInput.value = order.amount;
    breedInput.value = order.breed_required || '';
    dateInput.value = order.estimated_delivery_date || '';
    statusInput.value = order.status || 'Đang xử lý';
    if (noteInput) noteInput.value = order.note || '';
  }

  contractModal.classList.add('show');
  contractModal.setAttribute('aria-hidden', 'false');
}

function closeContractModal() {
  const contractModal = document.getElementById('contractModal');
  if (!contractModal) return;
  contractModal.classList.remove('show');
  contractModal.setAttribute('aria-hidden', 'true');
}

function addAdminBreed() {
  const nameInput = document.getElementById('newBreedName');
  const countInput = document.getElementById('newBreedCount');
  const subtitleInput = document.getElementById('newBreedSubtitle');
  const name = nameInput?.value.trim();
  const quantity = Number(countInput?.value || 0);
  const subtitle = subtitleInput?.value.trim();

  if (!name) {
    showAdminAlert('Vui lòng nhập tên giống bò.');
    return;
  }

  addBreed({ name, subtitle, quantity })
    .then((result) => {
      if (result?.error) {
        showAdminAlert(`Lỗi: ${result.error}`);
      } else {
        showAdminAlert('Đã thêm giống mới.');
        nameInput.value = '';
        countInput.value = '';
        subtitleInput.value = '';
        loadAllData();
      }
    })
    .catch(() => showAdminAlert('Không thể thêm giống vào backend.'));
}

function openPartnerModal(index = null) {
  const partnerModal = document.getElementById('partnerModal');
  if (!partnerModal) return;
  const typeSelect = document.getElementById('partnerType');
  const createdDateInput = document.getElementById('partnerCreatedDate');
  if (index === null) {
    document.getElementById('partnerIndex').value = '';
    document.getElementById('partnerName').value = '';
    document.getElementById('partnerType').value = 'Khách hàng';
    document.getElementById('partnerContact').value = '';
    if (createdDateInput) { createdDateInput.value = '' }
  } else {
    const partner = adminState.partners[index];
    if (!partner) return;
    document.getElementById('partnerIndex').value = index;
    document.getElementById('partnerName').value = partner.name || '';
    if (typeSelect) { typeSelect.value = partner.type || 'Khách hàng'; }
    document.getElementById('partnerContact').value = partner.contact || '';
    if (createdDateInput) { createdDateInput.value = partner.created_date || '' }
  }
  partnerModal.classList.add('show');
  partnerModal.setAttribute('aria-hidden', 'false');
}

function closePartnerModal() {
  const partnerModal = document.getElementById('partnerModal');
  if (!partnerModal) return;
  partnerModal.classList.remove('show');
  partnerModal.setAttribute('aria-hidden', 'true');
}

async function savePartner() {
  const nameInput = document.getElementById('partnerName');
  const typeInput = document.getElementById('partnerType');
  const contactInput = document.getElementById('partnerContact');
  const createdDateInput = document.getElementById('partnerCreatedDate');
  const index = Number(document.getElementById('partnerIndex').value || -1);
  const name = nameInput?.value.trim();
  const type = typeInput?.value.trim();
  const contact = contactInput?.value.trim();
  const createdDate = createdDateInput?.value || '';

  if (!name || !type) {
    showAdminAlert('Vui lòng nhập tên và loại đối tác.');
    return;
  }

  if (index >= 0 && adminState.partners[index]) {
    const id = adminState.partners[index].id;
    const result = await updatePartner(id, { name, type, contact, createdDate });
    if (result?.error) {
      showAdminAlert(`Lỗi: ${result.error}`);
    } else {
      showAdminAlert('Đã cập nhật đối tác.');
      closePartnerModal();
      await loadAllData();
    }
    return;
  }

  addPartner({ name, type, contact, createdDate })
    .then((result) => {
      if (result?.error) {
        showAdminAlert(`Lỗi: ${result.error}`);
      } else {
        showAdminAlert('Đã thêm đối tác mới.');
        closePartnerModal();
        loadAllData();
      }
    })
    .catch(() => showAdminAlert('Không thể thêm đối tác vào backend.'));
}

async function deletePartnerRecord(index) {
  const partner = adminState.partners[index];
  if (!partner) return;
  const confirmed = confirm(`Xác nhận xóa đối tác ${partner.name}?`);
  if (!confirmed) return;
  const result = await deletePartner(partner.id);
  if (result?.error) {
    showAdminAlert(`Lỗi: ${result.error}`);
  } else {
    showAdminAlert('Đã xóa đối tác.');
    await loadAllData();
  }
}

async function deleteOrderRecord(index) {
  const order = adminState.orders[index];
  if (!order) return;
  const confirmed = confirm(`Xác nhận xóa đơn hàng ${order.id}?`);
  if (!confirmed) return;
  const result = await deleteOrder(order.id);
  if (result?.error) {
    showAdminAlert(`Lỗi: ${result.error}`);
  } else {
    showAdminAlert('Đã xóa đơn hàng.');
    await loadAllData();
  }
}

async function approveOrderRecord(index) {
  const order = adminState.orders[index];
  if (!order) return;
  const confirmed = confirm(`Duyệt đơn hàng ${order.id} và chuyển vào lịch sử giao dịch?`);
  if (!confirmed) return;
  const result = await approveOrder(order.id);
  if (result?.error) {
    showAdminAlert(`Lỗi: ${result.error}`);
  } else {
    showAdminAlert('Đã duyệt đơn hàng và cập nhật lịch sử.');
    await loadAllData();
  }
}

async function saveContract() {
  const orderIndexInput = document.getElementById('contractIndex');
  const customerInput = document.getElementById('contractCustomer');
  const amountInput = document.getElementById('contractAmount');
  const breedInput = document.getElementById('contractBreedRequired');
  const dateInput = document.getElementById('contractEstimatedDeliveryDate');
  const statusInput = document.getElementById('contractStatus');

  const index = orderIndexInput.value !== '' ? Number(orderIndexInput.value) : null;
  const customer = customerInput.value.trim();
  const amount = parseRevenueInput(amountInput.value);
  const breedRequired = breedInput.value;
  const estimatedDeliveryDate = dateInput.value;
  const status = statusInput.value;
  const noteInput = document.getElementById('contractNote');
  const note = noteInput?.value.trim() || '';

  if (!customer || !amount) {
    showAdminAlert('Vui lòng nhập khách hàng và giá trị hợp đồng.');
    return;
  }

  if (index !== null) {
    const id = adminState.orders[index]?.id;
    if (!id) {
      showAdminAlert('Đơn hàng không hợp lệ để cập nhật.');
      return;
    }
    const result = await updateOrder(id, { customer, status, amount, breedRequired, estimatedDeliveryDate, note });
    if (result?.error) {
      showAdminAlert(`Lỗi khi cập nhật hợp đồng: ${result.error}`);
    } else {
      showAdminAlert('Đã cập nhật hợp đồng.');
      await loadAllData();
      closeContractModal();
    }
    return;
  }

  const result = await addOrder({ customer, status, amount, breedRequired, estimatedDeliveryDate, note });
  if (result?.error) {
    showAdminAlert(`Lỗi khi tạo hợp đồng: ${result.error}`);
  } else {
    showAdminAlert('Đã tạo hợp đồng mới.');
    await loadAllData();
    closeContractModal();
  }
}

function parseRevenueInput(value) {
  if (!value) return 0;
  const normalized = String(value)
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .trim();

  if (/tỷ|tỉ|ty|ti/.test(normalized)) {
    const amount = Number(normalized.replace(/[^0-9\.]/g, ''));
    return Number.isNaN(amount) || amount === 0 ? 0 : Math.round(amount * 1000000000);
  }
  if (/triệu|tr(?=[^a-z]|$)/.test(normalized)) {
    const amount = Number(normalized.replace(/[^0-9\.]/g, ''));
    return Number.isNaN(amount) || amount === 0 ? 0 : Math.round(amount * 1000000);
  }
  if (/nghìn|k(?=[^a-z]|$)/.test(normalized)) {
    const amount = Number(normalized.replace(/[^0-9\.]/g, ''));
    return Number.isNaN(amount) || amount === 0 ? 0 : Math.round(amount * 1000);
  }
  const digits = normalized.replace(/[^0-9\.]/g, '');
  return Number(digits) || 0;
}

function showUnsupported() {
  showAdminAlert('Chức năng này chưa được hỗ trợ backend.');
}

async function loadAllData() {
  const dashboardData = await fetchDashboard();
  if (!dashboardData?.error) {
    renderDashboardMetrics(dashboardData);
  }

  const [breeds, cattle, orders, partners, transactions] = await Promise.all([
    fetchBreeds(),
    fetchCattle(),
    fetchOrders(),
    fetchPartners(),
    fetchTransactions()
  ]);

  adminState.breeds = Array.isArray(breeds) ? breeds : [];
  adminState.cattle = Array.isArray(cattle) ? cattle : [];
  adminState.orders = Array.isArray(orders) ? orders : [];
  adminState.partners = Array.isArray(partners) ? partners : [];
  adminState.transactions = Array.isArray(transactions) ? transactions : [];

  renderBreedCards();
  renderBreedManagementTable();
  renderAdminFleetRecords();
  renderAdminOrders();
  renderPartners();
  renderTransactionHistory();
}

function renderTransactionHistory() {
  const tbody = document.getElementById('transactionHistoryBody');
  if (!tbody) return;
  if (!Array.isArray(adminState.transactions) || adminState.transactions.length === 0) {
    tbody.innerHTML = `<tr><td colspan="7" class="text-center">Chưa có giao dịch lịch sử.</td></tr>`;
    return;
  }
  tbody.innerHTML = adminState.transactions
    .map((item) => {
      const dateDisplay = item.estimated_delivery_date ? new Date(item.estimated_delivery_date).toLocaleDateString('vi-VN') : '-';
      return `
        <tr class="table-row">
          <td>${item.id}</td>
          <td>${dateDisplay}</td>
          <td>${item.breed_required || '-'}</td>
          <td>${item.customer}</td>
          <td>${formatRevenueReadable(item.amount)}</td>
          <td>${item.status}</td>
          <td>${item.note || '-'}</td>
        </tr>
      `;
    })
    .join('');
}

function openRevenueModal() {
  const revenueModal = document.getElementById('revenueModal');
  const revenueInput = document.getElementById('revenueInput');
  if (!revenueModal) return;
  if (revenueInput) {
    revenueInput.value = document.getElementById('revenueValue')?.textContent || '';
  }
  revenueModal.classList.add('show');
  revenueModal.setAttribute('aria-hidden', 'false');
}

function closeRevenueModal() {
  const revenueModal = document.getElementById('revenueModal');
  if (!revenueModal) return;
  revenueModal.classList.remove('show');
  revenueModal.setAttribute('aria-hidden', 'true');
}

function saveRevenue() {
  const input = document.getElementById('revenueInput');
  const numeric = parseRevenueInput(input.value);
  if (!numeric) {
    showAdminAlert('Vui lòng nhập giá trị doanh thu hợp lệ.');
    return;
  }

  updateRevenue(numeric)
    .then((result) => {
      if (result?.error) {
        showAdminAlert(`Lỗi: ${result.error}`);
      } else {
        showAdminAlert('Cập nhật doanh thu thành công.');
        loadAllData();
        closeRevenueModal();
      }
    })
    .catch(() => showAdminAlert('Không thể cập nhật doanh thu ở backend.'));
}

document.addEventListener('DOMContentLoaded', async () => {
  ensureAdminSession();

  document.querySelectorAll('.nav-item').forEach((item) => {
    item.addEventListener('click', (event) => {
      event.preventDefault();
      setActivePage(item.dataset.page);
    });
  });

  const revenueButton = document.getElementById('editRevenueButton');
  if (revenueButton) {
    revenueButton.addEventListener('click', () => openRevenueModal());
  }

  setActivePage('dashboard');
  await loadAllData();
});
