// Express router: groups the review URLs together
const express = require("express");
const router = express.Router();

// The controller functions that handle each URL
const reviewController = require("../controllers/reviewController");
// verifyToken = only logged-in members can use these URLs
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

// Get all reviews of the logged-in member
// GET /api/review/retrieve/all
router.get("/retrieve/all", verifyToken, reviewController.getReviews);

// app.js uses this router under /api/review
module.exports = router;
