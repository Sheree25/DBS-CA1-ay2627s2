const express = require("express");
const router = express.Router();

const commentController = require("../controllers/commentController");
const { verifyToken } = require("../middleware/auth");

// Create a new comment or reply
// POST /api/comment/create
router.post("/create", verifyToken, commentController.createComment);
// Get all comments under one review
// GET /api/comment/retrieve/:reviewId
router.get("/retrieve/:reviewId", verifyToken, commentController.getComments);
// Delete the logged-in member's comment
// DELETE /api/comment/delete
router.delete("/delete", verifyToken, commentController.deleteComment);

module.exports = router;