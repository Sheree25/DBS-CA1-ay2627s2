// Create Review page
// Sends the form to POST /api/review/create.
// No validation here: create_review in the database checks everything
// and its error message is shown on the page.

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
  // 1) DOM ELEMENTS
  //////////////////////////////////////////////////////
  const pageTitle = document.getElementById("pageTitle");
  const form = document.getElementById("createReviewForm");
  const productIdInput = document.getElementById("productId");
  const ratingInput = document.getElementById("rating");
  const reviewTextInput = document.getElementById("reviewText");

  //////////////////////////////////////////////////////
  // 2) PRE-FILL PRODUCT
  // - The products page saves the chosen product when
  //   "Write a Review" is clicked
  //////////////////////////////////////////////////////
  const productId = localStorage.getItem("selectedProductId");
  const productName = localStorage.getItem("selectedProductName");
  if (productId) {
    productIdInput.value = productId;
  }
  if (productName) {
    pageTitle.textContent = `Create Review for ${productName}`;
  }

  //////////////////////////////////////////////////////
  // 3) SUBMIT FORM
  // - Send the review to the backend
  // - Show the success or error message that comes back
  //////////////////////////////////////////////////////
  form.addEventListener("submit", async (event) => {
    event.preventDefault(); // stop the page from reloading

    const data = {
      productId: productIdInput.value || null,
      rating: ratingInput.value || null,
      reviewText: reviewTextInput.value,
    };

    try {
      const res = await fetch("/api/review/create", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify(data),
      });
      const result = await res.json();

      if (result.success) {
        showMessage(result.message, "success");
        form.reset();
        productIdInput.value = productId || "";
      } else {
        showMessage(result.message, "error");
      }
    } catch (err) {
      showMessage("Failed to create review. Please try again.", "error");
    }
  });
});

// Show a green (success) or red (error) message box
function showMessage(msg, type) {
  const el = document.getElementById("message");
  el.textContent = msg;
  el.className = `message ${type}`;
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}