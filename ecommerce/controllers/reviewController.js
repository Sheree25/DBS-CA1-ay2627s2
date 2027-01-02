// The model has the functions that run the SQL for reviews
const reviewModel = require("../models/reviewModel");

/**
 * Controller: Create a new review
 * POST /api/review/create
 * Body: { productId, rating, reviewText }
 */
const createReview = async (req, res) => {
  // member_id comes from the login token (set by verifyToken),
  // so a member can only create reviews as themselves
  const data = {
    member_id: req.user.id,            // logged-in member
    product_id: req.body.productId,    // from the form
    rating: req.body.rating,           // from the form
    review_text: req.body.reviewText,  // from the form
  };

  try {
    // Ask the model to run create_review
    const result = await reviewModel.createReview(data);
    // 201 = created. Send back a success message and the new id.
    res.status(201).json({
      success: true,
      message: "Review created successfully.",
      reviewId: result.pReviewId,
    });
  } catch (err) {
    console.error("Error createReview:", err);
    // The message comes from RAISE EXCEPTION in the stored procedure
    res.status(400).json({ success: false, message: err.message });
  }
};

/**
 * Controller: Update an existing review
 * PUT /api/review/update
 * Body: { reviewId, rating, reviewText }
 */
const updateReview = async (req, res) => {
  // The procedure checks that member_id is the author of the review
  const data = {
    review_id: req.body.reviewId,      // which review
    member_id: req.user.id,            // logged-in member
    rating: req.body.rating,           // new rating
    review_text: req.body.reviewText,  // new text
  };

  try {
    await reviewModel.updateReview(data);
    // No error = updated
    res.json({ success: true, message: "Review updated successfully." });
  } catch (err) {
    console.error("Error updateReview:", err);
    // e.g. "No changes made..." or "You can only update your own reviews."
    res.status(400).json({ success: false, message: err.message });
  }
};

/**
 * Controller: Delete a review (and all its comments)
 * DELETE /api/review/delete
 * Body: { reviewId }
 */
const deleteReview = async (req, res) => {
  // The procedure checks that member_id is the author of the review
  const data = {
    review_id: req.body.reviewId,  // which review
    member_id: req.user.id,        // logged-in member
  };

  try {
    await reviewModel.deleteReview(data);
    res.json({ success: true, message: "Review deleted successfully." });
  } catch (err) {
    console.error("Error deleteReview:", err);
    res.status(400).json({ success: false, message: err.message });
  }
};

/**
 * Controller: Get all reviews of the logged-in member
 * GET /api/review/retrieve/all
 */
const getReviews = async (req, res) => {
  const data = {
    member_id: req.user.id, // only the logged-in member's own reviews
  };

  try {
    const reviews = await reviewModel.getReviews(data);
    // Send the list of reviews to the page
    res.json({ success: true, reviews });
  } catch (err) {
    console.error("Error getReviews:", err);
    res.status(400).json({ success: false, message: err.message });
  }
};

// Let the routes use these 4 functions
module.exports = { createReview, updateReview, deleteReview, getReviews };
