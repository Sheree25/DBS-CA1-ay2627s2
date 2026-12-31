// Basic instructions are provided to guide students.
// Students are required to implement any additional code deem necessary
// for their app to work.
document.addEventListener("DOMContentLoaded", () => {
  const token = localStorage.getItem("token");
  const role = localStorage.getItem("role");

  // Redirect non-admins away
  if (!token || parseInt(role) !== 1) {
    window.location.href = "/auth/login";
    return;
  }

  const username = localStorage.getItem("username") || "Admin";
  document.getElementById("navUsername").textContent = username;

  // Set default date range: last 6 months to today
  const today = new Date();
  const sixMonthsAgo = new Date();
  sixMonthsAgo.setMonth(today.getMonth() - 6);

  document.getElementById("endDate").value = formatDate(today);
  document.getElementById("startDate").value = formatDate(sixMonthsAgo);
});

function formatDate(date) {
  return date.toISOString().split("T")[0];
}

// =============================================================
// TODO: Implement this function to load the sales order summary
// This function should:
// 1. Read the filter values from the form
// 2. Send a GET request to the API endpoint with the filters
// 3. Display the results in the table 
// 4. Update the stat cards with the summary data
// =============================================================
// - No validation or calculation here: get_sale_order_summary in the
//   database checks the filters and does all the grouping/totals/sorting
async function loadSummary() {
  const token = localStorage.getItem("token");
  const msgEl = document.getElementById("message");

  // 1. Read the filter values from the form
  const params = new URLSearchParams({
    startDate: document.getElementById("startDate").value,
    endDate: document.getElementById("endDate").value,
    productType: document.getElementById("productCategory").value,
    gender: document.getElementById("genderFilter").value,
    status: document.getElementById("statusFilter").value,
    ageGroup: document.getElementById("ageGroupFilter").value,
    groupBy: document.getElementById("groupBy").value,
    sortBy: document.getElementById("sortBy").value,
  });

  try {
    // 2. Send a GET request with the filters in the URL
    const res = await fetch(`/api/admin/dashboard/salesOrderSummary?${params.toString()}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const result = await res.json();

    if (result.success) {
      msgEl.className = "message hidden";
      // 3. Show the rows in the table   4. Update the stat cards
      renderTable(result.data);
      updateStatCards(result.totals);
    } else {
      showMessage(msgEl, result.message, "error");
      clearTable();
    }
  } catch (err) {
    showMessage(msgEl, "Failed to load data. Please try again.", "error");
    clearTable();
  }
}

// =============================================================
// TODO: Implement this function to render the table
// This function should:
// 1. Accept an array of rows as a parameter
// 2. Loop through the rows and generate HTML table rows
// 3. Dispaly the rows in the table body
// =============================================================
// - Group By "None": one row per order item (like the brief's example)
// - Any other Group By: one row per group with its totals
function renderTable(rows) {
  const thead = document.getElementById("summaryTableHead");
  const tbody = document.getElementById("summaryTableBody");
  const countEl = document.getElementById("resultCount");
  const grouped = document.getElementById("groupBy").value !== "none";

  countEl.textContent = `${rows.length} record${rows.length !== 1 ? "s" : ""} found`;

  // Table headings change with the mode
  thead.innerHTML = grouped
    ? `<tr>
         <th>Group</th><th>Orders</th><th>Customers</th><th>Qty Sold</th>
         <th>Total Revenue</th><th>Avg Order Value</th><th>Latest Order</th>
       </tr>`
    : `<tr>
         <th>Order ID</th><th>Order Date</th><th>Customer Name</th><th>Gender</th>
         <th>Product Name</th><th>Category</th><th>Qty</th><th>Unit Price</th>
         <th>Total Amount</th><th>Status</th>
       </tr>`;

  if (rows.length === 0) {
    tbody.innerHTML = `
      <tr>
        <td colspan="10" class="table-placeholder">
          <div class="placeholder-content">
            <div class="placeholder-icon">🔍</div>
            <p>No records match your filter criteria.</p>
          </div>
        </td>
      </tr>`;
    return;
  }

  if (grouped) {
    tbody.innerHTML = rows.map((r) => `
      <tr>
        <td><strong>${formatGroup(r.groupLabel)}</strong></td>
        <td>${r.totalOrders}</td>
        <td>${r.totalCustomers}</td>
        <td>${parseFloat(r.totalQuantity)}</td>
        <td><strong>${money(r.totalRevenue)}</strong></td>
        <td>${money(r.avgOrderValue)}</td>
        <td>${shortDate(r.latestOrder)}</td>
      </tr>`).join("");
  } else {
    tbody.innerHTML = rows.map((r) => `
      <tr>
        <td><strong>#${r.orderId}</strong></td>
        <td>${shortDate(r.orderDate)}</td>
        <td>${r.customerName}</td>
        <td>${r.gender === "M" ? "Male" : "Female"}</td>
        <td>${r.productName}</td>
        <td><span class="status-badge" style="background:#e8f4fd;color:#1b6ca8;">${r.productType || "–"}</span></td>
        <td>${parseFloat(r.quantity)}</td>
        <td>${money(r.unitPrice)}</td>
        <td><strong>${money(r.totalAmount)}</strong></td>
        <td><span class="status-badge status-${r.status.toLowerCase()}">${r.status}</span></td>
      </tr>`).join("");
  }
}

// =============================================================
// TODO: Implement this function to update the stat cards
// This function should:
// 1. Accept an array of rows as a parameter
// 2. Calculate the total orders, total revenue, total customers
//    and average order value 
// 3. Display the values in the stat cards
// =============================================================
// - The totals come from the database (get_sale_order_summary with
//   group 'overall'), so no adding up is done here
function updateStatCards(totals) {
  if (!totals) {
    ["statTotalOrders", "statTotalRevenue", "statTotalCustomers", "statAvgOrder"]
      .forEach((id) => { document.getElementById(id).textContent = "0"; });
    return;
  }
  document.getElementById("statTotalOrders").textContent = totals.totalOrders;
  document.getElementById("statTotalRevenue").textContent = money(totals.totalRevenue);
  document.getElementById("statTotalCustomers").textContent = totals.totalCustomers;
  document.getElementById("statAvgOrder").textContent = money(totals.avgOrderValue);
}

//////////////////////////////////////////////////////
// SMALL DISPLAY HELPERS (formatting only, no calculations)
//////////////////////////////////////////////////////
function money(value) {
  return `S$${parseFloat(value).toFixed(2)}`;
}

function shortDate(value) {
  return new Date(value).toLocaleDateString("en-SG", {
    day: "2-digit", month: "short", year: "numeric",
  });
}

// Show "M"/"F" as Male/Female when grouping by gender
function formatGroup(label) {
  if (label === "M") return "Male";
  if (label === "F") return "Female";
  return label;
}

function clearTable() {
  const tbody = document.getElementById("summaryTableBody");
  const countEl = document.getElementById("resultCount");
  countEl.textContent = "No data loaded";
  tbody.innerHTML = `
    <tr>
      <td colspan="10" class="table-placeholder">
        <div class="placeholder-content">
          <div class="placeholder-icon">📊</div>
          <p>Use the filters above and click <strong>Search</strong> to load data.</p>
        </div>
      </td>
    </tr>`;

  // Reset stat cards
  ["statTotalOrders", "statTotalRevenue", "statTotalCustomers", "statAvgOrder"]
    .forEach((id) => {
      document.getElementById(id).textContent = "–";
    });
}

function resetFilters() {
  const today = new Date();
  const sixMonthsAgo = new Date();
  sixMonthsAgo.setMonth(today.getMonth() - 6);

  document.getElementById("startDate").value = formatDate(sixMonthsAgo);
  document.getElementById("endDate").value = formatDate(today);
  document.getElementById("productCategory").value = "";
  document.getElementById("sortBy").value = "order_date";
  document.getElementById("genderFilter").value = "";
  document.getElementById("statusFilter").value = "";
  document.getElementById("ageGroupFilter").value = "";
  document.getElementById("groupBy").value = "none";

  clearTable();
  document.getElementById("message").className = "message hidden";
}

// =============================================================
// TODO: Implement this function to export the table as CSV
// This function should:
// 1. Read the table rows from the HTML table
// 2. Convert the rows to CSV format
// 3. Trigger a file download
// =============================================================
function exportCSV() {
  const table = document.getElementById("summaryTable");
  const msgEl = document.getElementById("message");

  // Nothing to export until a search has been done
  if (table.querySelector(".table-placeholder")) {
    showMessage(msgEl, "Please search first, then export.", "error");
    return;
  }

  // 1. Read every row (headings + data) from the HTML table
  // 2. Turn each row into one CSV line: "cell","cell",...
  //    (quotes stop commas inside a cell from splitting it)
  const lines = [];
  table.querySelectorAll("tr").forEach((tr) => {
    const cells = [...tr.querySelectorAll("th, td")].map(
      (cell) => `"${cell.innerText.trim().replace(/"/g, '""')}"`
    );
    lines.push(cells.join(","));
  });

  // 3. Trigger a file download
  const blob = new Blob([lines.join("\n")], { type: "text/csv" });
  const link = document.createElement("a");
  link.href = URL.createObjectURL(blob);
  link.download = "sales_order_summary.csv";
  link.click();
}

function showMessage(el, msg, type) {
  el.textContent = msg;
  el.className = `message ${type}`;
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}