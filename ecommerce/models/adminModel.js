// Get the query() helper that sends SQL to the PostgreSQL database
const { query } = require("../config/database");

// Get the sales order summary for the admin dashboard
// Calls the get_sale_order_summary function (a FUNCTION, so we use SELECT)
// All filtering, grouping, totals and sorting are done inside the function.
const getSaleOrderSummary = async (data) => {
  // 8 placeholders, one for each parameter of the function
  const SQLSTATEMENT = `
    SELECT * FROM get_sale_order_summary($1, $2, $3, $4, $5, $6, $7, $8);
  `;
  // The values for $1 to $8, in the same order as the function's parameters
  const VALUES = [
    data.start_date,    // $1 orders from this date
    data.end_date,      // $2 orders up to this date
    data.product_type,  // $3 product category
    data.gender,        // $4 'M' or 'F'
    data.status,        // $5 order status
    data.age_group,     // $6 age group
    data.group_by,      // $7 how to group the rows
    data.sort_by,       // $8 how to sort the rows
  ];

  const result = await query(SQLSTATEMENT, VALUES);
  return result.rows; // the rows for the table (or one totals row)
};

// Let the controller use this function
module.exports = { getSaleOrderSummary };
