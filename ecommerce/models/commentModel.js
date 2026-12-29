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

module.exports = { createComment };