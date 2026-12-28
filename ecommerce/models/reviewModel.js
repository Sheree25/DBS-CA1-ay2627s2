const { query } = require("../config/database");

// Calls the create_review stored procedure in PostgreSQL.
// All validation happens inside the procedure, not here.
const createReview = async (memberId, productId, rating, reviewText) => {
  const result = await query(
    "CALL create_review($1, $2, $3, $4, NULL)",
    [memberId, productId, rating, reviewText]
  );
  return result.rows[0]; // { pReviewId: <new id> }
};

// NEW: Calls the update_review stored procedure.
const updateReview = async (reviewId, memberId, rating, reviewText) => {
  await query(
    "CALL update_review($1, $2, $3, $4)",
    [reviewId, memberId, rating, reviewText]
  );
};

module.exports = { createReview, updateReview };