// Express router for the admin URLs
const express = require("express");
const router = express.Router();

// The controller function that handles the dashboard
const adminController = require("../controllers/adminController");
// verifyToken = must be logged in, verifyAdmin = must be an admin
const { verifyToken, verifyAdmin } = require("../middleware/auth");

// Sales order summary for the admin dashboard (admins only)
// GET /api/admin/dashboard/salesOrderSummary
router.get("/dashboard/salesOrderSummary", verifyToken, verifyAdmin, adminController.getSaleOrderSummary);

// app.js uses this router under /api/admin
module.exports = router;
