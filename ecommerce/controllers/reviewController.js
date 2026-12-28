const reviewModel = require("../models/reviewModel");

// POST /api/review/create
// Body: { productId, rating, reviewText }
const createReview = async (req, res) => {
  const { productId, rating, reviewText } = req.body;
  try {
    // req.user.id comes from the login token (set by verifyToken),
    // so a member can only create reviews as themselves.
    const result = await reviewModel.createReview(req.user.id, productId, rating, reviewText);
    res.status(201).json({
      success: true,
      message: "Review created successfully.",
      reviewId: result.pReviewId,
    });
  } catch (err) {
    console.error(err);
    // The message comes from RAISE EXCEPTION in the stored procedure
    res.status(400).json({ success: false, message: err.message });
  }
};

// NEW
// PUT /api/review/update
// Body: { reviewId, rating, reviewText }
const updateReview = async (req, res) => {
  const { reviewId, rating, reviewText } = req.body;
  try {
    // req.user.id is the logged-in member; the procedure checks
    // that this member is the one who wrote the review.
    await reviewModel.updateReview(reviewId, req.user.id, rating, reviewText);
    res.json({ success: true, message: "Review updated successfully." });
  } catch (err) {
    console.error(err);
    res.status(400).json({ success: false, message: err.message });
  }
};

module.exports = { createReview, updateReview };