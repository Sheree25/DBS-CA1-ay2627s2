const express = require("express");
const router = express.Router();

const commentController = require("../controllers/commentController");
const { verifyToken } = require("../middleware/auth");

// Create a new comment or reply
// POST /api/comment/create
router.post("/create", verifyToken, commentController.createComment);

module.exports = router;