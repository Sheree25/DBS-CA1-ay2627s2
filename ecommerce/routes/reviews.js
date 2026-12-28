const express = require("express");
const router = express.Router();

const reviewController = require("../controllers/reviewController");
const { verifyToken } = require("../middleware/auth");

// Create a new review
// POST /api/review/create
router.post("/create", verifyToken, reviewController.createReview);

// Update the logged-in member's review
// PUT /api/review/update
router.put("/update", verifyToken, reviewController.updateReview);

// Delete the logged-in member's review (and its comments)
// DELETE /api/review/delete
router.delete("/delete", verifyToken, reviewController.deleteReview);

module.exports = router;