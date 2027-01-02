// The model has the functions that run the SQL for comments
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
    member_id: req.user.id,                                // logged-in member
    review_id: req.body.reviewId,                          // which review
    parent_comment_id: req.body.parentCommentId || null,   // empty -> null (top-level)
    comment_text: req.body.commentText,                    // what was typed
  };

  try {
    // Ask the model to run create_comment
    const result = await commentModel.createComment(data);
    // 201 = created. Send back a success message and the new id.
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
    review_id: req.params.reviewId, // the number in the URL
  };

  try {
    const comments = await commentModel.getComments(data);
    // Send the list of comments to the page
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
    comment_id: req.body.commentId, // which comment
    member_id: req.user.id,         // logged-in member
  };

  try {
    await commentModel.deleteComment(data);
    res.json({ success: true, message: "Comment deleted successfully." });
  } catch (err) {
    console.error("Error deleteComment:", err);
    res.status(400).json({ success: false, message: err.message });
  }
};

// Let the routes use these 3 functions
module.exports = { createComment, getComments, deleteComment };
