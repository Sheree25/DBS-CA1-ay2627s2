--
-- PostgreSQL database dump
--

\restrict 4UJgf22moLl4TnK8y9BVLkrSh5T3atRKyai4v61hJqwV7p3kY5p3J7hkAxi4ibp

-- Dumped from database version 18.6
-- Dumped by pg_dump version 18.6

-- Started on 2027-01-03 01:59:12

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- TOC entry 249 (class 1255 OID 1129537)
-- Name: create_comment(integer, integer, integer, text); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.create_comment(IN p_member_id integer, IN p_review_id integer, IN p_parent_comment_id integer, IN p_comment_text text, OUT p_comment_id integer)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 244 (class 1255 OID 1129165)
-- Name: create_review(integer, integer, integer, text); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.create_review(IN p_member_id integer, IN p_product_id integer, IN p_rating integer, IN p_review_text text, OUT p_review_id integer)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 251 (class 1255 OID 1129664)
-- Name: delete_comment(integer, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.delete_comment(IN p_comment_id integer, IN p_member_id integer)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 245 (class 1255 OID 1129228)
-- Name: delete_review(integer, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.delete_review(IN p_review_id integer, IN p_member_id integer)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 246 (class 1255 OID 1129858)
-- Name: get_age_group(date); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_age_group(p_dob date) RETURNS text
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 248 (class 1255 OID 1130323)
-- Name: get_comments(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_comments(p_review_id integer) RETURNS TABLE(comment_id integer, review_id integer, parent_comment_id integer, member_id integer, username character varying, comment_text text, is_deleted boolean, created_at timestamp without time zone)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 247 (class 1255 OID 1129290)
-- Name: get_reviews(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_reviews(p_member_id integer) RETURNS TABLE(review_id integer, product_id integer, product_name character varying, rating integer, review_text text, created_at timestamp without time zone, updated_at timestamp without time zone)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 252 (class 1255 OID 1130326)
-- Name: get_sale_order_summary(date, date, character varying, character, character varying, character varying, character varying, character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_sale_order_summary(p_start_date date, p_end_date date, p_product_type character varying, p_gender character, p_status character varying, p_age_group character varying, p_group_by character varying, p_sort_by character varying) RETURNS TABLE(order_id integer, order_date timestamp without time zone, customer_name text, gender text, age_group text, product_name text, product_type text, quantity numeric, unit_price numeric, total_amount numeric, status text, group_label text, total_orders bigint, total_customers bigint, total_quantity numeric, total_revenue numeric, avg_order_value numeric, latest_order timestamp without time zone)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 250 (class 1255 OID 1129166)
-- Name: update_review(integer, integer, integer, text); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.update_review(IN p_review_id integer, IN p_member_id integer, IN p_rating integer, IN p_review_text text)
    LANGUAGE plpgsql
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
$$;


--
-- TOC entry 232 (class 1259 OID 1130292)
-- Name: comment; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.comment (
    id integer NOT NULL,
    review_id integer NOT NULL,
    member_id integer NOT NULL,
    parent_comment_id integer,
    comment_text text NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    is_deleted boolean DEFAULT false NOT NULL
);


--
-- TOC entry 231 (class 1259 OID 1130291)
-- Name: comment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.comment_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5090 (class 0 OID 0)
-- Dependencies: 231
-- Name: comment_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.comment_id_seq OWNED BY public.comment.id;


--
-- TOC entry 219 (class 1259 OID 1128409)
-- Name: member; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member (
    id integer NOT NULL,
    username character varying(50) NOT NULL,
    email character varying(50) NOT NULL,
    dob date NOT NULL,
    password character varying(255) NOT NULL,
    role integer NOT NULL,
    gender character(1) NOT NULL
);


--
-- TOC entry 220 (class 1259 OID 1128419)
-- Name: member_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5091 (class 0 OID 0)
-- Dependencies: 220
-- Name: member_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_id_seq OWNED BY public.member.id;


--
-- TOC entry 221 (class 1259 OID 1128420)
-- Name: member_role; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member_role (
    id integer NOT NULL,
    name character varying(25)
);


--
-- TOC entry 222 (class 1259 OID 1128424)
-- Name: member_role_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_role_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5092 (class 0 OID 0)
-- Dependencies: 222
-- Name: member_role_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_role_id_seq OWNED BY public.member_role.id;


--
-- TOC entry 223 (class 1259 OID 1128425)
-- Name: product; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.product (
    id integer NOT NULL,
    name character varying(255),
    description text,
    unit_price numeric NOT NULL,
    stock_quantity numeric DEFAULT 0 NOT NULL,
    country character varying(100),
    product_type character varying(50),
    image_url character varying(255) DEFAULT '/images/product.png'::character varying,
    manufactured_on timestamp without time zone
);


--
-- TOC entry 224 (class 1259 OID 1128435)
-- Name: product_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.product_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5093 (class 0 OID 0)
-- Dependencies: 224
-- Name: product_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.product_id_seq OWNED BY public.product.id;


--
-- TOC entry 230 (class 1259 OID 1130261)
-- Name: review; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.review (
    id integer NOT NULL,
    member_id integer NOT NULL,
    product_id integer NOT NULL,
    rating integer NOT NULL,
    review_text text NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT chk_review_rating CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- TOC entry 229 (class 1259 OID 1130260)
-- Name: review_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.review_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5094 (class 0 OID 0)
-- Dependencies: 229
-- Name: review_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.review_id_seq OWNED BY public.review.id;


--
-- TOC entry 225 (class 1259 OID 1128436)
-- Name: sale_order; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order (
    id integer NOT NULL,
    member_id integer,
    order_datetime timestamp without time zone NOT NULL,
    status character varying(10)
);


--
-- TOC entry 226 (class 1259 OID 1128441)
-- Name: sale_order_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5095 (class 0 OID 0)
-- Dependencies: 226
-- Name: sale_order_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_id_seq OWNED BY public.sale_order.id;


--
-- TOC entry 227 (class 1259 OID 1128442)
-- Name: sale_order_item; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order_item (
    id integer NOT NULL,
    sale_order_id integer NOT NULL,
    product_id integer NOT NULL,
    quantity numeric NOT NULL
);


--
-- TOC entry 228 (class 1259 OID 1128451)
-- Name: sale_order_item_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_item_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5096 (class 0 OID 0)
-- Dependencies: 228
-- Name: sale_order_item_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_item_id_seq OWNED BY public.sale_order_item.id;


--
-- TOC entry 4905 (class 2604 OID 1130295)
-- Name: comment id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment ALTER COLUMN id SET DEFAULT nextval('public.comment_id_seq'::regclass);


--
-- TOC entry 4895 (class 2604 OID 1128452)
-- Name: member id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member ALTER COLUMN id SET DEFAULT nextval('public.member_id_seq'::regclass);


--
-- TOC entry 4896 (class 2604 OID 1128453)
-- Name: member_role id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role ALTER COLUMN id SET DEFAULT nextval('public.member_role_id_seq'::regclass);


--
-- TOC entry 4897 (class 2604 OID 1128454)
-- Name: product id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product ALTER COLUMN id SET DEFAULT nextval('public.product_id_seq'::regclass);


--
-- TOC entry 4902 (class 2604 OID 1130264)
-- Name: review id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review ALTER COLUMN id SET DEFAULT nextval('public.review_id_seq'::regclass);


--
-- TOC entry 4900 (class 2604 OID 1128455)
-- Name: sale_order id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order ALTER COLUMN id SET DEFAULT nextval('public.sale_order_id_seq'::regclass);


--
-- TOC entry 4901 (class 2604 OID 1128456)
-- Name: sale_order_item id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item ALTER COLUMN id SET DEFAULT nextval('public.sale_order_item_id_seq'::regclass);


--
-- TOC entry 4928 (class 2606 OID 1130307)
-- Name: comment comment_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT comment_pkey PRIMARY KEY (id);


--
-- TOC entry 4910 (class 2606 OID 1128458)
-- Name: member member_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_email_key UNIQUE (email);


--
-- TOC entry 4912 (class 2606 OID 1128460)
-- Name: member member_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_pkey PRIMARY KEY (id);


--
-- TOC entry 4916 (class 2606 OID 1128462)
-- Name: member_role member_role_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role
    ADD CONSTRAINT member_role_pkey PRIMARY KEY (id);


--
-- TOC entry 4914 (class 2606 OID 1128464)
-- Name: member member_username_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_username_key UNIQUE (username);


--
-- TOC entry 4918 (class 2606 OID 1128466)
-- Name: product product_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product
    ADD CONSTRAINT product_pkey PRIMARY KEY (id);


--
-- TOC entry 4924 (class 2606 OID 1130278)
-- Name: review review_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT review_pkey PRIMARY KEY (id);


--
-- TOC entry 4922 (class 2606 OID 1128468)
-- Name: sale_order_item sale_order_item_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT sale_order_item_pkey PRIMARY KEY (id);


--
-- TOC entry 4920 (class 2606 OID 1128470)
-- Name: sale_order sale_order_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT sale_order_pkey PRIMARY KEY (id);


--
-- TOC entry 4926 (class 2606 OID 1130280)
-- Name: review uq_review_member_product; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT uq_review_member_product UNIQUE (member_id, product_id);


--
-- TOC entry 4935 (class 2606 OID 1130313)
-- Name: comment fk_comment_member_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_member_id FOREIGN KEY (member_id) REFERENCES public.member(id);


--
-- TOC entry 4936 (class 2606 OID 1130318)
-- Name: comment fk_comment_parent_comment_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_parent_comment_id FOREIGN KEY (parent_comment_id) REFERENCES public.comment(id) ON DELETE CASCADE;


--
-- TOC entry 4937 (class 2606 OID 1130308)
-- Name: comment fk_comment_review_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_review_id FOREIGN KEY (review_id) REFERENCES public.review(id) ON DELETE CASCADE;


--
-- TOC entry 4929 (class 2606 OID 1128471)
-- Name: member fk_member_role_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT fk_member_role_id FOREIGN KEY (role) REFERENCES public.member_role(id);


--
-- TOC entry 4933 (class 2606 OID 1130281)
-- Name: review fk_review_member_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT fk_review_member_id FOREIGN KEY (member_id) REFERENCES public.member(id);


--
-- TOC entry 4934 (class 2606 OID 1130286)
-- Name: review fk_review_product_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT fk_review_product_id FOREIGN KEY (product_id) REFERENCES public.product(id);


--
-- TOC entry 4931 (class 2606 OID 1128476)
-- Name: sale_order_item fk_sale_order_item_product; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT fk_sale_order_item_product FOREIGN KEY (product_id) REFERENCES public.product(id);


--
-- TOC entry 4932 (class 2606 OID 1128481)
-- Name: sale_order_item fk_sale_order_item_sale_order; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT fk_sale_order_item_sale_order FOREIGN KEY (sale_order_id) REFERENCES public.sale_order(id);


--
-- TOC entry 4930 (class 2606 OID 1128486)
-- Name: sale_order fk_sale_order_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT fk_sale_order_member FOREIGN KEY (member_id) REFERENCES public.member(id);


-- Completed on 2027-01-03 01:59:12

--
-- PostgreSQL database dump complete
--

\unrestrict 4UJgf22moLl4TnK8y9BVLkrSh5T3atRKyai4v61hJqwV7p3kY5p3J7hkAxi4ibp

