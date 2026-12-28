const express = require("express");
const router = express.Router();
const reviewController = require("../controllers/reviewController");
const { verifyToken } = require("../middleware/auth");

// Only logged-in members can use these
router.post("/create", verifyToken, reviewController.createReview);
router.put("/update", verifyToken, reviewController.updateReview); // NEW

module.exports = router;