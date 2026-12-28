const { query } = require("../config/database");

// Create a new review
// Calls the create_review stored procedure (all validation is done inside it)
const createReview = async (data) => {
  const SQLSTATEMENT = `
    CALL create_review($1, $2, $3, $4, NULL);
  `;
  const VALUES = [data.member_id, data.product_id, data.rating, data.review_text];

  const result = await query(SQLSTATEMENT, VALUES);
  return result.rows[0]; // { pReviewId: <new review id> }
};

// Update an existing review (only the author can update it)
// Calls the update_review stored procedure
const updateReview = async (data) => {
  const SQLSTATEMENT = `
    CALL update_review($1, $2, $3, $4);
  `;
  const VALUES = [data.review_id, data.member_id, data.rating, data.review_text];

  await query(SQLSTATEMENT, VALUES);
};

// Delete a review and all its comments (only the author can delete it)
// Calls the delete_review stored procedure
const deleteReview = async (data) => {
  const SQLSTATEMENT = `
    CALL delete_review($1, $2);
  `;
  const VALUES = [data.review_id, data.member_id];

  await query(SQLSTATEMENT, VALUES);
};

module.exports = { createReview, updateReview, deleteReview };