// Express router: groups the comment URLs together
const express = require("express");
const router = express.Router();

// The controller functions that handle each URL
const commentController = require("../controllers/commentController");
// verifyToken = only logged-in members can use these URLs
const { verifyToken } = require("../middleware/auth");

// Create a new comment or reply
// POST /api/comment/create
router.post("/create", verifyToken, commentController.createComment);
// Get all comments under one review
// GET /api/comment/retrieve/:reviewId   (:reviewId = a number in the URL)
router.get("/retrieve/:reviewId", verifyToken, commentController.getComments);
// Delete the logged-in member's comment
// DELETE /api/comment/delete
router.delete("/delete", verifyToken, commentController.deleteComment);

// app.js uses this router under /api/comment
module.exports = router;
