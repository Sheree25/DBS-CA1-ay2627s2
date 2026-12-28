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
    member_id: req.user.id,
    product_id: req.body.productId,
    rating: req.body.rating,
    review_text: req.body.reviewText,
  };

  try {
    const result = await reviewModel.createReview(data);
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
    review_id: req.body.reviewId,
    member_id: req.user.id,
    rating: req.body.rating,
    review_text: req.body.reviewText,
  };

  try {
    await reviewModel.updateReview(data);
    res.json({ success: true, message: "Review updated successfully." });
  } catch (err) {
    console.error("Error updateReview:", err);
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
    review_id: req.body.reviewId,
    member_id: req.user.id,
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
    member_id: req.user.id,
  };

  try {
    const reviews = await reviewModel.getReviews(data);
    res.json({ success: true, reviews });
  } catch (err) {
    console.error("Error getReviews:", err);
    res.status(400).json({ success: false, message: err.message });
  }
};

module.exports = { createReview, updateReview, deleteReview, getReviews };