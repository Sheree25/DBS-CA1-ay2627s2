const express = require("express");
const router = express.Router();

const adminController = require("../controllers/adminController");
const { verifyToken, verifyAdmin } = require("../middleware/auth");

// Sales order summary for the admin dashboard (admins only)
// GET /api/admin/dashboard/salesOrderSummary
router.get("/dashboard/salesOrderSummary", verifyToken, verifyAdmin, adminController.getSaleOrderSummary);

module.exports = router;