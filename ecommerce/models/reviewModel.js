// Get the query() helper that sends SQL to the PostgreSQL database
const { query } = require("../config/database");

// Create a new review
// Calls the create_review stored procedure (all validation is done inside it)
const createReview = async (data) => {
  // CALL runs a procedure. $1-$4 are placeholders for the values below.
  // The last NULL is the OUT parameter: it gives back the new review id.
  const SQLSTATEMENT = `
    CALL create_review($1, $2, $3, $4, NULL);
  `;
  // Values for $1, $2, $3, $4 (same order as the procedure's parameters)
  const VALUES = [data.member_id, data.product_id, data.rating, data.review_text];

  // Run the SQL. If the procedure raises an error, it is thrown to the controller.
  const result = await query(SQLSTATEMENT, VALUES);
  return result.rows[0]; // { pReviewId: <new review id> }
};

// Update an existing review (only the author can update it)
// Calls the update_review stored procedure
const updateReview = async (data) => {
  const SQLSTATEMENT = `
    CALL update_review($1, $2, $3, $4);
  `;
  // $1 = which review, $2 = who is asking, $3 = new rating, $4 = new text
  const VALUES = [data.review_id, data.member_id, data.rating, data.review_text];

  // Nothing to return: success just means no error was raised
  await query(SQLSTATEMENT, VALUES);
};

// Delete a review and all its comments (only the author can delete it)
// Calls the delete_review stored procedure
const deleteReview = async (data) => {
  const SQLSTATEMENT = `
    CALL delete_review($1, $2);
  `;
  // $1 = which review, $2 = who is asking
  const VALUES = [data.review_id, data.member_id];

  await query(SQLSTATEMENT, VALUES);
};

// Get all reviews written by one member
// Calls the get_reviews function (a FUNCTION, so we use SELECT not CALL)
const getReviews = async (data) => {
  const SQLSTATEMENT = `
    SELECT * FROM get_reviews($1);
  `;
  // $1 = the member whose reviews we want
  const VALUES = [data.member_id];

  const result = await query(SQLSTATEMENT, VALUES);
  return result.rows; // one row per review
};

// Let the controller use these 4 functions
module.exports = { createReview, updateReview, deleteReview, getReviews };
