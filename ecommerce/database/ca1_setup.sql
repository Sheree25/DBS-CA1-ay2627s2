/* =====================================================================
   ST0525 DBS CA1 - TABLES + STORED PROCEDURES + FUNCTIONS

   Part 1: new tables (review, comment)
   Part 2: stored procedures & functions

   The 5 tables given by the school (member, member_role, product,
   sale_order, sale_order_item) are NOT changed.
   Run this whole file in pgAdmin (Query Tool) on the ecommerce database.
   ===================================================================== */


/* =====================================================================
   PART 1: TABLES
   ===================================================================== */

-- Start fresh if you run this file again.
-- (WARNING: this deletes any reviews/comments already saved.)
DROP TABLE IF EXISTS comment;
DROP TABLE IF EXISTS review;

DROP FUNCTION IF EXISTS get_comments(INT);


/* ---------------------------------------------------------------------
   TABLE 1: review
   One row = one member's review of one product.
   --------------------------------------------------------------------- */
CREATE TABLE review (
    id           SERIAL PRIMARY KEY,           -- review number, given automatically (1, 2, 3...)
    member_id    INT NOT NULL,                 -- WHO wrote the review
    product_id   INT NOT NULL,                 -- WHICH product is being reviewed
    rating       INT NOT NULL,                 -- number of stars (1 to 5)
    review_text  TEXT NOT NULL,                -- what the member wrote, e.g. 'Awesome'
    created_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,  -- when it was first written
    updated_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,  -- when it was last changed ("Last Updated")

    -- member_id must be a real member
    CONSTRAINT fk_review_member_id FOREIGN KEY (member_id) REFERENCES member(id),
    -- product_id must be a real product
    CONSTRAINT fk_review_product_id FOREIGN KEY (product_id) REFERENCES product(id),
    -- only 1, 2, 3, 4 or 5 stars allowed
    CONSTRAINT chk_review_rating CHECK (rating BETWEEN 1 AND 5),
    -- a member can review the same product only ONCE
    -- (if they buy it again, they update their old review instead)
    CONSTRAINT uq_review_member_product UNIQUE (member_id, product_id)
);


/* ---------------------------------------------------------------------
   TABLE 2: comment
   One row = one comment.
   - Every comment belongs to ONE review.
   - If parent_comment_id is empty (NULL), it is a normal comment on the review.
   - If parent_comment_id has a number, it is a REPLY to that comment.
       comment 1 (parent = NULL)   <- top-level comment
         comment 2 (parent = 1)    <- reply to comment 1
           comment 3 (parent = 2)  <- reply to the reply
   --------------------------------------------------------------------- */
CREATE TABLE comment (
    id                 SERIAL PRIMARY KEY,     -- comment number, given automatically
    review_id          INT NOT NULL,           -- WHICH review this comment is under
    member_id          INT NOT NULL,           -- WHO wrote the comment
    parent_comment_id  INT NULL,               -- WHICH comment this replies to (NULL = not a reply)
    comment_text       TEXT NOT NULL,          -- what was written
    created_at         TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,  -- when it was posted
    is_deleted         BOOLEAN NOT NULL DEFAULT FALSE,  -- TRUE = deleted but kept because it has replies

    -- a comment cannot exist without its review:
    -- delete the review -> its comments are deleted too
    CONSTRAINT fk_comment_review_id FOREIGN KEY (review_id)
        REFERENCES review(id) ON DELETE CASCADE,
    -- member_id must be a real member
    CONSTRAINT fk_comment_member_id FOREIGN KEY (member_id) REFERENCES member(id),
    -- a reply points to another comment in this SAME table
    -- (only used when a whole review is deleted: its comment tree goes with it)
    CONSTRAINT fk_comment_parent_comment_id FOREIGN KEY (parent_comment_id)
        REFERENCES comment(id) ON DELETE CASCADE
);

/* RULES CHECKED IN THE STORED PROCEDURES (not in the tables):
     - You can only review a product from one of your COMPLETED orders.
     - You can only edit/delete YOUR OWN review or comment.
     - The review author cannot post a top-level comment on their own review,
       but can reply to other members' comments.
     - A reply must be on the same review as the comment it replies to.
     - Deleting a comment that has replies keeps its place (is_deleted = TRUE,
       text replaced) so other members' replies are not lost. */


/* =====================================================================
   PART 2: STORED PROCEDURES & FUNCTIONS
   Procedures (CALL)  -> change data (create / update / delete)
   Functions (SELECT) -> return data (get_...)
   RAISE EXCEPTION stops the procedure, cancels the change, and sends
   the error message back to pgAdmin / the app.
   ===================================================================== */

/* ---------------------------------------------------------------------
   create_review - a member writes a review for a product
     CALL create_review(member_id, product_id, rating, review_text, NULL);
   e.g.
     CALL create_review(2, 1, 5, 'Awesome', NULL);
   The last value (NULL) is the OUT parameter: it gives back the new review's id.
   --------------------------------------------------------------------- */
CREATE OR REPLACE PROCEDURE create_review(
    IN p_member_id    INT,     -- who is writing the review
    IN p_product_id   INT,     -- which product
    IN p_rating       INT,     -- 1 to 5 stars
    IN p_review_text  TEXT,    -- what they wrote
    OUT p_review_id   INT      -- gives back the new review's id
)
AS $$
DECLARE
    v_product_id  INT;         -- used to check the product exists
    v_order_id    INT;         -- used to check there is a completed order
    v_existing_id INT;         -- used to check for an existing review
BEGIN
    -- Check 1: the product must exist
    SELECT id INTO v_product_id
    FROM product
    WHERE id = p_product_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Product does not exist.';
    END IF;

    -- Check 2: rating must be 1 to 5
    IF p_rating IS NULL OR p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    -- Check 3: review text cannot be empty
    IF p_review_text IS NULL OR TRIM(p_review_text) = '' THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    -- Check 4: member must have a COMPLETED order that contains this product
    SELECT so.id INTO v_order_id
    -- join each order to its items
    FROM sale_order so
    JOIN sale_order_item soi ON soi.sale_order_id = so.id
    WHERE so.member_id   = p_member_id   -- this member's orders
      AND soi.product_id = p_product_id   -- that contain this product
      AND so.status      = 'COMPLETED';   -- and are completed

    IF NOT FOUND THEN
        RAISE EXCEPTION 'You can only review products from your completed orders.';
    END IF;

    -- Check 5: only one review per product per member
    SELECT id INTO v_existing_id
    FROM review
    WHERE member_id = p_member_id
      AND product_id = p_product_id;

    IF FOUND THEN
        RAISE EXCEPTION 'You have already reviewed this product. Please update your review instead.';
    END IF;

    -- All checks passed: save the review
    INSERT INTO review (member_id, product_id, rating, review_text)
    VALUES (p_member_id, p_product_id, p_rating, TRIM(p_review_text));

    -- Give back the new review's id
    SELECT id INTO p_review_id
    FROM review
    WHERE member_id = p_member_id
      AND product_id = p_product_id;
END;
$$ LANGUAGE plpgsql;


/* ---------------------------------------------------------------------
   update_review - a member changes the rating / text of THEIR OWN review
     CALL update_review(review_id, member_id, rating, review_text);
   e.g.
     CALL update_review(1, 2, 4, 'Still great after a month');
   --------------------------------------------------------------------- */
CREATE OR REPLACE PROCEDURE update_review(
    IN p_review_id    INT,     -- which review to change
    IN p_member_id    INT,     -- who is asking to change it
    IN p_rating       INT,     -- new rating, 1 to 5
    IN p_review_text  TEXT     -- new text
)
AS $$
DECLARE
    v_owner_id     INT;        -- the member who actually wrote the review
    v_old_rating   INT;        -- the rating before this update
    v_old_text     TEXT;       -- the review text before this update
BEGIN
    -- Find who wrote this review, and what it says now
    SELECT member_id, rating, review_text
    INTO v_owner_id, v_old_rating, v_old_text
    FROM review
    WHERE id = p_review_id;

    -- Check 1: the review must exist (FOUND is false if SELECT INTO got no row)
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review does not exist.';
    END IF;

    -- Check 2: only the author can update it
    -- (p_member_id IS NULL is checked too: comparing with NULL is never true)
    IF p_member_id IS NULL OR v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'You can only update your own reviews.';
    END IF;

    -- Check 3: rating must be 1 to 5
    IF p_rating IS NULL OR p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    -- Check 4: review text cannot be empty
    IF p_review_text IS NULL OR TRIM(p_review_text) = '' THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    -- Check 5: something must actually change
    IF p_rating = v_old_rating AND TRIM(p_review_text) = v_old_text THEN
        RAISE EXCEPTION 'No changes made. Please change the rating or the review text.';
    END IF;

    -- All checks passed: save the changes and record the time
    UPDATE review
    SET rating      = p_rating,   -- new rating
        review_text = TRIM(p_review_text),   -- new text (extra spaces removed)
        updated_at  = CURRENT_TIMESTAMP   -- time of this change ("Last Updated")
    WHERE id = p_review_id;
END;
$$ LANGUAGE plpgsql;

/* ---------------------------------------------------------------------
   delete_review - a member deletes THEIR OWN review
   (all comments on that review are deleted too)
     CALL delete_review(review_id, member_id);
   e.g.
     CALL delete_review(1, 2);
   --------------------------------------------------------------------- */
CREATE OR REPLACE PROCEDURE delete_review(
    IN p_review_id    INT,     -- which review to delete
    IN p_member_id    INT      -- who is asking to delete it
)
AS $$
DECLARE
    v_owner_id INT;            -- the member who actually wrote the review
BEGIN
    -- Find who wrote this review
    SELECT member_id INTO v_owner_id
    FROM review
    WHERE id = p_review_id;

    -- Check 1: the review must exist
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review does not exist.';
    END IF;

    -- Check 2: only the author can delete it
    -- (p_member_id IS NULL is checked too: comparing with NULL is never true)
    IF p_member_id IS NULL OR v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'You can only delete your own reviews.';
    END IF;

    -- All checks passed:
    -- 1st query: delete all comments (and replies) on this review
    DELETE FROM comment
    WHERE review_id = p_review_id;

    -- 2nd query: delete the review itself
    DELETE FROM review
    WHERE id = p_review_id;
END;
$$ LANGUAGE plpgsql;

/* ---------------------------------------------------------------------
   get_reviews - get ALL reviews written by one member
   (used by the "My Reviews" page: /review/retrieve/all)
     SELECT * FROM get_reviews(member_id);
   e.g.
     SELECT * FROM get_reviews(2);
   --------------------------------------------------------------------- */
CREATE OR REPLACE FUNCTION get_reviews(
    IN p_member_id INT         -- whose reviews to get
)
-- the columns this function gives back (one row per result)
RETURNS TABLE (
    review_id     INT,
    product_id    INT,
    product_name  VARCHAR,
    rating        INT,
    review_text   TEXT,
    created_at    TIMESTAMP,
    updated_at    TIMESTAMP
)
AS $$
DECLARE
    v_member_id INT;           -- used to check the member exists
BEGIN
    -- Check 1: the member must exist
    SELECT m.id INTO v_member_id
    FROM member m
    WHERE m.id = p_member_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;

    -- Return the member's reviews, with the product name, newest first
    -- RETURN QUERY sends the rows of this SELECT back to the caller
    RETURN QUERY
    SELECT r.id, p.id, p.name, r.rating, r.review_text, r.created_at, r.updated_at
    FROM review r
    JOIN product p ON p.id = r.product_id   -- to get the product name
    WHERE r.member_id = p_member_id   -- only this member's reviews
    ORDER BY r.updated_at DESC;
END;
$$ LANGUAGE plpgsql;


/* ---------------------------------------------------------------------
   create_comment - a member comments on a review, or replies to a comment
     CALL create_comment(member_id, review_id, parent_comment_id, comment_text, NULL);
   parent_comment_id = NULL  -> a normal comment on the review
   parent_comment_id = 5     -> a reply to comment 5
   e.g.
     CALL create_comment(3, 1, NULL, 'Agree!', NULL);   -- comment
     CALL create_comment(2, 1, 1, 'Thanks!', NULL);     -- reply to comment 1
   The last value (NULL) is the OUT parameter: it gives back the new comment's id.
   --------------------------------------------------------------------- */
CREATE OR REPLACE PROCEDURE create_comment(
    IN p_member_id          INT,     -- who is writing the comment
    IN p_review_id          INT,     -- which review it is under
    IN p_parent_comment_id  INT,     -- which comment it replies to (NULL = not a reply)
    IN p_comment_text       TEXT,    -- what they wrote
    OUT p_comment_id        INT      -- gives back the new comment's id
)
AS $$
DECLARE
    v_review_author_id  INT;   -- the member who wrote the review
    v_parent_review_id  INT;   -- the review the parent comment belongs to
    v_parent_author_id  INT;   -- the member who wrote the parent comment
    v_parent_deleted    BOOLEAN;  -- whether the parent comment was deleted
    v_member_id         INT;   -- used to check the member exists
BEGIN
    -- Check 0: the member must exist
    SELECT id INTO v_member_id
    FROM member
    WHERE id = p_member_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;

    -- Check 1: the review must exist (and find who wrote it)
    SELECT member_id INTO v_review_author_id
    FROM review
    WHERE id = p_review_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review does not exist.';
    END IF;

    -- Check 2: comment text cannot be empty
    IF p_comment_text IS NULL OR TRIM(p_comment_text) = '' THEN
        RAISE EXCEPTION 'Comment cannot be empty.';
    END IF;

    IF p_parent_comment_id IS NULL THEN
        -- Check 3: a normal comment.
        -- The review author cannot comment on their own review.
        IF p_member_id = v_review_author_id THEN
            RAISE EXCEPTION 'You cannot comment on your own review. You can only reply to comments from other members.';
        END IF;
    ELSE
        -- Check 4: a reply. The parent comment must exist.
        SELECT review_id, member_id, is_deleted
        INTO v_parent_review_id, v_parent_author_id, v_parent_deleted
        FROM comment
        WHERE id = p_parent_comment_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'The comment you are replying to does not exist.';
        END IF;

        -- Check 4b: cannot reply to a deleted comment
        IF v_parent_deleted THEN
            RAISE EXCEPTION 'You cannot reply to a deleted comment.';
        END IF;

        -- Check 5: the parent comment must be on the same review
        IF v_parent_review_id <> p_review_id THEN
            RAISE EXCEPTION 'The comment you are replying to is on a different review.';
        END IF;

        -- Check 6: the review author can only reply to OTHER members' comments
        IF p_member_id = v_review_author_id AND v_parent_author_id = v_review_author_id THEN
            RAISE EXCEPTION 'As the review author, you can only reply to comments from other members.';
        END IF;
    END IF;

    -- All checks passed: save the comment
    INSERT INTO comment (review_id, member_id, parent_comment_id, comment_text)
    VALUES (p_review_id, p_member_id, p_parent_comment_id, TRIM(p_comment_text));

    -- Give back the new comment's id (the newest comment by this member)
    SELECT MAX(id) INTO p_comment_id
    FROM comment
    WHERE member_id = p_member_id;
END;
$$ LANGUAGE plpgsql;

/* ---------------------------------------------------------------------
   get_comments - get ALL comments (and replies) under one review
   (used by the product page to show the comments under each review)
     SELECT * FROM get_comments(review_id);
   e.g.
     SELECT * FROM get_comments(1);
   Comments come back oldest first. parent_comment_id shows which
   comment each reply belongs to, so the page can nest the replies.
   --------------------------------------------------------------------- */
CREATE OR REPLACE FUNCTION get_comments(
    IN p_review_id INT         -- which review's comments to get
)
-- the columns this function gives back (one row per result)
RETURNS TABLE (
    comment_id         INT,
    review_id          INT,
    parent_comment_id  INT,
    member_id          INT,
    username           VARCHAR,
    comment_text       TEXT,
    is_deleted         BOOLEAN,
    created_at         TIMESTAMP
)
AS $$
DECLARE
    v_review_id INT;           -- used to check the review exists
BEGIN
    -- Check 1: the review must exist
    SELECT r.id INTO v_review_id
    FROM review r
    WHERE r.id = p_review_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review does not exist.';
    END IF;

    -- Return every comment on this review with the writer's username,
    -- oldest first (so replies always come after the comment they reply to)
    -- RETURN QUERY sends the rows of this SELECT back to the caller
    RETURN QUERY
    SELECT c.id, c.review_id, c.parent_comment_id, c.member_id,
           m.username, c.comment_text, c.is_deleted, c.created_at
    FROM comment c
    JOIN member m ON m.id = c.member_id   -- to get the writer's username
    WHERE c.review_id = p_review_id   -- only comments on this review
    ORDER BY c.created_at, c.id;
END;
$$ LANGUAGE plpgsql;

/* ---------------------------------------------------------------------
   delete_comment - a member deletes THEIR OWN comment
     CALL delete_comment(comment_id, member_id);
   e.g.
     CALL delete_comment(1, 3);
   - No replies  -> the comment is removed completely.
   - Has replies -> the comment is kept but marked as deleted and its text
                    replaced, so other members' replies are not lost.
   --------------------------------------------------------------------- */
CREATE OR REPLACE PROCEDURE delete_comment(
    IN p_comment_id   INT,     -- which comment to delete
    IN p_member_id    INT      -- who is asking to delete it
)
AS $$
DECLARE
    v_owner_id    INT;         -- the member who wrote the comment
    v_is_deleted  BOOLEAN;     -- whether it was already deleted
    v_reply_id    INT;         -- used to check if the comment has replies
BEGIN
    -- Find who wrote this comment
    SELECT member_id, is_deleted
    INTO v_owner_id, v_is_deleted
    FROM comment
    WHERE id = p_comment_id;

    -- Check 1: the comment must exist
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Comment does not exist.';
    END IF;

    -- Check 2: it must not already be deleted
    IF v_is_deleted THEN
        RAISE EXCEPTION 'This comment has already been deleted.';
    END IF;

    -- Check 3: only the author can delete it
    -- (p_member_id IS NULL is checked too: comparing with NULL is never true)
    IF p_member_id IS NULL OR v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'You can only delete your own comments.';
    END IF;

    -- Does anyone reply to this comment?
    SELECT id INTO v_reply_id
    FROM comment
    WHERE parent_comment_id = p_comment_id;

    IF FOUND THEN
        -- Has replies: keep it so the replies stay, but blank it out
        UPDATE comment
        SET comment_text = '[This comment has been deleted]',
            is_deleted   = TRUE
        WHERE id = p_comment_id;
    ELSE
        -- No replies: remove it completely
        DELETE FROM comment
        WHERE id = p_comment_id;
    END IF;
END;
$$ LANGUAGE plpgsql;

/* =====================================================================
   PART 3: ADMIN DASHBOARD
   ===================================================================== */

/* ---------------------------------------------------------------------
   get_age_group - turns a date of birth into an age group
   (same style as the lecture example get_inventory_status)
     SELECT get_age_group('2005-05-01');   -- 'Under 25' (in 2026)
   --------------------------------------------------------------------- */
CREATE OR REPLACE FUNCTION get_age_group(
    IN p_dob DATE              -- date of birth
)
RETURNS TEXT
AS $$
DECLARE
    v_age        INT;          -- age in years this year
    v_age_group  TEXT;         -- the group we return
BEGIN
    -- age = this year minus the year of birth
    v_age := EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM p_dob);

    -- put the age into one of 4 groups
    IF v_age < 25 THEN
        v_age_group := 'Under 25';
    ELSIF v_age < 35 THEN
        v_age_group := '25-34';
    ELSIF v_age < 45 THEN
        v_age_group := '35-44';
    ELSE
        v_age_group := '45 and above';
    END IF;

    RETURN v_age_group;
END;
$$ LANGUAGE plpgsql;


/* ---------------------------------------------------------------------
   get_sale_order_summary - sales data for the admin dashboard
   Joins member + sale_order + sale_order_item + product, then
   FILTERS, GROUPS, AGGREGATES and SORTS - all inside the database.

     SELECT * FROM get_sale_order_summary(
         start_date, end_date,           -- order date range
         product_type, gender, status,   -- filters (NULL = all)
         age_group,                      -- filter (NULL = all)
         group_by,                       -- how to group (see below)
         sort_by                         -- how to sort (see below)
     );

   group_by:
     'none'          -> one row per order item (the detail table)
     'product'       -> totals per product        (e.g. top-selling products)
     'product_type'  -> totals per product category
     'customer'      -> totals per member         (e.g. average order value per member)
     'gender'        -> totals per gender
     'age_group'     -> totals per age group      (e.g. total spending per age group)
     'month'         -> totals per month
     'overall'       -> ONE row of grand totals   (used for the stat cards)

   sort_by:
     'order_date'    -> latest order first
     'total_amount'  -> highest amount / revenue first
     'total_orders'  -> most orders first            (grouped only)
     'total_quantity'-> most items sold first        (grouped only)
     'customer_name' -> customer name A-Z            (detail only)
     'status'        -> status A-Z                   (detail only)
     'group_label'   -> group name A-Z               (grouped only)

   Unit price comes from product.unit_price (sale_order_item does not
   store the price at the time of the order).
   --------------------------------------------------------------------- */
DROP FUNCTION IF EXISTS get_sale_order_summary(DATE, DATE, VARCHAR, CHAR, VARCHAR, VARCHAR, VARCHAR, VARCHAR);

CREATE OR REPLACE FUNCTION get_sale_order_summary(
    IN p_start_date    DATE,       -- orders on or after this date (NULL = no limit)
    IN p_end_date      DATE,       -- orders on or before this date (NULL = no limit)
    IN p_product_type  VARCHAR,    -- e.g. 'Sports Bottle' (NULL = all)
    IN p_gender        CHAR,       -- 'M' or 'F' (NULL = all)
    IN p_status        VARCHAR,    -- 'COMPLETED', 'PACKING', 'CANCELLED' (NULL = all)
    IN p_age_group     VARCHAR,    -- e.g. '25-34' (NULL = all)
    IN p_group_by      VARCHAR,    -- see list above
    IN p_sort_by       VARCHAR     -- see list above
)
-- the columns this function gives back (one row per result)
RETURNS TABLE (
    -- filled when group_by = 'none' (one order item per row)
    order_id         INT,
    order_date       TIMESTAMP,
    customer_name    TEXT,
    gender           TEXT,
    age_group        TEXT,
    product_name     TEXT,
    product_type     TEXT,
    quantity         NUMERIC,
    unit_price       NUMERIC,
    total_amount     NUMERIC,
    status           TEXT,
    -- filled when grouping (one group per row)
    group_label      TEXT,
    total_orders     BIGINT,
    total_customers  BIGINT,
    total_quantity   NUMERIC,
    total_revenue    NUMERIC,
    avg_order_value  NUMERIC,
    latest_order     TIMESTAMP
)
AS $$
BEGIN
    -- Check 1: the date range must make sense
    IF p_start_date IS NOT NULL AND p_end_date IS NOT NULL AND p_start_date > p_end_date THEN
        RAISE EXCEPTION 'Start date cannot be after end date.';
    END IF;

    -- If no grouping / sorting is given, use the defaults
    IF p_group_by IS NULL THEN
        p_group_by := 'none';
    END IF;
    IF p_sort_by IS NULL THEN
        p_sort_by := 'order_date';
    END IF;

    -- Check 2: group_by must be one we support
    IF p_group_by NOT IN ('none', 'product', 'product_type', 'customer',
                          'gender', 'age_group', 'month', 'overall') THEN
        RAISE EXCEPTION 'Invalid group by option: %.', p_group_by;
    END IF;

    -- Check 3: sort_by must be one we support
    IF p_sort_by NOT IN ('order_date', 'total_amount', 'total_orders', 'total_quantity',
                         'customer_name', 'status', 'group_label') THEN
        RAISE EXCEPTION 'Invalid sort option: %.', p_sort_by;
    END IF;

    -- Check 4: filters must be valid values (NULL = no filter)
    IF p_gender IS NOT NULL AND p_gender NOT IN ('M', 'F') THEN
        RAISE EXCEPTION 'Gender must be M or F.';
    END IF;

    IF p_status IS NOT NULL AND p_status NOT IN ('COMPLETED', 'PACKING', 'CANCELLED') THEN
        RAISE EXCEPTION 'Invalid order status: %.', p_status;
    END IF;

    IF p_age_group IS NOT NULL
       AND p_age_group NOT IN ('Under 25', '25-34', '35-44', '45 and above') THEN
        RAISE EXCEPTION 'Invalid age group: %.', p_age_group;
    END IF;

    IF p_group_by = 'none' THEN
        ------------------------------------------------------------------
        -- DETAIL: one row per order item (JOIN + FILTER + SORT)
        ------------------------------------------------------------------
        -- RETURN QUERY sends the rows of this SELECT back to the caller
        RETURN QUERY
        SELECT so.id,
               so.order_datetime,
               m.username::TEXT,
               m.gender::TEXT,
               get_age_group(m.dob),
               p.name::TEXT,
               p.product_type::TEXT,
               soi.quantity,
               p.unit_price,
               soi.quantity * p.unit_price,           -- line total
               so.status::TEXT,
               -- the grouped columns are left empty (NULL) in detail mode
               NULL::TEXT, NULL::BIGINT, NULL::BIGINT,
               NULL::NUMERIC, NULL::NUMERIC, NULL::NUMERIC, NULL::TIMESTAMP
        -- join the 4 tables: order -> member, order -> items -> product
        FROM sale_order so
        JOIN member m            ON m.id = so.member_id
        JOIN sale_order_item soi ON soi.sale_order_id = so.id
        JOIN product p           ON p.id = soi.product_id
        -- filters: if a filter is NULL it is skipped, otherwise only matching rows are kept
        WHERE (p_start_date   IS NULL OR so.order_datetime::DATE >= p_start_date)
          AND (p_end_date     IS NULL OR so.order_datetime::DATE <= p_end_date)
          AND (p_product_type IS NULL OR p.product_type = p_product_type)
          AND (p_gender       IS NULL OR m.gender = p_gender)
          AND (p_status       IS NULL OR so.status = p_status)
          AND (p_age_group    IS NULL OR get_age_group(m.dob) = p_age_group)
        ORDER BY
            -- sort by the chosen option; the CASE that matches is used, the others are NULL
            CASE WHEN p_sort_by = 'total_amount'  THEN soi.quantity * p.unit_price END DESC,
            CASE WHEN p_sort_by = 'customer_name' THEN m.username END ASC,
            CASE WHEN p_sort_by = 'status'        THEN so.status END ASC,
            so.order_datetime DESC, so.id DESC;   -- default: latest order first

    ELSE
        ------------------------------------------------------------------
        -- SUMMARY: one row per group (JOIN + FILTER + GROUP BY + aggregate + SORT)
        ------------------------------------------------------------------
        -- RETURN QUERY sends the rows of this SELECT back to the caller
        RETURN QUERY
        -- the detail columns are left empty (NULL) in grouped mode
        SELECT NULL::INT, NULL::TIMESTAMP, NULL::TEXT, NULL::TEXT, NULL::TEXT,
               NULL::TEXT, NULL::TEXT, NULL::NUMERIC, NULL::NUMERIC, NULL::NUMERIC, NULL::TEXT,
               -- the group name depends on what we group by
               (CASE p_group_by
                    WHEN 'product'      THEN p.name::TEXT
                    WHEN 'product_type' THEN p.product_type::TEXT
                    WHEN 'customer'     THEN m.username::TEXT
                    WHEN 'gender'       THEN m.gender::TEXT
                    WHEN 'age_group'    THEN get_age_group(m.dob)
                    WHEN 'month'        THEN TO_CHAR(so.order_datetime, 'YYYY-MM')
                    ELSE 'All orders'
                END) AS grp,
               COUNT(DISTINCT so.id),                           -- number of orders
               COUNT(DISTINCT m.id),                            -- number of customers
               SUM(soi.quantity),                               -- items sold
               SUM(soi.quantity * p.unit_price),                -- revenue
               ROUND(SUM(soi.quantity * p.unit_price)
                     / COUNT(DISTINCT so.id), 2),               -- average order value
               MAX(so.order_datetime)                           -- latest order
        -- join the 4 tables: order -> member, order -> items -> product
        FROM sale_order so
        JOIN member m            ON m.id = so.member_id
        JOIN sale_order_item soi ON soi.sale_order_id = so.id
        JOIN product p           ON p.id = soi.product_id
        -- filters: if a filter is NULL it is skipped, otherwise only matching rows are kept
        WHERE (p_start_date   IS NULL OR so.order_datetime::DATE >= p_start_date)
          AND (p_end_date     IS NULL OR so.order_datetime::DATE <= p_end_date)
          AND (p_product_type IS NULL OR p.product_type = p_product_type)
          AND (p_gender       IS NULL OR m.gender = p_gender)
          AND (p_status       IS NULL OR so.status = p_status)
          AND (p_age_group    IS NULL OR get_age_group(m.dob) = p_age_group)
        GROUP BY grp   -- one row per group name
        ORDER BY
            -- sort by the chosen option; the CASE that matches is used, the others are NULL
            CASE WHEN p_sort_by = 'total_amount'   THEN SUM(soi.quantity * p.unit_price) END DESC,
            CASE WHEN p_sort_by = 'total_orders'   THEN COUNT(DISTINCT so.id) END DESC,
            CASE WHEN p_sort_by = 'total_quantity' THEN SUM(soi.quantity) END DESC,
            CASE WHEN p_sort_by = 'order_date'     THEN MAX(so.order_datetime) END DESC,
            grp ASC;                                  -- default / 'group_label': A-Z
    END IF;
END;
$$ LANGUAGE plpgsql;


/* ---------------------------------------------------------------------
   TESTS - highlight ONE line at a time and press F5
   ---------------------------------------------------------------------
   CALL create_review(2, 1, 5, 'Awesome', NULL);         -- works (johnsmith bought product 1)
   CALL create_review(2, 1, 4, 'Again', NULL);           -- error: already reviewed
   CALL create_review(2, 11, 9, 'Too many', NULL);       -- error: rating must be 1-5

   CALL update_review(1, 2, 4, 'Still great');           -- works (johnsmith owns review 1)
   CALL update_review(1, 3, 1, 'Not mine');              -- error: not your review
   CALL update_review(99, 2, 4, 'No such review');       -- error: review does not exist
   CALL update_review(1, 2, 0, 'Zero stars');            -- error: rating must be 1-5
   CALL update_review(1, 2, 4, 'Still great');           -- error: no changes made (same as before)
   CALL update_review(1, NULL, 3, 'No member');          -- error: not your review (NULL member)

   CALL delete_review(1, 3);                             -- error: not your review
   CALL delete_review(1, NULL);                          -- error: not your review (NULL member)
   CALL delete_review(99, 2);                            -- error: review does not exist
   CALL delete_review(1, 2);                             -- works (review 1 and its comments are gone)

   CALL create_review(2, 1, 5, 'Awesome', NULL);         -- make some reviews to see
   CALL create_review(2, 11, 4, 'Good bottle', NULL);
   SELECT * FROM get_reviews(2);                         -- shows johnsmith's 2 reviews
   SELECT * FROM get_reviews(3);                         -- no rows (janetaylor has no reviews yet)
   SELECT * FROM get_reviews(999);                       -- error: member does not exist

   -- (review 1 is by johnsmith, member 2)
   CALL create_comment(3, 1, NULL, 'Agree, I like it too!', NULL);   -- works: janetaylor comments (comment 1)
   CALL create_comment(999, 1, NULL, 'Who am I?', NULL);             -- error: member does not exist
   CALL create_comment(2, 1, NULL, 'My own review', NULL);           -- error: author cannot comment on own review
   CALL create_comment(2, 1, 1, 'Thanks Jane!', NULL);               -- works: author replies to Jane (comment 2)
   CALL create_comment(2, 1, 2, 'Replying to myself', NULL);         -- error: author can only reply to others
   CALL create_comment(3, 1, 2, 'You are welcome!', NULL);           -- works: reply to a reply (comment 3)
   CALL create_comment(3, 1, 99, 'Hello?', NULL);                    -- error: parent comment does not exist
   CALL create_comment(3, 1, NULL, '   ', NULL);                     -- error: comment cannot be empty
   SELECT * FROM comment;
   SELECT * FROM get_comments(1);                                    -- the 3 comments with usernames
   SELECT * FROM get_comments(99);                                   -- error: review does not exist

   CALL delete_comment(1, 2);                                        -- error: not your comment
   CALL delete_comment(1, NULL);                                     -- error: not your comment (NULL member)
   CALL delete_comment(1, 3);                                        -- works: has replies, so it is blanked out
   CALL delete_comment(1, 3);                                        -- error: already deleted
   CALL create_comment(2, 1, 1, 'Reply to deleted', NULL);           -- error: cannot reply to a deleted comment
   CALL delete_comment(3, 3);                                        -- works: no replies, so it is removed
   SELECT * FROM get_comments(1);                                    -- comment 1 shows as deleted, reply 2 is still there

   -- ADMIN DASHBOARD (orders in the sample data are from Jan-May 2025)
   SELECT get_age_group('2005-05-01');                                                          -- 'Under 25'
   SELECT * FROM get_sale_order_summary('2025-01-01', '2025-12-31', NULL, NULL, NULL, NULL, 'none', 'order_date');     -- detail table
   SELECT * FROM get_sale_order_summary('2025-01-01', '2025-12-31', NULL, 'F', 'COMPLETED', NULL, 'none', 'total_amount'); -- women, completed, biggest first
   SELECT * FROM get_sale_order_summary(NULL, NULL, NULL, NULL, 'COMPLETED', NULL, 'product', 'total_quantity');      -- top-selling products
   SELECT * FROM get_sale_order_summary(NULL, NULL, NULL, NULL, NULL, NULL, 'customer', 'total_amount');              -- spending & avg order value per member
   SELECT * FROM get_sale_order_summary(NULL, NULL, NULL, NULL, NULL, NULL, 'age_group', 'total_amount');             -- total spending per age group
   SELECT * FROM get_sale_order_summary(NULL, NULL, NULL, NULL, NULL, NULL, 'overall', 'order_date');                 -- one row of grand totals
   SELECT * FROM get_sale_order_summary('2025-06-01', '2025-01-01', NULL, NULL, NULL, NULL, 'none', 'order_date');     -- error: start after end
   SELECT * FROM get_sale_order_summary(NULL, NULL, NULL, NULL, NULL, NULL, 'colour', 'order_date');                  -- error: invalid group by
   SELECT * FROM get_sale_order_summary(NULL, NULL, NULL, 'X', NULL, NULL, 'none', 'order_date');                     -- error: gender must be M or F
   SELECT * FROM get_sale_order_summary(NULL, NULL, NULL, NULL, 'DONE', NULL, 'none', 'order_date');                  -- error: invalid order status

   SELECT * FROM review;
   --------------------------------------------------------------------- */