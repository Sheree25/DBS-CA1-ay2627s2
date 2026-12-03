/* =====================================================================
   ST0525 DBS CA1 - TABLES + STORED PROCEDURES

   Part 1: new tables (review, comment)
   Part 2: stored procedures (create_review so far)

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


/* ---------------------------------------------------------------------
   TABLE 1: review
   One row = one member's review of one product.
   --------------------------------------------------------------------- */
CREATE TABLE review (
    id           SERIAL PRIMARY KEY,           -- review number, given automatically (1, 2, 3...)

    member_id    INT NOT NULL                  -- WHO wrote the review
                 REFERENCES member(id),        --   must be a real member

    product_id   INT NOT NULL                  -- WHICH product is being reviewed
                 REFERENCES product(id),       --   must be a real product

    rating       INT NOT NULL                  -- number of stars
                 CHECK (rating BETWEEN 1 AND 5),  --   only 1, 2, 3, 4 or 5 allowed

    review_text  TEXT NOT NULL,                -- what the member wrote, e.g. 'Awesome'

    created_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,  -- when it was first written
    updated_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,  -- when it was last changed
                                                                --   (shown as "Last Updated")

    -- A member can review the same product only ONCE.
    -- If they buy it again, they update their old review instead.
    UNIQUE (member_id, product_id)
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

    review_id          INT NOT NULL            -- WHICH review this comment is under
                       REFERENCES review(id)
                       ON DELETE CASCADE,      --   delete the review -> its comments are deleted too

    member_id          INT NOT NULL            -- WHO wrote the comment
                       REFERENCES member(id),

    parent_comment_id  INT NULL                -- WHICH comment this replies to (NULL = not a reply)
                       REFERENCES comment(id)  --   points to another row in this SAME table
                       ON DELETE CASCADE,      --   delete a comment -> its replies are deleted too

    comment_text       TEXT NOT NULL,          -- what was written

    created_at         TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP  -- when it was posted
);

/* RULES CHECKED IN THE STORED PROCEDURES (not in the tables):
     - You can only review a product from one of your COMPLETED orders.
     - You can only edit/delete YOUR OWN review or comment.
     - The review author cannot post a top-level comment on their own review,
       but can reply to other members' comments.
     - A reply must be on the same review as the comment it replies to. */


/* =====================================================================
   PART 2: STORED PROCEDURES
   ===================================================================== */

/* ---------------------------------------------------------------------
   create_review - a member writes a review for a product
     CALL create_review(member_id, product_id, rating, review_text, NULL);
   e.g.
     CALL create_review(2, 1, 5, 'Awesome', NULL);
   The last value (NULL) is filled in with the new review's id.
   --------------------------------------------------------------------- */
CREATE OR REPLACE PROCEDURE create_review(
    p_member_id    INT,     -- who is writing the review
    p_product_id   INT,     -- which product
    p_rating       INT,     -- 1 to 5 stars
    p_review_text  TEXT,    -- what they wrote
    INOUT p_review_id INT DEFAULT NULL   -- gives back the new review's id
)
LANGUAGE plpgsql
AS $$
BEGIN
    -- Check 1: the product must exist
    IF NOT EXISTS (SELECT 1 FROM product WHERE id = p_product_id) THEN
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
    IF NOT EXISTS (
        SELECT 1
        FROM sale_order so
        JOIN sale_order_item soi ON soi.sale_order_id = so.id
        WHERE so.member_id   = p_member_id
          AND soi.product_id = p_product_id
          AND so.status      = 'COMPLETED'
    ) THEN
        RAISE EXCEPTION 'You can only review products from your completed orders.';
    END IF;

    -- Check 5: only one review per product per member
    IF EXISTS (SELECT 1 FROM review
               WHERE member_id = p_member_id AND product_id = p_product_id) THEN
        RAISE EXCEPTION 'You have already reviewed this product. Please update your review instead.';
    END IF;

    -- All checks passed: save the review
    INSERT INTO review (member_id, product_id, rating, review_text)
    VALUES (p_member_id, p_product_id, p_rating, TRIM(p_review_text))
    RETURNING id INTO p_review_id;
END;
$$;


/* ---------------------------------------------------------------------
   TESTS - highlight one line at a time and run it (F5)
   ---------------------------------------------------------------------
   CALL create_review(2, 1, 5, 'Awesome', NULL);   -- works (johnsmith bought product 1)
   CALL create_review(2, 1, 4, 'Again', NULL);     -- error: already reviewed
   CALL create_review(2, 11, 9, 'Too many', NULL); -- error: rating must be 1-5
   SELECT * FROM review;
   --------------------------------------------------------------------- */