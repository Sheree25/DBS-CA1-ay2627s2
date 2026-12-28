// My Reviews page
// Gets the logged-in member's reviews from GET /api/review/retrieve/all
// and shows each one with Update / Delete buttons.

document.addEventListener("DOMContentLoaded", () => {
  //////////////////////////////////////////////////////
  // 0) AUTH GUARD
  // - Only logged-in members can use this page
  //////////////////////////////////////////////////////
  const token = localStorage.getItem("token");
  if (!token) {
    window.location.href = "/auth/login";
    return;
  }
  const username = localStorage.getItem("username") || "User";
  document.getElementById("navUsername").textContent = username;

  //////////////////////////////////////////////////////
  // 1) LOAD REVIEWS
  //////////////////////////////////////////////////////
  loadReviews(token);
});

//////////////////////////////////////////////////////
// 2) FETCH REVIEWS FROM BACKEND
//////////////////////////////////////////////////////
async function loadReviews(token) {
  try {
    const res = await fetch("/api/review/retrieve/all", {
      headers: { Authorization: `Bearer ${token}` },
    });
    const result = await res.json();

    if (result.success) {
      renderReviews(result.reviews);
    } else {
      showMessage(result.message, "error");
    }
  } catch (err) {
    showMessage("Failed to load reviews. Please try again.", "error");
  }
}

//////////////////////////////////////////////////////
// 3) DISPLAY REVIEWS
// - One card per review: id, product, stars, text,
//   last updated, and Update / Delete buttons
//////////////////////////////////////////////////////
function renderReviews(reviews) {
  const list = document.getElementById("reviewList");

  if (reviews.length === 0) {
    list.innerHTML = `
      <div class="empty-state">
        You have not written any reviews yet.
        Go to <a href="/product/retrieve">Products</a> to write one.
      </div>`;
    return;
  }

  list.innerHTML = reviews.map((r) => `
    <div class="review-card">
      <h3>Review ID: ${r.reviewId}</h3>
      <p><span class="label">Product Name:</span> ${escapeHtml(r.productName)}</p>
      <p><span class="label">Rating:</span> <span class="stars">${"★".repeat(r.rating)}</span></p>
      <p><span class="label">Review Text:</span> ${escapeHtml(r.reviewText)}</p>
      <p><span class="label">Last Updated:</span> ${new Date(r.updatedAt).toLocaleString()}</p>
      <div class="review-actions">
        <button class="btn-secondary" onclick="goToUpdate(${r.reviewId})">Update</button>
        <button class="btn-danger" onclick="goToDelete(${r.reviewId})">Delete</button>
      </div>
    </div>
  `).join("");
}

//////////////////////////////////////////////////////
// 4) BUTTONS
// - Save the chosen review id so the next page can fill it in
//////////////////////////////////////////////////////
function goToUpdate(reviewId) {
  localStorage.setItem("selectedReviewId", reviewId);
  window.location.href = "/review/update";
}

function goToDelete(reviewId) {
  localStorage.setItem("selectedReviewId", reviewId);
  window.location.href = "/review/delete";
}

//////////////////////////////////////////////////////
// 5) HELPERS
//////////////////////////////////////////////////////

// Stop text typed by users from being run as HTML
function escapeHtml(text) {
  const div = document.createElement("div");
  div.textContent = text;
  return div.innerHTML;
}

function showMessage(msg, type) {
  const el = document.getElementById("message");
  el.textContent = msg;
  el.className = `message ${type}`;
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}