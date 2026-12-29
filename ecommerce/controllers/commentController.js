const commentModel = require("../models/commentModel");

/**
 * Controller: Create a new comment or reply
 * POST /api/comment/create
 * Body: { reviewId, parentCommentId, commentText }
 * - parentCommentId is null for a normal comment,
 *   or the id of the comment being replied to
 */
const createComment = async (req, res) => {
  // member_id comes from the login token (set by verifyToken)
  const data = {
    member_id: req.user.id,
    review_id: req.body.reviewId,
    parent_comment_id: req.body.parentCommentId || null,
    comment_text: req.body.commentText,
  };

  try {
    const result = await commentModel.createComment(data);
    res.status(201).json({
      success: true,
      message: "Comment posted successfully.",
      commentId: result.pCommentId,
    });
  } catch (err) {
    console.error("Error createComment:", err);
    // The message comes from RAISE EXCEPTION in the stored procedure
    res.status(400).json({ success: false, message: err.message });
  }
};

/**
 * Controller: Get all comments under one review
 * GET /api/comment/retrieve/:reviewId
 */
const getComments = async (req, res) => {
  const data = {
    review_id: req.params.reviewId,
  };

  try {
    const comments = await commentModel.getComments(data);
    res.json({ success: true, comments });
  } catch (err) {
    console.error("Error getComments:", err);
    res.status(400).json({ success: false, message: err.message });
  }
};

/**
 * Controller: Delete a comment
 * DELETE /api/comment/delete
 * Body: { commentId }
 */
const deleteComment = async (req, res) => {
  // The procedure checks that member_id is the author of the comment
  const data = {
    comment_id: req.body.commentId,
    member_id: req.user.id,
  };

  try {
    await commentModel.deleteComment(data);
    res.json({ success: true, message: "Comment deleted successfully." });
  } catch (err) {
    console.error("Error deleteComment:", err);
    res.status(400).json({ success: false, message: err.message });
  }
};

module.exports = { createComment, getComments, deleteComment };