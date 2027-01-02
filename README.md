# ST0525 DBS CA1 – HydroMax Shop (Reviews, Comments & Admin Dashboard)

An online shop for stainless steel bottles, extended with three new features:

1. **Review management** – members review products from their completed orders (create, view, update, delete).
2. **Comment management** – members comment on reviews and reply to comments, with nested replies shown on the product page.
3. **Admin dashboard** – administrators filter, sort, group and summarise sales data, and export it as CSV.

All validation and business rules are done inside **PostgreSQL stored procedures and functions**.
The Node.js back end and the HTML/JavaScript front end only pass data in and show the results or error messages.

---

## Prerequisites

- [Node.js](https://nodejs.org/) (v18 or later) and npm
- [PostgreSQL](https://www.postgresql.org/) (v16 or later) and pgAdmin 4
- The `ecommerce_restore.sql` backup file from BrightSpace (the starting database)

---

## Setup

### 1. Set up the database

1. In pgAdmin, create a database named **`ecommerce`**.
2. Restore it from **`ecommerce_restore.sql`** (right-click the database → **Restore...**).
   This creates the 5 original tables (`member`, `member_role`, `product`, `sale_order`, `sale_order_item`) with their data.
3. Open **`ecommerce/database/ca1_setup.sql`** in the pgAdmin Query Tool on the `ecommerce` database and run it (**F5**).
   This adds the new tables (`review`, `comment`) and all the stored procedures and functions.

> Running `ca1_setup.sql` again resets the `review` and `comment` tables (all reviews and comments are deleted).

### 2. Set up the application

1. Go into the `ecommerce` folder:
   ```
   cd ecommerce
   ```
2. Create a `.env` file in the `ecommerce` folder with your own database details:
   ```
   # Database Configuration
   DB_HOST=localhost
   DB_USER=postgres
   DB_PASSWORD=your_password
   DB_NAME=ecommerce
   DB_PORT=5432

   # Session Secret
   SESSION_SECRET=your-secret-key-here
   JWT_SECRET=your_jwt_secret_key
   JWT_EXPIRES_IN=24h

   # Server Configuration
   PORT=3000
   NODE_ENV=development
   ```
3. Install the packages:
   ```
   npm install
   ```
4. Start the app:
   ```
   npm run dev
   ```
5. Open **http://localhost:3000/auth/login** in your browser.

---

## Test accounts

All seeded accounts use the password **`Password1!`** (see `generateHash.js`).

| Role | Username | Notes |
|---|---|---|
| Admin | `admin` | Opens the admin dashboard |
| User | `johnsmith` | Has completed orders for products 1, 3, 5, 11, 17 |
| User | `janetaylor` | Has completed orders for products 2, 5, 7, 8, 11 |
| User | `mikewong` | Has completed orders for products 3, 11 (product 4 is still PACKING) |

---

## Features and pages

| Page | What it does |
|---|---|
| `/product/retrieve/` | All products. **✍️ Write a Review** opens the create page; **💬 View Reviews** opens the single product view |
| `/product/retrieve/?id=1` | Single product: details, every review, and the comments under each review (nested replies, Reply and Delete buttons) |
| `/review/create/` | Create a review (only for products from a COMPLETED order, one review per product) |
| `/review/retrieve/all/` | All of the logged-in member's reviews, with Update and Delete buttons |
| `/review/update/` | Update a review (current rating and text are filled in; an update must change something) |
| `/review/delete/` | Delete a review (shows the review's details first; its comments are deleted too) |
| `/admin/dashboard/salesOrderSummary/` | Admin only. Filter by date range, product category, gender, order status and age group; group by product, category, customer, gender, age group or month; sort; Export CSV |

> The sample orders are dated **January–May 2025**. On the dashboard, set the Start Date to **01/01/2025** to see data.

---

## Database objects (in `ecommerce/database/ca1_setup.sql`)

### New tables

| Table | Purpose |
|---|---|
| `review` | One member's review of one product: rating (1–5), text, created and last-updated times. `UNIQUE (member_id, product_id)` allows one review per product per member. |
| `comment` | A comment on a review. `parent_comment_id` points to another comment for replies (NULL = top-level comment). `is_deleted` keeps a deleted comment's place when it has replies. |

### Stored procedures (`CALL`) – change data

| Name | Rules checked |
|---|---|
| `create_review` | Product exists; rating 1–5; text not empty; member has a COMPLETED order containing the product; not already reviewed |
| `update_review` | Review exists; member is the author; rating 1–5; text not empty; something actually changed |
| `delete_review` | Review exists; member is the author; deletes the review and all its comments |
| `create_comment` | Member and review exist; text not empty; the review author cannot post a top-level comment on their own review; a reply's parent must exist, be on the same review and not be deleted; the review author may only reply to other members' comments |
| `delete_comment` | Comment exists and is not already deleted; member is the author. No replies → removed. Has replies → text replaced with "[This comment has been deleted]" so other members' replies are kept |

### Functions (`SELECT`) – return data

| Name | Returns |
|---|---|
| `get_reviews(member_id)` | All of a member's reviews, with product names, newest first |
| `get_comments(review_id)` | All comments on a review with usernames, oldest first, including `parent_comment_id` for nesting |
| `get_age_group(dob)` | Age group for a date of birth ('Under 25', '25-34', '35-44', '45 and above') |
| `get_sale_order_summary(...)` | Dashboard data: joins `member`, `sale_order`, `sale_order_item` and `product`; filters, groups, aggregates (orders, customers, quantity, revenue, average order value) and sorts, in any combination |

Example calls are in the **TESTS** section at the bottom of `ca1_setup.sql`.
The exported functions and procedures are also in **`ecommerce/database/functions_&_stored_procedures.sql`** (pgAdmin Backup, Plain format, schema only).

---

## Project structure (new and changed files)

```
ecommerce/
├── app.js                          # + review, comment and admin routes
├── config/database.js              # transformKeys keeps Date values (fix for "Last Updated")
├── database/ca1_setup.sql          # new tables, procedures and functions
├── models/         reviewModel.js, commentModel.js, adminModel.js
├── controllers/    reviewController.js, commentController.js, adminController.js
├── routes/         reviews.js, comments.js, admin.js
└── public/
    ├── product/retrieve/           # single product view with nested comments
    ├── review/create/ | retrieve/all/ | update/ | delete/
    └── admin/dashboard/salesOrderSummary/
```

## API routes

| Method | Route | Access |
|---|---|---|
| POST | `/api/review/create` | Logged-in member |
| GET | `/api/review/retrieve/all` | Logged-in member |
| PUT | `/api/review/update` | Logged-in member (author only, checked in the database) |
| DELETE | `/api/review/delete` | Logged-in member (author only, checked in the database) |
| POST | `/api/comment/create` | Logged-in member |
| GET | `/api/comment/retrieve/:reviewId` | Logged-in member |
| DELETE | `/api/comment/delete` | Logged-in member (author only, checked in the database) |
| GET | `/api/admin/dashboard/salesOrderSummary` | Admin only (`verifyToken` + `verifyAdmin`) |

The member ID always comes from the login token (`req.user.id`), never from the form.

---

## Assumptions and design decisions

- **One review per product per member.** A member who buys a product again updates their existing review instead of adding another one.
- **Deleting a comment with replies keeps its place**, because a member may only delete their own comments; removing the whole thread would delete other members' replies.
- **Dashboard prices use `product.unit_price`**, because `sale_order_item` does not store the price at the time of the order.
- **Age groups use the year of birth** (current year minus birth year).
- **The dashboard stat cards are calculated in the database** (`get_sale_order_summary` with the `'overall'` group) rather than in JavaScript, so that no logic sits in the front end.