// Create Review page
// Sends the form to POST /api/review/create.
// No validation here: create_review in the database checks everything
// and its error message is shown on the page.

// Runs once the page has finished loading
document.addEventListener("DOMContentLoaded", () => {
  //////////////////////////////////////////////////////
  // 0) AUTH GUARD
  // - Only logged-in members can use this page
  //////////////////////////////////////////////////////
  const token = localStorage.getItem("token"); // saved when the member logged in
  if (!token) {
    // not logged in -> go to the login page
    window.location.href = "/auth/login";
    return;
  }
  // Show "Welcome, <username>" in the top bar
  const username = localStorage.getItem("username") || "User";
  document.getElementById("navUsername").textContent = username;

  //////////////////////////////////////////////////////
  // 1) DOM ELEMENTS
  // - Get the parts of the page we need to read or change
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
    productIdInput.value = productId; // fill in the Product Id box
  }
  if (productName) {
    // e.g. "Create Review for HydroMax Classic 500ml"
    pageTitle.textContent = `Create Review for ${productName}`;
  }

  //////////////////////////////////////////////////////
  // 3) SUBMIT FORM
  // - Send the review to the backend
  // - Show the success or error message that comes back
  //////////////////////////////////////////////////////
  form.addEventListener("submit", async (event) => {
    event.preventDefault(); // stop the page from reloading

    // Read what the member entered ("|| null" sends empty boxes as null)
    const data = {
      productId: productIdInput.value || null,
      rating: ratingInput.value || null,
      reviewText: reviewTextInput.value,
    };

    try {
      // Send the data to the backend as JSON, with the login token
      const res = await fetch("/api/review/create", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify(data),
      });
      const result = await res.json(); // { success, message }

      if (result.success) {
        // Green message, then clear the form (but keep the product id)
        showMessage(result.message, "success");
        form.reset();
        productIdInput.value = productId || "";
      } else {
        // Red message from the stored procedure, e.g. "already reviewed"
        showMessage(result.message, "error");
      }
    } catch (err) {
      // The server could not be reached
      showMessage("Failed to create review. Please try again.", "error");
    }
  });
});

// Show a green (success) or red (error) message box
function showMessage(msg, type) {
  const el = document.getElementById("message");
  el.textContent = msg;
  el.className = `message ${type}`; // the CSS colours it by type
}

// Logout button: clear the saved login and go to the login page
function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}
