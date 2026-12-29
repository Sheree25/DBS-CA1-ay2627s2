// Delete Review page
// Sends the review id to DELETE /api/review/delete.
// No validation here: delete_review in the database checks
// the review exists and that you are the author, then deletes
// the review and all its comments.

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
    reviewIdInput.value = reviewId;
    loadReviewDetails(token, reviewId);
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

    const data = {
      reviewId: reviewIdInput.value || null,
    };

    try {
      const res = await fetch("/api/review/delete", {
        method: "DELETE",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify(data),
      });
      const result = await res.json();

      if (result.success) {
        showMessage(result.message, "success");
        localStorage.removeItem("selectedReviewId"); // it no longer exists
        reviewIdInput.value = "";
        document.getElementById("reviewDetails").className = "review-details hidden";
      } else {
        showMessage(result.message, "error");
      }
    } catch (err) {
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
    const res = await fetch("/api/review/retrieve/all", {
      headers: { Authorization: `Bearer ${token}` },
    });
    const result = await res.json();
    if (!result.success) return;

    const review = result.reviews.find((r) => r.reviewId === Number(reviewId));
    if (review) {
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
  div.textContent = text;
  return div.innerHTML;
}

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