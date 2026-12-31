const { query } = require("../config/database");

// Get the sales order summary for the admin dashboard
// Calls the get_sale_order_summary function (a FUNCTION, so we use SELECT)
// All filtering, grouping, totals and sorting are done inside the function.
const getSaleOrderSummary = async (data) => {
  const SQLSTATEMENT = `
    SELECT * FROM get_sale_order_summary($1, $2, $3, $4, $5, $6, $7, $8);
  `;
  const VALUES = [
    data.start_date,
    data.end_date,
    data.product_type,
    data.gender,
    data.status,
    data.age_group,
    data.group_by,
    data.sort_by,
  ];

  const result = await query(SQLSTATEMENT, VALUES);
  return result.rows;
};

module.exports = { getSaleOrderSummary };