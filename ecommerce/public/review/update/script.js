// Update Review page
// Sends the form to PUT /api/review/update.
// No validation here: update_review in the database checks everything
// (review exists, you are the author, rating 1-5, text not empty,
// and something has actually changed).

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
    reviewIdInput.value = reviewId;        // fill in the Review Id box
    loadCurrentReview(token, reviewId);    // fill in the rating and text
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

    // Read the form ("|| null" sends empty boxes as null)
    const data = {
      reviewId: reviewIdInput.value || null,
      rating: ratingInput.value || null,
      reviewText: reviewTextInput.value,
    };

    try {
      // PUT = update. Send the data as JSON with the login token.
      const res = await fetch("/api/review/update", {
        method: "PUT",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify(data),
      });
      const result = await res.json(); // { success, message }

      if (result.success) {
        showMessage(result.message, "success"); // green
      } else {
        // red, e.g. "No changes made. Please change the rating or the review text."
        showMessage(result.message, "error");
      }
    } catch (err) {
      // The server could not be reached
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
    // Get all of this member's reviews
    const res = await fetch("/api/review/retrieve/all", {
      headers: { Authorization: `Bearer ${token}` },
    });
    const result = await res.json();
    if (!result.success) return;

    // Find the one with this id (the input gives text, so turn it into a number)
    const review = result.reviews.find((r) => r.reviewId === Number(reviewId));
    if (review) {
      ratingInput.value = review.rating;          // select the current rating
      reviewTextInput.value = review.reviewText;  // show the current text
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

// Logout button: clear the saved login and go to the login page
function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}
