// All products from the API, kept so the search/filter can reuse them
let allProducts = [];

// Runs once the page has finished loading
document.addEventListener("DOMContentLoaded", () => {
  const username = localStorage.getItem("username") || "User";
  // Show "Welcome, <username>" in the top bar
  document.getElementById("navUsername").textContent = username;

  const token = localStorage.getItem("token");
  if (!token) {
    window.location.href = "/auth/login";
    return;
  }

  // /product/retrieve/?id=5 -> show ONE product with its reviews and comments
  // /product/retrieve/      -> show ALL products (the original grid)
  // Read ?id=... from the address bar (null if there is none)
  const productId = new URLSearchParams(window.location.search).get("id");
  if (productId) {
    loadProductDetail(productId);
  } else {
    loadProducts();
  }
});

// =============================================================
// Create a comment or a reply
// 1. Read the review ID and comment text from the form
// 2. Send a POST request to /api/comment/create
// 3. Display a success or error message
// - parentCommentId is null for a normal comment, or the id of
//   the comment being replied to
// - No validation here: create_comment in the database checks everything
// =============================================================
async function createComment(reviewId, parentCommentId) {
  const token = localStorage.getItem("token");

  // A reply uses the reply box under that comment; a normal comment
  // uses the box at the bottom of the review
  const textBox = parentCommentId
    ? document.getElementById(`replyText-${parentCommentId}`)
    : document.getElementById(`commentText-${reviewId}`);

  const data = {
    reviewId: reviewId,
    parentCommentId: parentCommentId,
    commentText: textBox.value,
  };

  try {
    const res = await fetch("/api/comment/create", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      // Send the comment to the backend as JSON, with the login token
      body: JSON.stringify(data),
    });
    const result = await res.json();

    if (result.success) {
      showCommentMessage(reviewId, result.message, "success");
      textBox.value = ""; // clear the box after posting
      loadComments(reviewId); // refresh the comments under this review
    } else {
      showCommentMessage(reviewId, result.message, "error");
    }
  } catch (err) {
    // The server could not be reached
    showCommentMessage(reviewId, "Failed to post comment. Please try again.", "error");
  }
}

// =============================================================
// Delete a comment
// 1. Read the comment ID (from the button that was clicked)
// 2. Send a DELETE request to /api/comment/delete
// 3. Display a success or error message
// - delete_comment in the database checks you are the author
// =============================================================
async function deleteComment(commentId, reviewId) {
  // Ask first; stop here if the member clicks Cancel
  if (!confirm("Delete this comment?")) return;

  const token = localStorage.getItem("token");

  try {
    const res = await fetch("/api/comment/delete", {
      method: "DELETE",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      // Send the comment id in the body, with the login token
      body: JSON.stringify({ commentId: commentId }),
    });
    const result = await res.json();

    if (result.success) {
      showCommentMessage(reviewId, result.message, "success");
      loadComments(reviewId); // refresh the comments under this review
    } else {
      showCommentMessage(reviewId, result.message, "error");
    }
  } catch (err) {
    // The server could not be reached
    showCommentMessage(reviewId, "Failed to delete comment. Please try again.", "error");
  }
}

// (starter code) Get ALL products for the products grid
async function loadProducts() {
  const token = localStorage.getItem("token");
  try {
    const res = await fetch("/api/product/retrieve/all", {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();
    if (data.success) {
      allProducts = data.products;
      renderProducts(allProducts);
    } else {
      showError(data.message);
    }
  } catch (err) {
    showError("Failed to load products. Please try again.");
  }
}

// (starter code) Draw the product cards
function renderProducts(products) {
  const grid = document.getElementById("productGrid");
  const countEl = document.getElementById("productCount");

  countEl.textContent = `Showing ${products.length} product${products.length !== 1 ? "s" : ""}`;

  if (products.length === 0) {
    grid.innerHTML = `
      <div class="no-results">
        <div class="no-results-icon">🔍</div>
        <h3>No products found</h3>
        <p>Try adjusting your search or filter.</p>
      </div>`;
    return;
  }

  grid.innerHTML = products.map((p) => {
    const stockClass = p.stockQuantity === 0 ? "out" : p.stockQuantity < 20 ? "low" : "";
    const stockLabel = p.stockQuantity === 0 ? "Out of Stock" : `${p.stockQuantity} in stock`;
    return `
      <div class="product-card">
        <div class="product-image-wrapper">
          <div class="product-image-placeholder">🍶</div>
          <span class="product-type-badge">${p.productType || "Bottle"}</span>
        </div>
        <div class="product-body">
          <div class="product-name">${p.name}</div>
          <div class="product-description">${p.description || "No description available."}</div>
          <div class="product-country">🌏 Made in ${p.country || "N/A"}</div>
          <div class="product-meta">
            <span class="product-price">S$${parseFloat(p.unitPrice).toFixed(2)}</span>
            <span class="product-stock ${stockClass}">${stockLabel}</span>
          </div>
          <button class="btn-review" onclick="goToReview(${p.id}, '${encodeURIComponent(p.name)}')">
            ✍️ Write a Review
          </button>
          <button class="btn-view" onclick="viewProduct(${p.id})">
            💬 View Reviews
          </button>
        </div>
      </div>`;
  }).join("");
}

// (starter code) Search box, category and sort on the products grid
function filterProducts() {
  const search = document.getElementById("searchInput").value.toLowerCase();
  const category = document.getElementById("categoryFilter").value;
  const sort = document.getElementById("sortFilter").value;

  let filtered = allProducts.filter((p) => {
    const matchSearch =
      p.name.toLowerCase().includes(search) ||
      (p.description && p.description.toLowerCase().includes(search));
    const matchCategory = !category || p.productType === category;
    return matchSearch && matchCategory;
  });

  if (sort === "price-asc") filtered.sort((a, b) => a.unitPrice - b.unitPrice);
  else if (sort === "price-desc") filtered.sort((a, b) => b.unitPrice - a.unitPrice);
  else if (sort === "name-asc") filtered.sort((a, b) => a.name.localeCompare(b.name));

  renderProducts(filtered);
}

//////////////////////////////////////////////////////
// SINGLE PRODUCT VIEW
// - Product details, every review for it, and the comments
//   (with nested replies) under each review
//////////////////////////////////////////////////////
// "View Reviews" button: open this page again with ?id=<product id>
function viewProduct(productId) {
  window.location.href = `/product/retrieve/?id=${productId}`; // reloads the page in single-product mode
}

// Get ONE product and its reviews, then draw them
async function loadProductDetail(productId) {
  const token = localStorage.getItem("token");

  // Hide the "all products" parts of the page
  document.getElementById("listView").classList.add("hidden");
  document.getElementById("productGrid").classList.add("hidden");
  document.querySelector(".page-header h1").textContent = "Retrieve Single Product";

  try {
    // Uses the existing product API: product details + its reviews
    const res = await fetch(`/api/product/retrieve/${productId}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();

    if (!data.success) {
      showError(data.message);
      return;
    }

    // Draw the product table and the reviews
    renderProductDetail(data.product, data.reviews);

    // Load the comments under each review
    data.reviews.forEach((r) => loadComments(r.id));
  } catch (err) {
    showError("Failed to load product. Please try again.");
  }
}

// Draw the product details table and each review (with its Comments box)
function renderProductDetail(p, reviews) {
  const detail = document.getElementById("detailView");
  // Show the single-product area of the page
  detail.classList.remove("hidden");

  // No reviews -> a message; otherwise one block per review.
  // Each review gets ids like commentList-5 so its comments can be found later.
  const reviewsHtml = reviews.length === 0
    ? `<div class="empty-state">No reviews for this product yet.</div>`
    : reviews.map((r) => `
        <div class="review-block">
          <p><span class="label">Member Username:</span> <strong>${escapeHtml(r.memberUsername)}</strong></p>
          <p><span class="label">Rating:</span> <span class="stars">${"★".repeat(r.rating)}</span></p>
          <p><span class="label">Review Text:</span> ${escapeHtml(r.reviewText)}</p>
          <p><span class="label">Last Updated:</span> ${new Date(r.updatedAt).toLocaleString()}</p>

          <!-- Comments box for this review -->
          <div class="comments-box">
            <h4>Comments</h4>
            <div id="commentMsg-${r.id}" class="message hidden"></div>
            <div id="commentList-${r.id}" class="comment-list">Loading comments...</div>

            <!-- New top-level comment -->
            <div class="comment-form">
              <textarea id="commentText-${r.id}" placeholder="Write a comment..."></textarea>
              <!-- "window." is needed: inside onclick, createComment would otherwise
                   run the browser's own document.createComment instead of ours -->
              <button class="btn-small" onclick="window.createComment(${r.id}, null)">Comment</button>
            </div>
          </div>
        </div>
      `).join("");

  // Put the product table (with the Image column), the title and the reviews on the page
  detail.innerHTML = `
    <a href="/product/retrieve/" class="back-link">← Back to all products</a>

    <table class="product-table">
      <tr>
        <th>Name</th><th>Description</th><th>Unit Price</th>
        <th>Country</th><th>Product Type</th><th>Image</th><th>Manufactured On</th>
      </tr>
      <tr>
        <td>${escapeHtml(p.name)}</td>
        <td>${escapeHtml(p.description || "")}</td>
        <td>S$${parseFloat(p.unitPrice).toFixed(2)}</td>
        <td>${escapeHtml(p.country || "")}</td>
        <td>${escapeHtml(p.productType || "")}</td>
        <td class="product-image-cell">🍶</td>
        <td>${p.manufacturedOn ? new Date(p.manufacturedOn).toLocaleString() : ""}</td>
      </tr>
    </table>

    <h2 class="reviews-title">Reviews For This Product</h2>
    ${reviewsHtml}
  `;
}

//////////////////////////////////////////////////////
// COMMENTS
//////////////////////////////////////////////////////

// Get the comments for one review and show them
async function loadComments(reviewId) {
  const token = localStorage.getItem("token");
  const list = document.getElementById(`commentList-${reviewId}`);

  try {
    // Ask the backend for this review's comments (runs get_comments)
    const res = await fetch(`/api/comment/retrieve/${reviewId}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const result = await res.json();

    if (!result.success) {
      // Error -> show the message instead of the list
      list.textContent = result.message;
      return;
    }

    if (result.comments.length === 0) {
      // No comments yet -> show a short message
      list.innerHTML = `<p class="no-comments">No comments yet.</p>`;
      return;
    }

    // Start with the top-level comments (parent = null);
    // renderReplies then places every reply under its parent
    list.innerHTML = renderReplies(result.comments, null, reviewId);
  } catch (err) {
    list.textContent = "Failed to load comments.";
  }
}

// Build the HTML for all comments whose parent is parentId.
// It calls itself for each comment's own replies, so replies
// can be nested as deep as they go.
function renderReplies(comments, parentId, reviewId) {
  // myId = the logged-in member; used to show Delete only on their own comments
  const myId = Number(localStorage.getItem("memberId"));
  // Only the comments whose parent is parentId (null = top-level comments)
  const children = comments.filter((c) => c.parentCommentId === parentId);

  // One block per comment. A deleted comment gets the "deleted" style and no
  // Reply/Delete buttons. renderReplies(...) inside it puts its replies underneath.
  return children.map((c) => `
    <div class="comment ${c.isDeleted ? "deleted" : ""}">
      <div class="comment-head">
        <strong>${escapeHtml(c.username)}</strong>
        <span class="comment-time">${new Date(c.createdAt).toLocaleString()}</span>
      </div>
      <div class="comment-text">${escapeHtml(c.commentText)}</div>

      ${c.isDeleted ? "" : `
        <div class="comment-actions">
          <button class="link-btn" onclick="toggleReplyForm(${c.commentId})">Reply</button>
          ${c.memberId === myId
            ? `<button class="link-btn danger" onclick="deleteComment(${c.commentId}, ${reviewId})">Delete</button>`
            : ""}
        </div>
        <div id="replyForm-${c.commentId}" class="comment-form hidden">
          <textarea id="replyText-${c.commentId}" placeholder="Write a reply..."></textarea>
          <button class="btn-small" onclick="window.createComment(${reviewId}, ${c.commentId})">Reply</button>
        </div>
      `}

      <!-- this comment's replies, indented underneath -->
      <div class="replies">${renderReplies(comments, c.commentId, reviewId)}</div>
    </div>
  `).join("");
}

// Show / hide the reply box under a comment
function toggleReplyForm(commentId) {
  document.getElementById(`replyForm-${commentId}`).classList.toggle("hidden");
}

// Show a message inside one review's comment box
function showCommentMessage(reviewId, msg, type) {
  const el = document.getElementById(`commentMsg-${reviewId}`);
  el.textContent = msg;
  el.className = `message ${type}`;
}

// Stop text typed by users from being run as HTML
function escapeHtml(text) {
  const div = document.createElement("div");
  div.textContent = text;
  return div.innerHTML;
}

// "Write a Review" button: remember the product, then open the create page
function goToReview(productId, productName) {
  localStorage.setItem("selectedProductId", productId);
  localStorage.setItem("selectedProductName", decodeURIComponent(productName));
  window.location.href = "/review/create";
}

// Logout button: clear the saved login and go to the login page
function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}

// Show a red error message at the top of the page
function showError(msg) {
  const el = document.getElementById("message");
  el.textContent = msg;
  el.className = "message error";
}