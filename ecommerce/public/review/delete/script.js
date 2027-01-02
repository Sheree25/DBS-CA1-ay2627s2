// Delete Review page
// Sends the review id to DELETE /api/review/delete.
// No validation here: delete_review in the database checks
// the review exists and that you are the author, then deletes
// the review and all its comments.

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
  const form = document.getElementById("deleteReviewForm");
  const reviewIdInput = document.getElementById("reviewId");

  //////////////////////////////////////////////////////
  // 2) PRE-FILL THE REVIEW
  // - The My Reviews page saves the id when "Delete" is clicked
  // - Show the review's details so the member knows what
  //   they are deleting
  //////////////////////////////////////////////////////
  const reviewId = localStorage.getItem("selectedReviewId");
  if (reviewId) {
    reviewIdInput.value = reviewId;        // fill in the Review Id box
    loadReviewDetails(token, reviewId);    // show product, stars, text, date
  }

  // If the member types a different id, show that review instead
  reviewIdInput.addEventListener("change", () => {
    loadReviewDetails(token, reviewIdInput.value);
  });

  //////////////////////////////////////////////////////
  // 3) SUBMIT FORM
  // - Ask the backend to delete the review
  // - Show the success or error message that comes back
  //////////////////////////////////////////////////////
  form.addEventListener("submit", async (event) => {
    event.preventDefault(); // stop the page from reloading

    // Only the id is needed to delete
    const data = {
      reviewId: reviewIdInput.value || null,
    };

    try {
      // DELETE request with the id in the body and the login token
      const res = await fetch("/api/review/delete", {
        method: "DELETE",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify(data),
      });
      const result = await res.json(); // { success, message }

      if (result.success) {
        showMessage(result.message, "success");
        localStorage.removeItem("selectedReviewId"); // it no longer exists
        reviewIdInput.value = "";                    // clear the id box
        // hide the details box
        document.getElementById("reviewDetails").className = "review-details hidden";
      } else {
        // red, e.g. "You can only delete your own reviews."
        showMessage(result.message, "error");
      }
    } catch (err) {
      // The server could not be reached
      showMessage("Failed to delete review. Please try again.", "error");
    }
  });
});

//////////////////////////////////////////////////////
// 4) SHOW REVIEW DETAILS
// - Uses the same API as the My Reviews page, then picks
//   out the review with this id
//////////////////////////////////////////////////////
async function loadReviewDetails(token, reviewId) {
  const box = document.getElementById("reviewDetails");

  try {
    // Get all of this member's reviews
    const res = await fetch("/api/review/retrieve/all", {
      headers: { Authorization: `Bearer ${token}` },
    });
    const result = await res.json();
    if (!result.success) return;

    // Find the one with this id (the input gives text, so turn it into a number)
    const review = result.reviews.find((r) => r.reviewId === Number(reviewId));
    if (review) {
      // Fill the box with the review's details and show it
      box.innerHTML = `
        <p><span class="label">Product Name:</span> ${escapeHtml(review.productName)}</p>
        <p><span class="label">Rating:</span> <span class="stars">${"★".repeat(review.rating)}</span></p>
        <p><span class="label">Review Text:</span> ${escapeHtml(review.reviewText)}</p>
        <p><span class="label">Last Updated:</span> ${new Date(review.updatedAt).toLocaleString()}</p>
      `;
      box.className = "review-details";
    } else {
      // not one of this member's reviews: hide the details
      box.className = "review-details hidden";
    }
  } catch (err) {
    console.error("Error loading review:", err);
  }
}

// Stop text typed by users from being run as HTML
function escapeHtml(text) {
  const div = document.createElement("div");
  div.textContent = text;   // treat it as plain text
  return div.innerHTML;     // e.g. "<" comes back as "&lt;"
}

// Show a green (success) or red (error) message box
function showMessage(msg, type) {
  const el = document.getElementById("message");
  el.textContent = msg;
  el.className = `message ${type}`;
}

// Logout button: clear the saved login and go to the login page
function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}
