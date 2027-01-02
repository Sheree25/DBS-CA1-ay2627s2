// Get the query() helper that sends SQL to the PostgreSQL database
const { query } = require("../config/database");

// Create a new comment, or a reply to another comment
// Calls the create_comment stored procedure (all validation is done inside it)
const createComment = async (data) => {
  // CALL runs a procedure. The last NULL is the OUT parameter:
  // it gives back the new comment's id.
  const SQLSTATEMENT = `
    CALL create_comment($1, $2, $3, $4, NULL);
  `;
  // $1 = who, $2 = which review, $3 = parent comment (NULL = top-level), $4 = text
  const VALUES = [data.member_id, data.review_id, data.parent_comment_id, data.comment_text];

  const result = await query(SQLSTATEMENT, VALUES);
  return result.rows[0]; // { pCommentId: <new comment id> }
};

// Get all comments (and replies) under one review
// Calls the get_comments function (a FUNCTION, so we use SELECT not CALL)
const getComments = async (data) => {
  const SQLSTATEMENT = `
    SELECT * FROM get_comments($1);
  `;
  // $1 = the review whose comments we want
  const VALUES = [data.review_id];

  const result = await query(SQLSTATEMENT, VALUES);
  return result.rows; // every comment and reply, oldest first
};

// Delete a comment (only the author can delete it)
// Calls the delete_comment stored procedure
const deleteComment = async (data) => {
  const SQLSTATEMENT = `
    CALL delete_comment($1, $2);
  `;
  // $1 = which comment, $2 = who is asking
  const VALUES = [data.comment_id, data.member_id];

  await query(SQLSTATEMENT, VALUES);
};

// Let the controller use these 3 functions
module.exports = { createComment, getComments, deleteComment };
