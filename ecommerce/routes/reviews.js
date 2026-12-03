const express = require("express");
const router = express.Router();
const reviewController = require("../controllers/reviewController");
const { verifyToken } = require("../middleware/auth");

// Only logged-in members can create a review
router.post("/create", verifyToken, reviewController.createReview);

module.exports = router;