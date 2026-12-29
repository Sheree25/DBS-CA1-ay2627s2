// Update Review page
// Sends the form to PUT /api/review/update.
// No validation here: update_review in the database checks everything
// (review exists, you are the author, rating 1-5, text not empty,
// and something has actually changed).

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
  const form = document.getElementById("updateReviewForm");
  const reviewIdInput = document.getElementById("reviewId");
  const ratingInput = document.getElementById("rating");
  const reviewTextInput = document.getElementById("reviewText");

  //////////////////////////////////////////////////////
  // 2) PRE-FILL THE REVIEW
  // - The My Reviews page saves the id when "Update" is clicked
  // - Load the current rating and text so the member edits
  //   from what is already there
  //////////////////////////////////////////////////////
  const reviewId = localStorage.getItem("selectedReviewId");
  if (reviewId) {
    reviewIdInput.value = reviewId;
    loadCurrentReview(token, reviewId);
  }

  // If the member types a different id, load that review instead
  reviewIdInput.addEventListener("change", () => {
    loadCurrentReview(token, reviewIdInput.value);
  });

  //////////////////////////////////////////////////////
  // 3) SUBMIT FORM
  // - Send the changes to the backend
  // - Show the success or error message that comes back
  //////////////////////////////////////////////////////
  form.addEventListener("submit", async (event) => {
    event.preventDefault(); // stop the page from reloading

    const data = {
      reviewId: reviewIdInput.value || null,
      rating: ratingInput.value || null,
      reviewText: reviewTextInput.value,
    };

    try {
      const res = await fetch("/api/review/update", {
        method: "PUT",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify(data),
      });
      const result = await res.json();

      if (result.success) {
        showMessage(result.message, "success");
      } else {
        showMessage(result.message, "error");
      }
    } catch (err) {
      showMessage("Failed to update review. Please try again.", "error");
    }
  });
});

//////////////////////////////////////////////////////
// 4) LOAD CURRENT RATING AND TEXT
// - Uses the same API as the My Reviews page, then picks
//   out the review with this id
//////////////////////////////////////////////////////
async function loadCurrentReview(token, reviewId) {
  const ratingInput = document.getElementById("rating");
  const reviewTextInput = document.getElementById("reviewText");

  try {
    const res = await fetch("/api/review/retrieve/all", {
      headers: { Authorization: `Bearer ${token}` },
    });
    const result = await res.json();
    if (!result.success) return;

    const review = result.reviews.find((r) => r.reviewId === Number(reviewId));
    if (review) {
      ratingInput.value = review.rating;
      reviewTextInput.value = review.reviewText;
    } else {
      // not one of this member's reviews: leave the form empty
      ratingInput.value = "";
      reviewTextInput.value = "";
    }
  } catch (err) {
    console.error("Error loading review:", err);
  }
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