// The model has the function that runs get_sale_order_summary
const adminModel = require("../models/adminModel");

/**
 * Controller: Get the sales order summary
 * GET /api/admin/dashboard/salesOrderSummary
 * Query: ?startDate=&endDate=&productType=&gender=&status=&ageGroup=&groupBy=&sortBy=
 * - Empty filters are sent as null, which the function treats as "all"
 * - Returns the table rows AND the totals for the stat cards
 *   (both calculated by get_sale_order_summary in the database)
 */
const getSaleOrderSummary = async (req, res) => {
  // req.query = the values after ? in the URL.
  // "|| null" turns an empty filter into null (= show all).
  const data = {
    start_date: req.query.startDate || null,
    end_date: req.query.endDate || null,
    product_type: req.query.productType || null,
    gender: req.query.gender || null,
    status: req.query.status || null,
    age_group: req.query.ageGroup || null,
    group_by: req.query.groupBy || "none",       // default: no grouping
    sort_by: req.query.sortBy || "order_date",   // default: latest order first
  };

  try {
    // 1st call: the rows for the table (detail or grouped)
    const rows = await adminModel.getSaleOrderSummary(data);

    // 2nd call: same filters, grouped as 'overall' -> one row of totals
    const totalsRows = await adminModel.getSaleOrderSummary({ ...data, group_by: "overall" });

    // Send both to the page
    res.json({
      success: true,
      data: rows,
      totals: totalsRows[0] || null, // null when no orders match
    });
  } catch (err) {
    console.error("Error getSaleOrderSummary:", err);
    // The message comes from RAISE EXCEPTION in the function
    res.status(400).json({ success: false, message: err.message });
  }
};

// Let the route use this function
module.exports = { getSaleOrderSummary };
