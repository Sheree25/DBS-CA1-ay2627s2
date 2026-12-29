const { query } = require("../config/database");

// Create a new comment, or a reply to another comment
// Calls the create_comment stored procedure (all validation is done inside it)
const createComment = async (data) => {
  const SQLSTATEMENT = `
    CALL create_comment($1, $2, $3, $4, NULL);
  `;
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
  const VALUES = [data.review_id];

  const result = await query(SQLSTATEMENT, VALUES);
  return result.rows;
};

module.exports = { createComment, getComments };