--
-- PostgreSQL database dump
--

-- Dumped from database version 17.5 (Debian 17.5-1.pgdg110+1)
-- Dumped by pg_dump version 17.5 (Debian 17.5-1.pgdg110+1)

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
-- Name: tiger; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA tiger;


--
-- Name: tiger_data; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA tiger_data;


--
-- Name: topology; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA topology;


--
-- Name: SCHEMA topology; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON SCHEMA topology IS 'PostGIS Topology schema';


--
-- Name: fuzzystrmatch; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS fuzzystrmatch WITH SCHEMA public;


--
-- Name: EXTENSION fuzzystrmatch; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION fuzzystrmatch IS 'determine similarities and distance between strings';


--
-- Name: pgcrypto; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;


--
-- Name: EXTENSION pgcrypto; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION pgcrypto IS 'cryptographic functions';


--
-- Name: postgis; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS postgis WITH SCHEMA public;


--
-- Name: EXTENSION postgis; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION postgis IS 'PostGIS geometry and geography spatial types and functions';


--
-- Name: postgis_tiger_geocoder; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS postgis_tiger_geocoder WITH SCHEMA tiger;


--
-- Name: EXTENSION postgis_tiger_geocoder; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION postgis_tiger_geocoder IS 'PostGIS tiger geocoder and reverse geocoder';


--
-- Name: postgis_topology; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS postgis_topology WITH SCHEMA topology;


--
-- Name: EXTENSION postgis_topology; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION postgis_topology IS 'PostGIS topology spatial types and functions';


--
-- Name: prevent_ledger_mutation(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.prevent_ledger_mutation() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    RAISE EXCEPTION 'ledger_entries are append-only';
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: audit_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.audit_logs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    actor_user_id uuid,
    action character varying(128) NOT NULL,
    entity_type character varying(64),
    entity_id uuid,
    details text,
    ip_address character varying(64),
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: cart_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cart_items (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    cart_id uuid NOT NULL,
    product_id uuid NOT NULL,
    quantity bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT cart_items_quantity_check CHECK ((quantity > 0))
);


--
-- Name: carts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.carts (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: categories; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.categories (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    parent_id uuid,
    name_ar character varying(255) NOT NULL,
    name_en character varying(255),
    slug character varying(128) NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL,
    active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: farms; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.farms (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    seller_id uuid NOT NULL,
    name character varying(255) NOT NULL,
    city character varying(128),
    latitude double precision,
    longitude double precision,
    size_note character varying(255),
    description text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: flyway_schema_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flyway_schema_history (
    installed_rank integer NOT NULL,
    version character varying(50),
    description character varying(200) NOT NULL,
    type character varying(20) NOT NULL,
    script character varying(1000) NOT NULL,
    checksum integer,
    installed_by character varying(100) NOT NULL,
    installed_on timestamp without time zone DEFAULT now() NOT NULL,
    execution_time integer NOT NULL,
    success boolean NOT NULL
);


--
-- Name: inventory; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.inventory (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    product_id uuid NOT NULL,
    total_qty bigint DEFAULT 0 NOT NULL,
    reserved_qty bigint DEFAULT 0 NOT NULL,
    sold_qty bigint DEFAULT 0 NOT NULL,
    version bigint DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT inventory_check CHECK (((reserved_qty + sold_qty) <= total_qty)),
    CONSTRAINT inventory_reserved_qty_check CHECK ((reserved_qty >= 0)),
    CONSTRAINT inventory_sold_qty_check CHECK ((sold_qty >= 0)),
    CONSTRAINT inventory_total_qty_check CHECK ((total_qty >= 0))
);


--
-- Name: inventory_reservations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.inventory_reservations (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    seller_order_id uuid NOT NULL,
    order_item_id uuid NOT NULL,
    product_id uuid NOT NULL,
    quantity bigint NOT NULL,
    status character varying(16) DEFAULT 'ACTIVE'::character varying NOT NULL,
    expires_at timestamp with time zone NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT inventory_reservations_quantity_check CHECK ((quantity > 0)),
    CONSTRAINT inventory_reservations_status_check CHECK (((status)::text = ANY ((ARRAY['ACTIVE'::character varying, 'RELEASED'::character varying, 'CONFIRMED'::character varying, 'EXPIRED'::character varying])::text[])))
);


--
-- Name: ledger_entries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ledger_entries (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    journal_id uuid NOT NULL,
    account_code character varying(128) NOT NULL,
    debit_minor bigint DEFAULT 0 NOT NULL,
    credit_minor bigint DEFAULT 0 NOT NULL,
    reference_type character varying(64) NOT NULL,
    reference_id uuid,
    parent_order_id uuid,
    seller_id uuid,
    description text,
    idempotency_key character varying(255) NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ledger_entries_check CHECK ((((debit_minor > 0) AND (credit_minor = 0)) OR ((credit_minor > 0) AND (debit_minor = 0)))),
    CONSTRAINT ledger_entries_credit_minor_check CHECK ((credit_minor >= 0)),
    CONSTRAINT ledger_entries_debit_minor_check CHECK ((debit_minor >= 0))
);


--
-- Name: notifications; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notifications (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    type character varying(64) NOT NULL,
    title text NOT NULL,
    body text,
    reference_type character varying(64),
    reference_id uuid,
    is_read boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: order_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.order_items (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    seller_order_id uuid NOT NULL,
    product_id uuid NOT NULL,
    product_name character varying(255) NOT NULL,
    unit character varying(16) NOT NULL,
    unit_price_minor bigint NOT NULL,
    quantity bigint NOT NULL,
    line_total_minor bigint NOT NULL,
    CONSTRAINT order_items_quantity_check CHECK ((quantity > 0))
);


--
-- Name: outbox_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.outbox_events (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    aggregate_type character varying(64) NOT NULL,
    aggregate_id uuid,
    event_type character varying(128) NOT NULL,
    payload text NOT NULL,
    status character varying(16) DEFAULT 'PENDING'::character varying NOT NULL,
    attempts integer DEFAULT 0 NOT NULL,
    last_error text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    processed_at timestamp with time zone,
    CONSTRAINT outbox_events_status_check CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'SENT'::character varying, 'FAILED'::character varying])::text[])))
);


--
-- Name: parent_orders; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.parent_orders (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    buyer_id uuid NOT NULL,
    status character varying(24) DEFAULT 'PENDING'::character varying NOT NULL,
    partially_fulfilled boolean DEFAULT false NOT NULL,
    total_minor bigint NOT NULL,
    commission_total_minor bigint DEFAULT 0 NOT NULL,
    shipping_total_minor bigint DEFAULT 0 NOT NULL,
    payment_method character varying(24),
    buyer_name character varying(255),
    buyer_phone character varying(32),
    delivery_city character varying(128),
    delivery_address text,
    notes text,
    idempotency_key character varying(128) NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    completed_at timestamp with time zone,
    CONSTRAINT parent_orders_status_check CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'ACCEPTED'::character varying, 'REJECTED'::character varying, 'AWAITING_PAYMENT'::character varying, 'PAID'::character varying, 'PREPARING'::character varying, 'READY_FOR_DELIVERY'::character varying, 'IN_DELIVERY'::character varying, 'COMPLETED'::character varying, 'CANCELLED'::character varying, 'REFUNDED'::character varying, 'DISPUTED'::character varying])::text[]))),
    CONSTRAINT parent_orders_total_minor_check CHECK ((total_minor >= 0))
);


--
-- Name: payments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.payments (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    parent_order_id uuid NOT NULL,
    attempt_no integer DEFAULT 1 NOT NULL,
    status character varying(24) DEFAULT 'INITIATED'::character varying NOT NULL,
    method character varying(24),
    amount_minor bigint NOT NULL,
    external_reference character varying(128),
    receipt_url text,
    receipt_notes text,
    submitted_by uuid,
    submitted_at timestamp with time zone,
    verified_by uuid,
    verified_at timestamp with time zone,
    rejection_reason text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    version bigint DEFAULT 0 NOT NULL,
    CONSTRAINT payments_amount_minor_check CHECK ((amount_minor >= 0)),
    CONSTRAINT payments_status_check CHECK (((status)::text = ANY ((ARRAY['INITIATED'::character varying, 'PENDING_VERIFICATION'::character varying, 'VERIFIED'::character varying, 'FAILED'::character varying, 'REJECTED'::character varying, 'EXPIRED'::character varying, 'REFUNDED'::character varying, 'PARTIALLY_REFUNDED'::character varying])::text[])))
);


--
-- Name: platform_settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.platform_settings (
    setting_key character varying(128) NOT NULL,
    setting_value character varying(512) NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: products; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.products (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    store_id uuid NOT NULL,
    seller_id uuid NOT NULL,
    category_id uuid NOT NULL,
    name character varying(255) NOT NULL,
    description text,
    unit character varying(16) NOT NULL,
    price_minor bigint NOT NULL,
    image_url text,
    status character varying(20) DEFAULT 'DRAFT'::character varying NOT NULL,
    moderation_reason text,
    reviewed_by uuid,
    reviewed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    version bigint DEFAULT 0 NOT NULL,
    CONSTRAINT products_price_minor_check CHECK ((price_minor > 0)),
    CONSTRAINT products_status_check CHECK (((status)::text = ANY ((ARRAY['DRAFT'::character varying, 'UNDER_REVIEW'::character varying, 'PUBLISHED'::character varying, 'REJECTED'::character varying, 'SUSPENDED'::character varying])::text[]))),
    CONSTRAINT products_unit_check CHECK (((unit)::text = ANY ((ARRAY['KG'::character varying, 'TON'::character varying, 'PIECE'::character varying, 'SACK'::character varying, 'BUNDLE'::character varying, 'LITER'::character varying])::text[])))
);


--
-- Name: reviews; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.reviews (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    product_id uuid NOT NULL,
    buyer_id uuid NOT NULL,
    seller_order_id uuid,
    rating integer NOT NULL,
    comment text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT reviews_rating_check CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- Name: seller_orders; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.seller_orders (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    parent_order_id uuid NOT NULL,
    seller_id uuid NOT NULL,
    store_id uuid NOT NULL,
    status character varying(24) DEFAULT 'PENDING'::character varying NOT NULL,
    subtotal_minor bigint NOT NULL,
    commission_minor bigint DEFAULT 0 NOT NULL,
    commission_rate_bps integer DEFAULT 0 NOT NULL,
    shipping_minor bigint DEFAULT 0 NOT NULL,
    rejection_reason text,
    dispute_reason text,
    accepted_at timestamp with time zone,
    completed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT seller_orders_commission_minor_check CHECK ((commission_minor >= 0)),
    CONSTRAINT seller_orders_shipping_minor_check CHECK ((shipping_minor >= 0)),
    CONSTRAINT seller_orders_status_check CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'ACCEPTED'::character varying, 'REJECTED'::character varying, 'AWAITING_PAYMENT'::character varying, 'PAID'::character varying, 'PREPARING'::character varying, 'READY_FOR_DELIVERY'::character varying, 'IN_DELIVERY'::character varying, 'COMPLETED'::character varying, 'CANCELLED'::character varying, 'REFUNDED'::character varying, 'DISPUTED'::character varying])::text[]))),
    CONSTRAINT seller_orders_subtotal_minor_check CHECK ((subtotal_minor >= 0))
);


--
-- Name: seller_profiles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.seller_profiles (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    status character varying(24) DEFAULT 'REGISTERED'::character varying NOT NULL,
    business_name character varying(255) NOT NULL,
    description text,
    city character varying(128),
    contact_phone character varying(32),
    documents_note text,
    rejection_reason text,
    reviewed_by uuid,
    reviewed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT seller_profiles_status_check CHECK (((status)::text = ANY ((ARRAY['REGISTERED'::character varying, 'PROFILE_COMPLETED'::character varying, 'PENDING_VERIFICATION'::character varying, 'APPROVED'::character varying, 'REJECTED'::character varying, 'SUSPENDED'::character varying])::text[])))
);


--
-- Name: settlements; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.settlements (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    seller_id uuid NOT NULL,
    status character varying(24) DEFAULT 'REQUESTED'::character varying NOT NULL,
    amount_minor bigint NOT NULL,
    transfer_reference character varying(128),
    transfer_method character varying(64),
    notes text,
    rejection_reason text,
    requested_by uuid NOT NULL,
    reviewed_by uuid,
    reviewed_at timestamp with time zone,
    paid_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT settlements_amount_minor_check CHECK ((amount_minor >= 0)),
    CONSTRAINT settlements_status_check CHECK (((status)::text = ANY ((ARRAY['REQUESTED'::character varying, 'UNDER_REVIEW'::character varying, 'APPROVED'::character varying, 'REJECTED'::character varying, 'PROCESSING'::character varying, 'COMPLETED'::character varying, 'CANCELLED'::character varying])::text[])))
);


--
-- Name: stock_adjustments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stock_adjustments (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    product_id uuid NOT NULL,
    delta_qty bigint NOT NULL,
    reason text NOT NULL,
    adjusted_by uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: stores; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stores (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    seller_id uuid NOT NULL,
    name character varying(255) NOT NULL,
    slug character varying(128) NOT NULL,
    description text,
    logo_url text,
    city character varying(128),
    latitude double precision,
    longitude double precision,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: user_addresses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_addresses (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    label character varying(64),
    city character varying(128) NOT NULL,
    address_line text NOT NULL,
    phone character varying(32),
    is_default boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    full_name character varying(255) NOT NULL,
    email character varying(255) NOT NULL,
    phone character varying(32),
    password_hash character varying(255) NOT NULL,
    role character varying(32) NOT NULL,
    account_type character varying(16) DEFAULT 'INDIVIDUAL'::character varying NOT NULL,
    business_name character varying(255),
    enabled boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT users_account_type_check CHECK (((account_type)::text = ANY ((ARRAY['INDIVIDUAL'::character varying, 'BUSINESS'::character varying])::text[]))),
    CONSTRAINT users_role_check CHECK (((role)::text = ANY ((ARRAY['BUYER'::character varying, 'SELLER'::character varying, 'OPERATIONS_ADMIN'::character varying, 'FINANCIAL_ADMIN'::character varying, 'PLATFORM_ADMIN'::character varying])::text[])))
);


--
-- Data for Name: audit_logs; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.audit_logs (id, actor_user_id, action, entity_type, entity_id, details, ip_address, created_at) FROM stdin;
1216d328-98f4-45ce-8fc3-2d3ab2b94d5a	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.041048+00
d70de6c7-fc9a-443e-8d8c-230438650dca	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	24f26b37-43f3-445f-9a45-233efb110eb2	sellers=1, totalMinor=90000	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.279118+00
68d00715-beb7-41b3-92cb-fc36d4f88e33	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.400528+00
a30890b3-cfa1-4b05-aea4-3bb2095fc360	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_ACCEPTED	SellerOrder	e8eb5bae-4a90-4243-886d-c49a4558fd61	\N	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.429496+00
ed845dc6-2c31-4304-82a6-aa0ddbb2e6b0	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_RECEIPT_SUBMITTED	Payment	33961419-11fd-40fd-a6c4-cf4016e889b5	reference=SMOKE-8f368366	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.548193+00
d1e930c6-c541-42c1-a96e-a3470afcded1	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.626578+00
7d7b80d7-456a-4ede-a97e-a50715a3e64d	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_VERIFIED	Payment	33961419-11fd-40fd-a6c4-cf4016e889b5	amountMinor=90000	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.713918+00
431d7578-d542-4965-8130-b5d79ad3cc76	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_PREPARING	SellerOrder	e8eb5bae-4a90-4243-886d-c49a4558fd61	\N	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.778781+00
51d92a91-2c4d-4997-b103-eb0ead95e008	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_READY	SellerOrder	e8eb5bae-4a90-4243-886d-c49a4558fd61	\N	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.805391+00
1d5b9ca7-8bff-4252-b2a5-e06dbc1619e9	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_IN_DELIVERY	SellerOrder	e8eb5bae-4a90-4243-886d-c49a4558fd61	\N	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.832791+00
fd47e863-fe39-4019-a103-0965372f6cd2	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_COMPLETED	SellerOrder	e8eb5bae-4a90-4243-886d-c49a4558fd61	\N	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.867961+00
4947a8ff-5273-4bc5-bc64-53f7675080da	f056f2c6-1f2d-4a04-82dc-622fae50f009	SETTLEMENT_REQUESTED	Settlement	f73c40bc-6591-44e0-ad00-ce7d955bba32	amountMinor=85500	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.926654+00
dd36b97b-a630-4050-975f-5b975c213cd4	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_APPROVED	Settlement	f73c40bc-6591-44e0-ad00-ce7d955bba32	amountMinor=85500	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.948129+00
96353a5e-e699-4968-9a62-39e6e8ef4f43	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_PROCESSING	Settlement	f73c40bc-6591-44e0-ad00-ce7d955bba32	\N	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.963867+00
6f095172-9e3e-458c-bd00-65ef87283453	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_COMPLETED	Settlement	f73c40bc-6591-44e0-ad00-ce7d955bba32	transferReference=BANK-b97ddcf8	0:0:0:0:0:0:0:1	2026-12-20 10:16:01.980926+00
c9dc5097-f4e2-4964-a892-944a7c2d4f4b	e1eb0b4f-8d07-4916-9494-9daec41bd771	AUTH_LOGIN	User	e1eb0b4f-8d07-4916-9494-9daec41bd771	\N	0:0:0:0:0:0:0:1	2026-12-20 10:16:02.060925+00
c98635f8-77e0-4228-92fc-16a2aed5599b	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 10:39:55.28716+00
58742736-8d14-40e2-9405-fe576035e945	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	6c5c483d-3f84-422f-a426-1705bed01e58	sellers=1, totalMinor=90000	172.19.0.1	2026-12-20 10:39:55.518429+00
8ae9d2b4-a35e-45c0-a696-a6e5ed709423	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 10:39:55.642898+00
44af5ed6-6388-46fe-8de6-152153d13dcc	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_ACCEPTED	SellerOrder	b48cf7a2-c72c-4cd6-9bcb-001d24e33940	\N	172.19.0.1	2026-12-20 10:39:55.668055+00
febf27c2-ee95-49eb-b79d-cad3cdd9f5e1	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_RECEIPT_SUBMITTED	Payment	e97f78f6-c805-4cb9-82ee-bb72a2fc89c4	reference=SMOKE-ac509710	172.19.0.1	2026-12-20 10:39:56.402933+00
dafd8b16-2fa4-4af1-bf43-85c80e2fd3e1	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 10:39:56.483442+00
700b6ab8-182e-47f9-8751-49a90314a3df	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_VERIFIED	Payment	e97f78f6-c805-4cb9-82ee-bb72a2fc89c4	amountMinor=90000	172.19.0.1	2026-12-20 10:39:56.507258+00
14cd245b-8902-47de-9422-980f3dae6c03	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_PREPARING	SellerOrder	b48cf7a2-c72c-4cd6-9bcb-001d24e33940	\N	172.19.0.1	2026-12-20 10:39:56.560608+00
e85e7c5c-a992-4498-b3d4-a548d490fd16	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_READY	SellerOrder	b48cf7a2-c72c-4cd6-9bcb-001d24e33940	\N	172.19.0.1	2026-12-20 10:39:56.58139+00
870d53aa-b6e6-4b13-aa0a-33ab4f3d581c	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_IN_DELIVERY	SellerOrder	b48cf7a2-c72c-4cd6-9bcb-001d24e33940	\N	172.19.0.1	2026-12-20 10:39:56.601916+00
355b8a4f-a736-449f-a1b3-f180421d4367	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_COMPLETED	SellerOrder	b48cf7a2-c72c-4cd6-9bcb-001d24e33940	\N	172.19.0.1	2026-12-20 10:39:56.625313+00
b6ff5f8f-0d64-4f85-8f1a-a3c533560111	f056f2c6-1f2d-4a04-82dc-622fae50f009	SETTLEMENT_REQUESTED	Settlement	34e16fc1-8093-43b8-bced-8b7f702d2f58	amountMinor=85500	172.19.0.1	2026-12-20 10:39:56.67294+00
217ab987-b47c-4080-b6e5-b20c71285d5e	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_APPROVED	Settlement	34e16fc1-8093-43b8-bced-8b7f702d2f58	amountMinor=85500	172.19.0.1	2026-12-20 10:39:56.690214+00
50318a5a-399b-446f-8759-fc92921cad7e	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_PROCESSING	Settlement	34e16fc1-8093-43b8-bced-8b7f702d2f58	\N	172.19.0.1	2026-12-20 10:39:56.702474+00
47ad9c34-d009-4bd4-83b2-e7e8c9dce08b	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_COMPLETED	Settlement	34e16fc1-8093-43b8-bced-8b7f702d2f58	transferReference=BANK-47fa72f1	172.19.0.1	2026-12-20 10:39:56.718181+00
570f61c9-bd8f-4581-bf62-2479ae8186fb	e1eb0b4f-8d07-4916-9494-9daec41bd771	AUTH_LOGIN	User	e1eb0b4f-8d07-4916-9494-9daec41bd771	\N	172.19.0.1	2026-12-20 10:39:56.794911+00
f97ac297-f5e6-485c-98fb-bb3773b79359	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 10:40:39.367798+00
046acd38-3abb-451a-9818-102fa62d74e4	e1eb0b4f-8d07-4916-9494-9daec41bd771	AUTH_LOGIN	User	e1eb0b4f-8d07-4916-9494-9daec41bd771	\N	172.19.0.1	2026-12-20 10:40:39.43146+00
380da8e6-8d9e-431d-a958-73002cd25e49	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	1ac6b71e-a8fa-43ce-a8c2-c095806e3d83	sellers=1, totalMinor=900000	172.19.0.1	2026-12-20 10:40:42.282837+00
12421122-f1dc-481b-bfef-279b8d02406d	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 10:41:25.554788+00
fce2d071-3e6c-45b1-8135-cfd75d710102	e1eb0b4f-8d07-4916-9494-9daec41bd771	AUTH_LOGIN	User	e1eb0b4f-8d07-4916-9494-9daec41bd771	\N	172.19.0.1	2026-12-20 10:41:25.625782+00
2f178785-44ad-49e1-9ce4-7d7346a84a0b	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CANCELLED	ParentOrder	1ac6b71e-a8fa-43ce-a8c2-c095806e3d83	by buyer	172.19.0.1	2026-12-20 10:41:25.647625+00
c7128f19-c73d-408a-a4d5-896d31d0a4c7	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 10:41:42.237549+00
4ad5c838-03c9-4ec1-94ed-625ec780b4af	e1eb0b4f-8d07-4916-9494-9daec41bd771	AUTH_LOGIN	User	e1eb0b4f-8d07-4916-9494-9daec41bd771	\N	172.19.0.1	2026-12-20 10:41:42.298603+00
9abc41e7-99a8-4d30-81e1-0c82e66888be	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 10:42:11.360263+00
e3df9c04-9137-4d64-b7e3-891a891f881c	e1eb0b4f-8d07-4916-9494-9daec41bd771	AUTH_LOGIN	User	e1eb0b4f-8d07-4916-9494-9daec41bd771	\N	172.19.0.1	2026-12-20 10:42:11.431078+00
7a1f02d8-3bf7-460e-9768-888dceff55e1	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	87c9ab2a-b63a-42cc-ae1a-67380cbdb4db	sellers=1, totalMinor=900000	172.19.0.1	2026-12-20 10:42:13.861155+00
73700501-a59d-4e46-9c7e-bc0d93550b3c	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CANCELLED	ParentOrder	87c9ab2a-b63a-42cc-ae1a-67380cbdb4db	by buyer	172.19.0.1	2026-12-20 10:42:13.988506+00
8559757c-ffa6-4b17-8d6e-62008b584f97	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 10:42:40.678419+00
61f263af-6f3a-424b-9027-1630d894a133	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 10:42:56.233749+00
ed8c5ff7-a0df-4bfe-bdbc-af2d3ee0249d	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 10:46:14.364774+00
2bfe575b-37bd-464a-8973-134f302accde	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 10:46:28.259873+00
57e4d86d-c5a1-477b-82ed-b729c8f6fc5e	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 10:49:08.887664+00
862d0112-01e0-4858-9a75-535d246b404b	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 10:49:45.459973+00
41a1d396-4f43-4406-9cb1-b269a4d04c6e	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	295fd15e-d8be-41e7-9179-17c3a8ef6b01	sellers=1, totalMinor=90000	172.19.0.1	2026-12-20 10:49:45.59518+00
5fe16eba-4642-4c2e-b122-baa074791114	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 10:49:45.710316+00
0d05a7d5-3c94-4659-b4d1-60b6ff0c21c7	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_ACCEPTED	SellerOrder	03dca6eb-a75e-4962-9732-9fe8bfb9d786	\N	172.19.0.1	2026-12-20 10:49:45.735042+00
0cf45525-5f32-44eb-baff-bb113ae0c7c5	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_RECEIPT_SUBMITTED	Payment	64016009-f976-4aa2-8414-a8e8ab8689bd	reference=SMOKE-abe67975	172.19.0.1	2026-12-20 10:49:46.091464+00
7fe52c9c-467d-4108-b493-7b1da0f62cf5	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 10:49:46.174155+00
b42c6337-e30b-4e9e-8302-5498cd016d16	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_VERIFIED	Payment	64016009-f976-4aa2-8414-a8e8ab8689bd	amountMinor=90000	172.19.0.1	2026-12-20 10:49:46.198197+00
5fbd1973-b88a-4b68-bf26-9b845bef21fa	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_PREPARING	SellerOrder	03dca6eb-a75e-4962-9732-9fe8bfb9d786	\N	172.19.0.1	2026-12-20 10:49:46.242685+00
7249eb75-d58c-43bb-88b9-1680a4030781	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_READY	SellerOrder	03dca6eb-a75e-4962-9732-9fe8bfb9d786	\N	172.19.0.1	2026-12-20 10:49:46.262631+00
688f7581-cdf6-483b-94ba-d5d6e935955d	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_IN_DELIVERY	SellerOrder	03dca6eb-a75e-4962-9732-9fe8bfb9d786	\N	172.19.0.1	2026-12-20 10:49:46.283307+00
4bda9b03-fce5-4ce8-aafd-5ee03ac8cb01	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_COMPLETED	SellerOrder	03dca6eb-a75e-4962-9732-9fe8bfb9d786	\N	172.19.0.1	2026-12-20 10:49:46.308569+00
1a1c8a97-43e6-4ffb-90be-6635d7e76c44	f056f2c6-1f2d-4a04-82dc-622fae50f009	SETTLEMENT_REQUESTED	Settlement	85b2ba6a-e96e-44d1-9de1-1e034f012bb0	amountMinor=85500	172.19.0.1	2026-12-20 10:49:46.356697+00
0be46709-19c8-4ce4-9a90-22863f6f35ef	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_APPROVED	Settlement	85b2ba6a-e96e-44d1-9de1-1e034f012bb0	amountMinor=85500	172.19.0.1	2026-12-20 10:49:46.374212+00
2182c252-8b90-463a-842e-cf309f1c0ce9	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_PROCESSING	Settlement	85b2ba6a-e96e-44d1-9de1-1e034f012bb0	\N	172.19.0.1	2026-12-20 10:49:46.386833+00
e51aeb33-1673-4f43-a0c4-57fafcb476d1	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_COMPLETED	Settlement	85b2ba6a-e96e-44d1-9de1-1e034f012bb0	transferReference=BANK-0eaa0985	172.19.0.1	2026-12-20 10:49:46.403484+00
bac2029f-b589-49be-b1b5-a6aa255ca542	e1eb0b4f-8d07-4916-9494-9daec41bd771	AUTH_LOGIN	User	e1eb0b4f-8d07-4916-9494-9daec41bd771	\N	172.19.0.1	2026-12-20 10:49:46.478963+00
778de7ae-23df-4861-8707-eb864db062c8	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 10:54:27.523433+00
7d50dcb3-19d8-4bbc-bccb-8f7427e67208	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	e8901088-784b-428d-b0d6-4bc7db5fac2e	sellers=1, totalMinor=900000	172.19.0.1	2026-12-20 10:54:28.318723+00
a11583a9-9e05-4609-bde2-2c67a85e86d5	e1eb0b4f-8d07-4916-9494-9daec41bd771	AUTH_LOGIN	User	e1eb0b4f-8d07-4916-9494-9daec41bd771	\N	172.19.0.1	2026-12-20 10:54:29.365208+00
64d83d8b-d164-4775-9c53-d51f12d65192	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 10:54:35.310421+00
8a539b01-e942-4bbb-9d0e-57c16553efa5	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 10:54:57.002661+00
2f14baa6-cbd9-45ab-9cb7-10308220745a	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 10:57:08.859311+00
9f6cd29c-b830-40ee-bb02-5cde8d00f8dd	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CANCELLED	ParentOrder	e8901088-784b-428d-b0d6-4bc7db5fac2e	by buyer	172.19.0.1	2026-12-20 10:57:08.908258+00
d119db98-b1b7-46e6-b161-30432471ece7	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 10:57:48.346295+00
c01f0a94-f5c4-4225-a114-e529ba71dd8f	e1eb0b4f-8d07-4916-9494-9daec41bd771	AUTH_LOGIN	User	e1eb0b4f-8d07-4916-9494-9daec41bd771	\N	172.19.0.1	2026-12-20 10:57:49.447605+00
b5332974-3104-4c1a-9ab4-bc81bbd70db6	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 10:57:49.845936+00
0fe8f3af-6cdc-4ea8-9f47-26b6f6d3d2eb	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 10:58:24.382943+00
0af019bf-29eb-466e-90b9-be124aed1a63	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	ade1eebe-5b6c-42fe-a346-11be137917be	sellers=1, totalMinor=900000	172.19.0.1	2026-12-20 10:58:25.180447+00
f37cff11-73c7-417d-9bb2-a5d416f5a5a1	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CANCELLED	ParentOrder	ade1eebe-5b6c-42fe-a346-11be137917be	by buyer	172.19.0.1	2026-12-20 10:58:25.288278+00
33ddaaac-defd-44fe-9396-3650495cc954	e1eb0b4f-8d07-4916-9494-9daec41bd771	AUTH_LOGIN	User	e1eb0b4f-8d07-4916-9494-9daec41bd771	\N	172.19.0.1	2026-12-20 10:58:25.597223+00
9e9c8774-e0a2-4188-bd93-379bcd9c66d7	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 10:58:26.126594+00
0cdf7688-8fa5-4271-a254-ce6d4323f972	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 11:04:13.037167+00
b2c60d2d-027d-4223-aedf-785d139e7415	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	ecb1268e-a382-4d18-ba05-a9fffe63e45c	sellers=1, totalMinor=90000	172.19.0.1	2026-12-20 11:04:13.095951+00
d75ee2f5-5bd4-436f-96f7-b27271e098f9	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 11:04:13.190591+00
72b3ce3c-143f-488d-acea-9495a62fb84f	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_ACCEPTED	SellerOrder	910845d5-48fb-4cd6-b3da-f42908c0fcf4	\N	172.19.0.1	2026-12-20 11:04:13.207502+00
b526c78c-f36c-4f53-92db-0a7b64900ddf	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_RECEIPT_SUBMITTED	Payment	fc2575a9-7c2c-408b-aae8-73c2cdf2381d	reference=SMOKE-23e600f1	172.19.0.1	2026-12-20 11:04:13.53453+00
50539b8c-913f-493d-825d-f57c2e4f9bda	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 11:04:13.631536+00
1e0f4226-66c2-4463-971b-2d8ee4d1f87d	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_VERIFIED	Payment	fc2575a9-7c2c-408b-aae8-73c2cdf2381d	amountMinor=90000	172.19.0.1	2026-12-20 11:04:13.648778+00
b251bee7-197e-4246-96d7-7904604ae219	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_PREPARING	SellerOrder	910845d5-48fb-4cd6-b3da-f42908c0fcf4	\N	172.19.0.1	2026-12-20 11:04:13.680659+00
bdb2641c-d8c4-4f96-a306-fc510699e32d	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_READY	SellerOrder	910845d5-48fb-4cd6-b3da-f42908c0fcf4	\N	172.19.0.1	2026-12-20 11:04:13.698544+00
fe3a694d-026f-490e-acec-f370ae57b828	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_IN_DELIVERY	SellerOrder	910845d5-48fb-4cd6-b3da-f42908c0fcf4	\N	172.19.0.1	2026-12-20 11:04:13.71847+00
df2ce51d-e498-4d1a-9658-b7379102d9df	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_COMPLETED	SellerOrder	910845d5-48fb-4cd6-b3da-f42908c0fcf4	\N	172.19.0.1	2026-12-20 11:04:13.738706+00
dc4ee1d6-5cbd-4a06-ae02-295f02372fa4	f056f2c6-1f2d-4a04-82dc-622fae50f009	SETTLEMENT_REQUESTED	Settlement	5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3	amountMinor=85500	172.19.0.1	2026-12-20 11:04:13.774039+00
cae7ad6e-e464-42a6-8da8-5a590a2903a1	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_APPROVED	Settlement	5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3	amountMinor=85500	172.19.0.1	2026-12-20 11:04:13.787344+00
f6b7070f-ddb8-4ac0-9320-a4904834fa1e	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_PROCESSING	Settlement	5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3	\N	172.19.0.1	2026-12-20 11:04:13.797789+00
e041aad5-73c4-4377-a6aa-a53d3b998a96	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_COMPLETED	Settlement	5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3	transferReference=BANK-0bda2a93	172.19.0.1	2026-12-20 11:04:13.809271+00
ac1c0225-dea4-478b-8df4-d8deb4f7d93b	e1eb0b4f-8d07-4916-9494-9daec41bd771	AUTH_LOGIN	User	e1eb0b4f-8d07-4916-9494-9daec41bd771	\N	172.19.0.1	2026-12-20 11:04:13.889557+00
0143cf9b-3aeb-4e9d-b4fa-add4554664e5	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 11:13:00.520227+00
dbcd4eec-c4a6-4306-94e0-4cff576cd6b8	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 11:19:42.756181+00
e7b88343-4311-41f9-9795-8f9e69a3e449	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	d0349a17-3c9a-4cb6-94d0-f25658e4e962	sellers=1, totalMinor=90000	172.19.0.1	2026-12-20 11:20:21.396963+00
8c080bfe-f59c-4c08-ac26-023e0326c560	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_RECEIPT_SUBMITTED	Payment	176950c8-e737-465a-9e5b-b5dd8904722a	reference=BANK-VISUAL-1797765627359	172.19.0.1	2026-12-20 11:20:34.454913+00
f4363e22-2a03-4ef7-a68b-f2065dc3e777	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 11:20:35.03765+00
28ea513a-68b0-4289-8f9c-315d13633867	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 11:20:35.11405+00
b4a06ecc-c3f4-4084-ac12-4ab87817519f	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_ACCEPTED	SellerOrder	980440a4-94ad-4e6a-b5b9-a860c6ef71fe	\N	172.19.0.1	2026-12-20 11:20:35.172048+00
c6dafd8c-4b4b-42dc-879f-2d477b9ff7e8	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_VERIFIED	Payment	176950c8-e737-465a-9e5b-b5dd8904722a	amountMinor=90000	172.19.0.1	2026-12-20 11:20:35.219091+00
4ef496c3-e231-46dd-93f0-4ac051e7f7c4	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 11:20:35.818056+00
0076e2b4-693b-4fcf-a3a9-3e793b8f28e3	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_PREPARING	SellerOrder	980440a4-94ad-4e6a-b5b9-a860c6ef71fe	\N	172.19.0.1	2026-12-20 11:20:35.839452+00
fa0c607b-491c-453a-81da-6b33a8924889	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_READY	SellerOrder	980440a4-94ad-4e6a-b5b9-a860c6ef71fe	\N	172.19.0.1	2026-12-20 11:20:35.860952+00
6796be57-851d-42d7-9192-39ebbde4e00a	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_IN_DELIVERY	SellerOrder	980440a4-94ad-4e6a-b5b9-a860c6ef71fe	\N	172.19.0.1	2026-12-20 11:20:35.884019+00
ccc266ea-35ea-4728-80c7-e47f79a6d7f4	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_COMPLETED	SellerOrder	980440a4-94ad-4e6a-b5b9-a860c6ef71fe	\N	172.19.0.1	2026-12-20 11:20:38.210845+00
d1028b33-7219-40e9-882a-34724b6dcb44	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 11:23:34.925065+00
7616c21f-0222-4be9-b823-058a243e49ce	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	c5d52953-e384-485d-961c-4460d1d4fda9	sellers=1, totalMinor=45000	172.19.0.1	2026-12-20 11:23:35.163132+00
eeb477c4-d91a-44a2-b38f-87e8e3a2418e	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_RECEIPT_SUBMITTED	Payment	92e25207-4d84-42c0-b7bc-2b3ea43888be	reference=SELLER-VIS-1797765815201	172.19.0.1	2026-12-20 11:23:35.249511+00
02b07d31-b621-4ba4-b1b6-cc6b02482311	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 11:23:49.693439+00
303d1b6f-1d28-426a-b8bc-f4bde9d5d36b	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 11:25:13.905286+00
599ddba9-b216-4ec0-bc5b-5d6c44762fd9	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	d6e74712-dead-4b47-937b-4bf2a09e8487	sellers=1, totalMinor=45000	172.19.0.1	2026-12-20 11:25:14.179444+00
52b4663f-a677-4667-8a89-691fdc79ae0c	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_RECEIPT_SUBMITTED	Payment	82ce944f-ec25-4198-9e5d-bc9d69e52a18	reference=SELLER-VIS-1797765914204	172.19.0.1	2026-12-20 11:25:14.253639+00
4d2865e3-9a5a-40ae-953f-29fced61ccbe	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 11:25:32.257002+00
7a2ba0a4-6574-4c6f-84b0-ffe59f7bf6d6	f056f2c6-1f2d-4a04-82dc-622fae50f009	PRODUCT_CREATED	Product	dbec86b1-cf27-42d0-b63d-b13e5de1a1f7	منتج بصري 1797765913809	172.19.0.1	2026-12-20 11:25:57.217646+00
c3476550-3538-4d36-aad7-a5f58a31f946	f056f2c6-1f2d-4a04-82dc-622fae50f009	PRODUCT_UPDATED	Product	dbec86b1-cf27-42d0-b63d-b13e5de1a1f7	coreChanged=true	172.19.0.1	2026-12-20 11:26:10.48348+00
9743326e-6c87-44c8-a82e-9a8d766b0a25	f056f2c6-1f2d-4a04-82dc-622fae50f009	INVENTORY_ADJUSTED	Inventory	a87ef410-f0de-4e10-95d2-f1ad5dc5d20c	delta=5, reason=جرد بصري	172.19.0.1	2026-12-20 11:26:21.875213+00
a0f0a2d9-69ad-437c-b376-177233203b98	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 11:27:44.107008+00
a23c34cc-1fbc-4f60-b3b5-07ead38a1261	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	57fc271a-0000-4215-af7d-df38fa52bfe8	sellers=1, totalMinor=45000	172.19.0.1	2026-12-20 11:27:44.299358+00
9f630d61-ad7d-4746-876f-b782e32d91d6	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_RECEIPT_SUBMITTED	Payment	51d445ca-2fb5-4772-b6b6-3a1c32a615da	reference=SELLER-VIS-1797766064309	172.19.0.1	2026-12-20 11:27:44.354231+00
4082b0e3-6035-42be-903b-b5222e252b5e	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 11:27:59.165696+00
43432b2a-f739-40eb-9e25-66387a0d0358	f056f2c6-1f2d-4a04-82dc-622fae50f009	PRODUCT_CREATED	Product	f31992c8-b256-43a3-893f-3feb2186b9db	منتج بصري 1797766064007	172.19.0.1	2026-12-20 11:28:23.638098+00
9b127b59-b546-4673-a3b9-4699552b4d41	f056f2c6-1f2d-4a04-82dc-622fae50f009	PRODUCT_UPDATED	Product	f31992c8-b256-43a3-893f-3feb2186b9db	coreChanged=true	172.19.0.1	2026-12-20 11:28:37.150432+00
eb90c56b-d263-4caf-9a68-c5e1b45c889a	f056f2c6-1f2d-4a04-82dc-622fae50f009	INVENTORY_ADJUSTED	Inventory	5ef966eb-edb6-4667-a2aa-227226532d3d	delta=5, reason=جرد بصري	172.19.0.1	2026-12-20 11:28:48.634737+00
8674e178-5fb3-465d-8ce5-e8dfb4564a94	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_ACCEPTED	SellerOrder	cb7f9af0-9c31-426f-bbd0-d76aad038546	\N	172.19.0.1	2026-12-20 11:28:53.638844+00
6e0bca59-e84c-408c-95f7-7b48768e9648	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 11:28:54.36402+00
b4eea104-1bb5-4624-b5a3-0d8975545cef	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_VERIFIED	Payment	51d445ca-2fb5-4772-b6b6-3a1c32a615da	amountMinor=45000	172.19.0.1	2026-12-20 11:28:54.407168+00
b771b802-b0f2-441f-834e-361d48db8459	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 11:29:41.332426+00
7ea0e6bd-bdb7-4589-9cff-a88a38de4ace	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	ab102540-6886-4f3e-94f0-89c5ad45e5aa	sellers=1, totalMinor=45000	172.19.0.1	2026-12-20 11:29:41.421158+00
e207d4c0-ff9e-41b1-acb0-f872ff06e189	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_RECEIPT_SUBMITTED	Payment	8cd91cac-231b-49b0-a8da-a9feffabd093	reference=SELLER-VIS-1797766181441	172.19.0.1	2026-12-20 11:29:41.47217+00
84bcacc5-955f-4046-a16b-96ed51826202	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 11:29:56.041793+00
935b8f6a-7df3-42b3-802a-fa3175e75cfc	f056f2c6-1f2d-4a04-82dc-622fae50f009	PRODUCT_CREATED	Product	c3009c14-52aa-4d66-be23-2c41c10276ce	منتج بصري 1797766180996	172.19.0.1	2026-12-20 11:30:20.687456+00
64b13b5e-0e4e-483e-92a1-09d28c7a609e	f056f2c6-1f2d-4a04-82dc-622fae50f009	PRODUCT_UPDATED	Product	c3009c14-52aa-4d66-be23-2c41c10276ce	coreChanged=true	172.19.0.1	2026-12-20 11:30:34.290046+00
94ab5a6c-90f5-40bb-a6ff-c3f40d5b7467	f056f2c6-1f2d-4a04-82dc-622fae50f009	INVENTORY_ADJUSTED	Inventory	10c43768-35de-48ad-99fa-acf3d4646e4a	delta=5, reason=جرد بصري	172.19.0.1	2026-12-20 11:30:45.914974+00
a8267948-120d-4f5b-ab3f-f217d0f6484d	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_ACCEPTED	SellerOrder	db0a1908-2fdf-4ee6-a05d-09a451176f24	\N	172.19.0.1	2026-12-20 11:30:51.082948+00
aa3c27a2-0021-4b57-85b0-af00bd523da0	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 11:30:51.864234+00
2deb528c-2eb9-4b27-8cbe-a6fa877fa573	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_VERIFIED	Payment	8cd91cac-231b-49b0-a8da-a9feffabd093	amountMinor=45000	172.19.0.1	2026-12-20 11:30:51.904252+00
5dd8a068-44ca-4737-8770-9a5235be2d08	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	AUTH_REGISTER	User	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	role=SELLER	172.19.0.1	2026-12-20 11:31:57.204843+00
fbf817e8-6e41-4d70-9196-b2038dd71643	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	SELLER_ONBOARDING_SUBMITTED	SellerProfile	2b05093e-7a0f-4305-b77f-f4f97ac51c9c	status=PENDING_VERIFICATION	172.19.0.1	2026-12-20 11:31:57.260453+00
fc6c890f-b9c4-4ba3-8479-ff9e3c3153d0	05dc1579-e829-4eda-b5ab-e5867b3c62a7	AUTH_LOGIN	User	05dc1579-e829-4eda-b5ab-e5867b3c62a7	\N	172.19.0.1	2026-12-20 11:32:10.926133+00
af4ff3e9-d941-4b24-8463-50bd74b3aaa1	05dc1579-e829-4eda-b5ab-e5867b3c62a7	SELLER_APPROVED	SellerProfile	2b05093e-7a0f-4305-b77f-f4f97ac51c9c	\N	172.19.0.1	2026-12-20 11:32:13.401856+00
1ad7e7b5-b7c0-41fa-81bd-43ac85a40405	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	STORE_UPSERTED	Store	5d8d7ff5-ba31-4070-b302-188dba7b4511	متجر بصري 1797766317056	172.19.0.1	2026-12-20 11:32:14.103217+00
f77e0ff6-b356-401a-9d36-478e95df4b06	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	PRODUCT_CREATED	Product	0be33c98-9d80-45fc-8d89-a42f695b67a6	محصول بصري 1797766317056	172.19.0.1	2026-12-20 11:32:14.137057+00
14c79042-93aa-4b72-aead-eea491dc44a4	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	PRODUCT_SUBMITTED	Product	0be33c98-9d80-45fc-8d89-a42f695b67a6	\N	172.19.0.1	2026-12-20 11:32:14.154136+00
87499d99-fd32-44b0-ae95-f5545e22ef87	05dc1579-e829-4eda-b5ab-e5867b3c62a7	PRODUCT_APPROVED	Product	0be33c98-9d80-45fc-8d89-a42f695b67a6	محصول بصري 1797766317056	172.19.0.1	2026-12-20 11:32:18.46535+00
c6a54b5e-d880-4356-8381-62dbf43ba87e	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 11:32:19.169793+00
8be15f28-d2e7-4ec1-8e78-482df5e8f371	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	fbc03d4b-17be-41b5-9761-e29da3e6fed0	sellers=1, totalMinor=5000	172.19.0.1	2026-12-20 11:32:19.239143+00
2bc16033-ad40-469b-bf7f-f93e40dfdb4d	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_RECEIPT_SUBMITTED	Payment	1b2e736e-70f2-42bb-9d5a-5e6af1425335	reference=OPS-VIS-1797766317056	172.19.0.1	2026-12-20 11:32:19.274785+00
269e5145-0caa-452f-b1af-ffb6ab26bc9e	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	SELLER_ORDER_ACCEPTED	SellerOrder	b0a643af-af8b-4b8f-9ee6-62aa9791ad8d	\N	172.19.0.1	2026-12-20 11:32:19.295767+00
ab67888c-c905-41d1-9f41-ea2f4b27bf1f	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 11:32:19.362634+00
fa4d59f8-adc9-4dbb-9717-54987e09a4b6	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_VERIFIED	Payment	1b2e736e-70f2-42bb-9d5a-5e6af1425335	amountMinor=5000	172.19.0.1	2026-12-20 11:32:19.39234+00
2a43322a-87d2-4f9a-8f4f-8177959a0984	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	ORDER_PREPARING	SellerOrder	b0a643af-af8b-4b8f-9ee6-62aa9791ad8d	\N	172.19.0.1	2026-12-20 11:32:19.412157+00
5e1b24ed-7353-4845-a7d7-9e9876c68e9f	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	ORDER_READY	SellerOrder	b0a643af-af8b-4b8f-9ee6-62aa9791ad8d	\N	172.19.0.1	2026-12-20 11:32:19.42911+00
286a1019-731b-406d-a067-cf9bc198b642	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	ORDER_IN_DELIVERY	SellerOrder	b0a643af-af8b-4b8f-9ee6-62aa9791ad8d	\N	172.19.0.1	2026-12-20 11:32:19.448852+00
580ab513-83f6-4912-b9db-c0cbf3fc410c	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_DISPUTED	SellerOrder	b0a643af-af8b-4b8f-9ee6-62aa9791ad8d	نزاع اختباري بصري: جودة المحصول	172.19.0.1	2026-12-20 11:32:19.474753+00
706193b0-519c-4cda-b6be-5f68ff242889	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 11:32:28.911072+00
21d53ff8-b465-48aa-987b-fb1142dc38ec	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	2799ecb6-2a3a-452c-b0d3-101c3ff8c671	sellers=1, totalMinor=5000	172.19.0.1	2026-12-20 11:32:29.08724+00
52ddefc1-0c73-4c8d-8ff1-bb60d0e9d65d	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_RECEIPT_SUBMITTED	Payment	65161df2-f3f7-4a76-9691-668b99e2903b	reference=SELLER-VIS-1797766349103	172.19.0.1	2026-12-20 11:32:29.142202+00
21068454-0d6a-44dc-adcf-980578e3b621	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 11:32:43.361536+00
8fbe0715-89ef-4285-ab8a-185c6c53656c	f056f2c6-1f2d-4a04-82dc-622fae50f009	PRODUCT_CREATED	Product	8f6f75ba-ffe2-4325-8c8b-ada4fc0d5272	منتج بصري 1797766348804	172.19.0.1	2026-12-20 11:33:07.880446+00
22d05d9e-f02a-455f-a7ce-2b7be6af10f8	f056f2c6-1f2d-4a04-82dc-622fae50f009	PRODUCT_UPDATED	Product	8f6f75ba-ffe2-4325-8c8b-ada4fc0d5272	coreChanged=true	172.19.0.1	2026-12-20 11:33:21.422203+00
af1562ed-f765-4f54-af36-5deabc5d61bb	f056f2c6-1f2d-4a04-82dc-622fae50f009	INVENTORY_ADJUSTED	Inventory	6eb9dbd3-9cfa-47f6-ac4c-29c7542f6b00	delta=5, reason=جرد بصري	172.19.0.1	2026-12-20 11:33:32.838114+00
13015d92-b9ae-4a86-b065-de61a2670bc0	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_ACCEPTED	SellerOrder	fe3b0467-eac4-4ad8-8d7f-2ac5ec3add28	\N	172.19.0.1	2026-12-20 11:33:37.884816+00
7aade341-a203-4a59-b339-e7d476c162a2	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 11:33:38.591534+00
e77a8719-a8bc-4939-8b82-cf6dea3485e9	699a698b-b347-42cf-93c5-d63ddd7d1256	AUTH_REGISTER	User	699a698b-b347-42cf-93c5-d63ddd7d1256	role=SELLER	172.19.0.1	2026-12-20 11:35:32.673411+00
3b6c6afb-8d7a-489e-9d0b-ca3ff7c55491	699a698b-b347-42cf-93c5-d63ddd7d1256	SELLER_ONBOARDING_SUBMITTED	SellerProfile	bc1125fb-5397-4c3a-8be8-51f496d2aabb	status=PENDING_VERIFICATION	172.19.0.1	2026-12-20 11:35:32.702257+00
68afa8ff-6c13-4179-9e7e-9bbddc1941f2	05dc1579-e829-4eda-b5ab-e5867b3c62a7	AUTH_LOGIN	User	05dc1579-e829-4eda-b5ab-e5867b3c62a7	\N	172.19.0.1	2026-12-20 11:35:46.354866+00
c5a84059-7412-4f32-9667-eff5996e0447	05dc1579-e829-4eda-b5ab-e5867b3c62a7	SELLER_APPROVED	SellerProfile	bc1125fb-5397-4c3a-8be8-51f496d2aabb	\N	172.19.0.1	2026-12-20 11:35:48.834152+00
c3c94323-ed8e-47e6-9603-9c2dca183888	699a698b-b347-42cf-93c5-d63ddd7d1256	STORE_UPSERTED	Store	efbfe825-58e3-4bce-b003-d73d4b09fbcd	متجر بصري 1797766532584	172.19.0.1	2026-12-20 11:35:49.512754+00
c798d64d-4b2d-4312-9a30-be7dbc36c8ce	699a698b-b347-42cf-93c5-d63ddd7d1256	PRODUCT_CREATED	Product	02437309-f05e-4927-ada3-c700e1874727	محصول بصري 1797766532584	172.19.0.1	2026-12-20 11:35:49.524576+00
68d8c955-0938-49e3-9a37-788e1f53bc03	699a698b-b347-42cf-93c5-d63ddd7d1256	PRODUCT_SUBMITTED	Product	02437309-f05e-4927-ada3-c700e1874727	\N	172.19.0.1	2026-12-20 11:35:49.537289+00
81715460-47f1-4f66-aea0-10ee80322e6b	05dc1579-e829-4eda-b5ab-e5867b3c62a7	PRODUCT_APPROVED	Product	02437309-f05e-4927-ada3-c700e1874727	محصول بصري 1797766532584	172.19.0.1	2026-12-20 11:35:53.845523+00
63ad43eb-320e-4c72-bbf4-50107a8339d7	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 11:35:54.582273+00
66b46a4c-325b-4588-aa88-ed6eba2853fc	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	31206385-bd53-444e-a07f-72c4354cc819	sellers=1, totalMinor=5000	172.19.0.1	2026-12-20 11:35:54.63749+00
cdfe1238-7a3d-4e56-a104-953fa2e41da1	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_RECEIPT_SUBMITTED	Payment	dd42948a-3278-438d-8126-6bd17f99bcb4	reference=OPS-VIS-1797766532584	172.19.0.1	2026-12-20 11:35:54.671366+00
76d19831-6ff4-4760-a32a-29a7b247c97b	699a698b-b347-42cf-93c5-d63ddd7d1256	SELLER_ORDER_ACCEPTED	SellerOrder	3abcf03f-daaf-47ec-895c-b38f188501e7	\N	172.19.0.1	2026-12-20 11:35:54.688695+00
f9fd715e-830c-4aa3-b464-102c7211e54d	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 11:35:54.755668+00
94976062-086d-4076-93e4-84cbd5140b5c	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_VERIFIED	Payment	dd42948a-3278-438d-8126-6bd17f99bcb4	amountMinor=5000	172.19.0.1	2026-12-20 11:35:54.779441+00
60995ac3-9837-4128-8750-7ec532b14a5b	699a698b-b347-42cf-93c5-d63ddd7d1256	ORDER_PREPARING	SellerOrder	3abcf03f-daaf-47ec-895c-b38f188501e7	\N	172.19.0.1	2026-12-20 11:35:54.793607+00
e4b3288d-0e8b-4367-b66a-0ca0f894f4cb	699a698b-b347-42cf-93c5-d63ddd7d1256	ORDER_IN_DELIVERY	SellerOrder	3abcf03f-daaf-47ec-895c-b38f188501e7	\N	172.19.0.1	2026-12-20 11:35:54.822725+00
21273df6-43f4-422a-9d57-a8c089a209d3	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 11:36:05.429574+00
9e0e5940-880e-416f-a3d5-3145cb253502	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AUTH_LOGIN	User	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	\N	172.19.0.1	2026-12-20 11:36:06.32383+00
4d88a537-b8d2-4c9c-954b-312379e1f511	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 11:36:20.624157+00
112d451b-f4b5-4e38-a251-af4c66d232c3	699a698b-b347-42cf-93c5-d63ddd7d1256	ORDER_READY	SellerOrder	3abcf03f-daaf-47ec-895c-b38f188501e7	\N	172.19.0.1	2026-12-20 11:35:54.806657+00
d95bd3f1-a38e-4013-95e5-9cf889045e1a	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_DISPUTED	SellerOrder	3abcf03f-daaf-47ec-895c-b38f188501e7	نزاع اختباري بصري: جودة المحصول	172.19.0.1	2026-12-20 11:35:54.837877+00
6522447e-8f82-4647-bd45-f16e3056b39a	05dc1579-e829-4eda-b5ab-e5867b3c62a7	DISPUTE_RESOLVED	SellerOrder	3abcf03f-daaf-47ec-895c-b38f188501e7	resolution=COMPLETED, reason=تم التحقق من الأدلة وإتمام التسليم	172.19.0.1	2026-12-20 11:36:04.703878+00
e7103b2c-2283-4244-84d5-363ca871914c	f056f2c6-1f2d-4a04-82dc-622fae50f009	AUTH_LOGIN	User	f056f2c6-1f2d-4a04-82dc-622fae50f009	\N	172.19.0.1	2026-12-20 11:36:06.394745+00
d2ce866e-1018-4370-85ff-614db15cf112	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	ParentOrder	31af7b79-e555-405d-807d-9174b5091912	sellers=1, totalMinor=45000	172.19.0.1	2026-12-20 11:36:06.490925+00
0e53fbe2-c37e-4baa-90ce-4fc1b6054cea	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_RECEIPT_SUBMITTED	Payment	eb5f7eb4-7d1d-4ee2-b5c0-8918c7148abe	reference=SELLER-VIS-1797766566507	172.19.0.1	2026-12-20 11:36:06.528805+00
7558a020-4897-4bed-89b7-9afd6dfe9b14	f056f2c6-1f2d-4a04-82dc-622fae50f009	PRODUCT_CREATED	Product	2f81823c-2ad7-45cc-afa8-1a16c12c159a	منتج بصري 1797766566257	172.19.0.1	2026-12-20 11:36:45.264354+00
a4bfa5b2-43c0-4fe5-bdaa-6c1bdd5f31cc	f056f2c6-1f2d-4a04-82dc-622fae50f009	PRODUCT_UPDATED	Product	2f81823c-2ad7-45cc-afa8-1a16c12c159a	coreChanged=true	172.19.0.1	2026-12-20 11:36:58.909285+00
d83cac2a-1b56-4752-a24f-d1db9ff0b1e2	f056f2c6-1f2d-4a04-82dc-622fae50f009	INVENTORY_ADJUSTED	Inventory	f71fa345-7a0f-4b6c-ba59-3ed5a69fb361	delta=5, reason=جرد بصري	172.19.0.1	2026-12-20 11:37:10.311702+00
452ba397-6a40-492f-9f78-57a300192320	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_ACCEPTED	SellerOrder	75726f40-e44e-41b3-95b9-16f575b01710	\N	172.19.0.1	2026-12-20 11:37:15.301534+00
3b64ddb9-ba83-4bb0-81cc-528509049be0	51462bfc-3f15-4c73-a8e0-a81900b923ac	AUTH_LOGIN	User	51462bfc-3f15-4c73-a8e0-a81900b923ac	\N	172.19.0.1	2026-12-20 11:37:16.026803+00
27f498e8-b7f2-43b1-992f-1341f2d024c6	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_VERIFIED	Payment	eb5f7eb4-7d1d-4ee2-b5c0-8918c7148abe	amountMinor=45000	172.19.0.1	2026-12-20 11:37:16.050642+00
3ce5c0bc-57e0-4af0-ae13-75baf2246a28	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_PREPARING	SellerOrder	75726f40-e44e-41b3-95b9-16f575b01710	\N	172.19.0.1	2026-12-20 11:37:18.376063+00
65b9b634-0e3d-4045-907f-32404363ecf6	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_READY	SellerOrder	75726f40-e44e-41b3-95b9-16f575b01710	\N	172.19.0.1	2026-12-20 11:37:20.831433+00
1e0986ab-57d8-4192-93b8-4890fcdce88f	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_IN_DELIVERY	SellerOrder	75726f40-e44e-41b3-95b9-16f575b01710	\N	172.19.0.1	2026-12-20 11:37:23.291989+00
f0dea1d1-3703-488b-8517-8405345f9c4f	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_COMPLETED	SellerOrder	75726f40-e44e-41b3-95b9-16f575b01710	\N	172.19.0.1	2026-12-20 11:37:23.980424+00
\.


--
-- Data for Name: cart_items; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.cart_items (id, cart_id, product_id, quantity, created_at, updated_at) FROM stdin;
e8ad91f8-622f-45c8-8a81-aa23884ed460	2a3c7167-afb2-4b0c-b877-44b6f1aac0cc	7c53439c-9973-4047-8e92-af66c827f6af	1	2026-12-20 10:42:11.507711+00	2026-12-20 10:42:11.507711+00
\.


--
-- Data for Name: carts; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.carts (id, user_id, created_at, updated_at) FROM stdin;
3218c27b-09c8-43c8-b35d-c074e1b68b58	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	2026-12-20 10:16:01.173655+00	2026-12-20 10:16:01.173655+00
2a3c7167-afb2-4b0c-b877-44b6f1aac0cc	e1eb0b4f-8d07-4916-9494-9daec41bd771	2026-12-20 10:40:39.467874+00	2026-12-20 10:40:39.467874+00
\.


--
-- Data for Name: categories; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.categories (id, parent_id, name_ar, name_en, slug, sort_order, active, created_at, updated_at) FROM stdin;
5eaf5fa9-c569-47ad-a8c9-f9745525793b	\N	حبوب	الحبوب والبقوليات	grains	1	t	2026-12-20 10:08:33.80659+00	2026-12-20 10:08:33.80659+00
b91e010a-d231-4282-9008-0a0d0216e0f9	\N	خضروات	الخضروات الطازجة	vegetables	2	t	2026-12-20 10:08:33.80859+00	2026-12-20 10:08:33.80859+00
dac370e2-2e15-408e-ba73-b25c820bb7e6	\N	فواكه وتمور	الفواكه والتمور	dates	3	t	2026-12-20 10:08:33.80859+00	2026-12-20 10:08:33.80859+00
b362eba8-d50e-47eb-ac2e-f05b5a6959c1	\N	بذور ومدخلات	البذور ومدخلات الإنتاج	seeds-inputs	4	t	2026-12-20 10:08:33.80859+00	2026-12-20 10:08:33.80859+00
\.


--
-- Data for Name: farms; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.farms (id, seller_id, name, city, latitude, longitude, size_note, description, created_at, updated_at) FROM stdin;
6ac91deb-f41f-42a4-b4d0-1670cb7157d6	2a901935-aa94-4843-90a5-23bec7371198	مزرعة دنقلا الأولى	دنقلا	19.17	30.48	20 فداناً	أرض طميية على النيل مخصصة للحبوب والتمور.	2026-12-20 10:08:33.81159+00	2026-12-20 10:08:33.81159+00
\.


--
-- Data for Name: flyway_schema_history; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.flyway_schema_history (installed_rank, version, description, type, script, checksum, installed_by, installed_on, execution_time, success) FROM stdin;
1	1	initial schema	SQL	V1__initial_schema.sql	-1880584418	sudan	2026-12-20 13:08:29.303922	66	t
\.


--
-- Data for Name: inventory; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.inventory (id, product_id, total_qty, reserved_qty, sold_qty, version, created_at, updated_at) FROM stdin;
be528ed9-0f01-4a7b-94a2-98880a625a1a	2ade8cb0-a2fd-4216-92d4-55ffa18c89d3	500	0	0	0	2026-12-20 10:08:33.820591+00	2026-12-20 10:08:33.820591+00
440388b8-2df3-4697-acc0-0c3f318aa252	cb2ac9d3-991a-4143-abbe-c68b8985f0d5	200	0	0	0	2026-12-20 10:08:33.82278+00	2026-12-20 10:08:33.82278+00
80e92289-6dd6-4e90-9113-9c22d9fedd5b	7c53439c-9973-4047-8e92-af66c827f6af	1	0	0	8	2026-12-20 10:08:33.823784+00	2026-12-20 10:58:25.290197+00
a87ef410-f0de-4e10-95d2-f1ad5dc5d20c	dbec86b1-cf27-42d0-b63d-b13e5de1a1f7	10	0	0	1	2026-12-20 11:25:57.217312+00	2026-12-20 11:26:21.87663+00
5ef966eb-edb6-4667-a2aa-227226532d3d	f31992c8-b256-43a3-893f-3feb2186b9db	10	0	0	1	2026-12-20 11:28:23.63792+00	2026-12-20 11:28:48.635627+00
10c43768-35de-48ad-99fa-acf3d4646e4a	c3009c14-52aa-4d66-be23-2c41c10276ce	10	0	0	1	2026-12-20 11:30:20.687299+00	2026-12-20 11:30:45.915981+00
f4d39a74-3540-4155-b2b8-fc2358e13909	0be33c98-9d80-45fc-8d89-a42f695b67a6	10	2	0	2	2026-12-20 11:32:14.136968+00	2026-12-20 11:32:29.08952+00
6eb9dbd3-9cfa-47f6-ac4c-29c7542f6b00	8f6f75ba-ffe2-4325-8c8b-ada4fc0d5272	10	0	0	1	2026-12-20 11:33:07.880358+00	2026-12-20 11:33:32.838616+00
f074344c-b3ce-496a-9eba-8b99434e2e86	02437309-f05e-4927-ada3-c700e1874727	10	0	1	2	2026-12-20 11:35:49.524455+00	2026-12-20 11:36:04.701035+00
f71fa345-7a0f-4b6c-ba59-3ed5a69fb361	2f81823c-2ad7-45cc-afa8-1a16c12c159a	10	0	0	1	2026-12-20 11:36:45.264245+00	2026-12-20 11:37:10.312465+00
8ce708d2-32b3-42d7-986a-172edfc5d490	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	300	4	11	16	2026-12-20 10:08:33.823784+00	2026-12-20 11:37:23.979277+00
\.


--
-- Data for Name: inventory_reservations; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.inventory_reservations (id, seller_order_id, order_item_id, product_id, quantity, status, expires_at, created_at, updated_at) FROM stdin;
8158ef4f-be5f-4067-acb8-98aed5586f8a	e8eb5bae-4a90-4243-886d-c49a4558fd61	fa639305-9e11-4c2f-bcad-241994a0bdeb	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	2	CONFIRMED	2026-12-22 10:16:01.542962+00	2026-12-20 10:16:01.263673+00	2026-12-20 10:16:01.861316+00
1ee4f1b6-a5c9-4f1a-9b9a-5842b79d5edd	b48cf7a2-c72c-4cd6-9bcb-001d24e33940	23d7f56d-c05b-44a5-9a6f-7a7cec5fbbed	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	2	CONFIRMED	2026-12-22 10:39:56.397456+00	2026-12-20 10:39:55.499082+00	2026-12-20 10:39:56.623205+00
65c9933f-985f-4e8b-b63e-1ec74243dbc5	c1d09b8e-ff95-4d09-8f16-cd1a71b194db	8771319f-2eae-4648-a956-e6e4e45a1131	7c53439c-9973-4047-8e92-af66c827f6af	1	RELEASED	2026-12-20 11:40:42.28047+00	2026-12-20 10:40:42.281263+00	2026-12-20 10:41:25.648549+00
f2624707-476e-4126-a90a-c1f9a4a47af0	788a6302-0978-4065-9cf0-6e840d251ec4	478458bd-195d-40b9-89b1-e1a6953aa6ec	7c53439c-9973-4047-8e92-af66c827f6af	1	RELEASED	2026-12-20 11:42:13.855786+00	2026-12-20 10:42:13.856767+00	2026-12-20 10:42:13.990519+00
2efb3a97-2508-4c90-9e12-d8930c85a128	03dca6eb-a75e-4962-9732-9fe8bfb9d786	51e3b4b6-47c7-4583-bd83-e7b0a4a23ad4	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	2	CONFIRMED	2026-12-22 10:49:46.085638+00	2026-12-20 10:49:45.576621+00	2026-12-20 10:49:46.306187+00
8c4aab69-b2b5-4091-93f2-54f6fb1c08e8	0804930f-e548-4b62-963d-c75e60fdfb76	83237351-46b5-4e63-8f2e-acc98f81e884	7c53439c-9973-4047-8e92-af66c827f6af	1	RELEASED	2026-12-20 11:54:28.314575+00	2026-12-20 10:54:28.316024+00	2026-12-20 10:57:08.909416+00
674d7c1a-37e0-4173-9c6e-16f37529647f	fa9ab4f4-74d0-4483-996b-3768a8e08e7c	2575f27c-7cf6-44fc-80e3-7012d308bf7c	7c53439c-9973-4047-8e92-af66c827f6af	1	RELEASED	2026-12-20 11:58:25.176819+00	2026-12-20 10:58:25.17797+00	2026-12-20 10:58:25.29015+00
a8f653ec-433a-49cb-a323-00ae08115b04	910845d5-48fb-4cd6-b3da-f42908c0fcf4	2932ede6-7afc-44e3-8f76-5e4505d6c6b7	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	2	CONFIRMED	2026-12-22 11:04:13.532406+00	2026-12-20 11:04:13.09363+00	2026-12-20 11:04:13.736711+00
d36b7756-0dda-402f-afc0-97bba6715f56	980440a4-94ad-4e6a-b5b9-a860c6ef71fe	17128e93-d7bf-48e9-847b-e32f6ef4deba	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	2	CONFIRMED	2026-12-22 11:20:34.451823+00	2026-12-20 11:20:21.363292+00	2026-12-20 11:20:38.207606+00
9ae6a68c-03ae-4881-9ecb-deffb3aa9808	df202554-9b51-4fac-8792-ca09dfbc574e	de218bab-0b94-460b-ba9e-b003bbd0cc0c	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	1	ACTIVE	2026-12-22 11:23:35.244881+00	2026-12-20 11:23:35.158729+00	2026-12-20 11:23:35.257501+00
59ea771c-979e-4c85-83b7-8b7efabacf7b	fe3b0467-eac4-4ad8-8d7f-2ac5ec3add28	57c22f53-24f7-4184-9f5c-26fc5295ebd8	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	1	ACTIVE	2026-12-22 11:25:14.250554+00	2026-12-20 11:25:14.17658+00	2026-12-20 11:25:14.259159+00
b1ff8a83-49e7-45eb-81ad-44179dc548b5	cb7f9af0-9c31-426f-bbd0-d76aad038546	8092d6da-ce57-4c00-be8d-4b04dece949a	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	1	ACTIVE	2026-12-22 11:27:44.352383+00	2026-12-20 11:27:44.296353+00	2026-12-20 11:27:44.359652+00
7c42b08d-1223-4408-b66d-e96dcb1f73b8	db0a1908-2fdf-4ee6-a05d-09a451176f24	4a138c5a-dbfc-4c13-ae9e-61be25c1894e	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	1	ACTIVE	2026-12-22 11:29:41.470765+00	2026-12-20 11:29:41.417347+00	2026-12-20 11:29:41.475928+00
23dfd840-87ee-4461-b914-518938ca13f5	b0a643af-af8b-4b8f-9ee6-62aa9791ad8d	65e6dc5c-fb1b-4e53-b7d6-a9024c6bf97f	0be33c98-9d80-45fc-8d89-a42f695b67a6	1	ACTIVE	2026-12-22 11:32:19.27359+00	2026-12-20 11:32:19.238038+00	2026-12-20 11:32:19.277977+00
a2590663-c2b6-4e5f-9944-20a2cd40b971	f1d2625e-3fab-4453-8ddb-bc5cfff5511d	b0757dae-9e3c-4dcc-9804-9e40f4fcce23	0be33c98-9d80-45fc-8d89-a42f695b67a6	1	ACTIVE	2026-12-22 11:32:29.137965+00	2026-12-20 11:32:29.085653+00	2026-12-20 11:32:29.14599+00
fc1ed214-5121-4a2a-bd53-229611c8e4f5	3abcf03f-daaf-47ec-895c-b38f188501e7	b59b1bd2-68f4-4aee-bbd5-2988d0aeda45	02437309-f05e-4927-ada3-c700e1874727	1	CONFIRMED	2026-12-22 11:35:54.66994+00	2026-12-20 11:35:54.636275+00	2026-12-20 11:36:04.700986+00
41e12a5c-588a-4c07-bdab-2fe716b34bd8	75726f40-e44e-41b3-95b9-16f575b01710	4c403648-fb81-4bb1-b5ae-470739b3c382	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	1	CONFIRMED	2026-12-22 11:36:06.527076+00	2026-12-20 11:36:06.489847+00	2026-12-20 11:37:23.979247+00
\.


--
-- Data for Name: ledger_entries; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ledger_entries (id, journal_id, account_code, debit_minor, credit_minor, reference_type, reference_id, parent_order_id, seller_id, description, idempotency_key, created_at) FROM stdin;
85b58599-b4ba-4de3-b2ed-f52074e1213b	61a6332a-6c80-4f86-866a-359da6728b46	CASH_CLEARING	90000	0	PAYMENT	33961419-11fd-40fd-a6c4-cf4016e889b5	24f26b37-43f3-445f-9a45-233efb110eb2	\N	اعتماد دفع الطلب 24f26b37-43f3-445f-9a45-233efb110eb2	payment-verify-33961419-11fd-40fd-a6c4-cf4016e889b5-CASH_CLEARING	2026-12-20 10:16:01.713375+00
ea986594-45c3-4c63-a234-d168e023e03d	61a6332a-6c80-4f86-866a-359da6728b46	SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	0	85500	PAYMENT	33961419-11fd-40fd-a6c4-cf4016e889b5	24f26b37-43f3-445f-9a45-233efb110eb2	\N	اعتماد دفع الطلب 24f26b37-43f3-445f-9a45-233efb110eb2	payment-verify-33961419-11fd-40fd-a6c4-cf4016e889b5-SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	2026-12-20 10:16:01.713375+00
fdbdf83f-4cb9-4ffe-b879-b779f3a1cc79	61a6332a-6c80-4f86-866a-359da6728b46	COMMISSION_INCOME	0	4500	PAYMENT	33961419-11fd-40fd-a6c4-cf4016e889b5	24f26b37-43f3-445f-9a45-233efb110eb2	\N	اعتماد دفع الطلب 24f26b37-43f3-445f-9a45-233efb110eb2	payment-verify-33961419-11fd-40fd-a6c4-cf4016e889b5-COMMISSION_INCOME	2026-12-20 10:16:01.713375+00
04afd483-f207-4476-b03c-d0990b4eba85	4772879a-577c-4dc2-a877-3cbbf4317e52	SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	85500	0	SETTLEMENT	f73c40bc-6591-44e0-ad00-ce7d955bba32	\N	2a901935-aa94-4843-90a5-23bec7371198	تنفيذ تسوية البائع f73c40bc-6591-44e0-ad00-ce7d955bba32	settlement-complete-f73c40bc-6591-44e0-ad00-ce7d955bba32-SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	2026-12-20 10:16:01.980926+00
7f942c3d-27be-4c15-907a-c802980aaeff	4772879a-577c-4dc2-a877-3cbbf4317e52	CASH_CLEARING	0	85500	SETTLEMENT	f73c40bc-6591-44e0-ad00-ce7d955bba32	\N	2a901935-aa94-4843-90a5-23bec7371198	تنفيذ تسوية البائع f73c40bc-6591-44e0-ad00-ce7d955bba32	settlement-complete-f73c40bc-6591-44e0-ad00-ce7d955bba32-CASH_CLEARING	2026-12-20 10:16:01.980926+00
fc9a121f-41fb-4087-a4fd-92c844ec2b36	5476b04b-adcd-4a24-bd91-063f71ec9b47	CASH_CLEARING	90000	0	PAYMENT	e97f78f6-c805-4cb9-82ee-bb72a2fc89c4	6c5c483d-3f84-422f-a426-1705bed01e58	\N	اعتماد دفع الطلب 6c5c483d-3f84-422f-a426-1705bed01e58	payment-verify-e97f78f6-c805-4cb9-82ee-bb72a2fc89c4-CASH_CLEARING	2026-12-20 10:39:56.506213+00
c33257fb-50c6-4fb6-a2b9-a92c746f6c25	5476b04b-adcd-4a24-bd91-063f71ec9b47	SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	0	85500	PAYMENT	e97f78f6-c805-4cb9-82ee-bb72a2fc89c4	6c5c483d-3f84-422f-a426-1705bed01e58	\N	اعتماد دفع الطلب 6c5c483d-3f84-422f-a426-1705bed01e58	payment-verify-e97f78f6-c805-4cb9-82ee-bb72a2fc89c4-SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	2026-12-20 10:39:56.506296+00
c9df7f3f-ae24-4d57-9c2b-f8e9e58fc486	5476b04b-adcd-4a24-bd91-063f71ec9b47	COMMISSION_INCOME	0	4500	PAYMENT	e97f78f6-c805-4cb9-82ee-bb72a2fc89c4	6c5c483d-3f84-422f-a426-1705bed01e58	\N	اعتماد دفع الطلب 6c5c483d-3f84-422f-a426-1705bed01e58	payment-verify-e97f78f6-c805-4cb9-82ee-bb72a2fc89c4-COMMISSION_INCOME	2026-12-20 10:39:56.506297+00
acdd762a-6b6f-408e-bdf6-983919ed8ed6	8097ccb0-a0a7-4659-884f-31cf5467d6d8	SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	85500	0	SETTLEMENT	34e16fc1-8093-43b8-bced-8b7f702d2f58	\N	2a901935-aa94-4843-90a5-23bec7371198	تنفيذ تسوية البائع 34e16fc1-8093-43b8-bced-8b7f702d2f58	settlement-complete-34e16fc1-8093-43b8-bced-8b7f702d2f58-SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	2026-12-20 10:39:56.717871+00
c6d2b4f9-4f7e-4b12-a86a-6feded776d7c	8097ccb0-a0a7-4659-884f-31cf5467d6d8	CASH_CLEARING	0	85500	SETTLEMENT	34e16fc1-8093-43b8-bced-8b7f702d2f58	\N	2a901935-aa94-4843-90a5-23bec7371198	تنفيذ تسوية البائع 34e16fc1-8093-43b8-bced-8b7f702d2f58	settlement-complete-34e16fc1-8093-43b8-bced-8b7f702d2f58-CASH_CLEARING	2026-12-20 10:39:56.717879+00
8a9fb0ed-1b33-4c3b-86ab-1d3c49e4b115	2b8ebc43-bd6d-42e5-82d0-66ac382444ed	CASH_CLEARING	90000	0	PAYMENT	64016009-f976-4aa2-8414-a8e8ab8689bd	295fd15e-d8be-41e7-9179-17c3a8ef6b01	\N	اعتماد دفع الطلب 295fd15e-d8be-41e7-9179-17c3a8ef6b01	payment-verify-64016009-f976-4aa2-8414-a8e8ab8689bd-CASH_CLEARING	2026-12-20 10:49:46.197034+00
e5f37007-bd82-4970-ae23-754a546df15c	2b8ebc43-bd6d-42e5-82d0-66ac382444ed	SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	0	85500	PAYMENT	64016009-f976-4aa2-8414-a8e8ab8689bd	295fd15e-d8be-41e7-9179-17c3a8ef6b01	\N	اعتماد دفع الطلب 295fd15e-d8be-41e7-9179-17c3a8ef6b01	payment-verify-64016009-f976-4aa2-8414-a8e8ab8689bd-SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	2026-12-20 10:49:46.197116+00
62593194-7fbc-40ba-a988-d53fe7d72166	2b8ebc43-bd6d-42e5-82d0-66ac382444ed	COMMISSION_INCOME	0	4500	PAYMENT	64016009-f976-4aa2-8414-a8e8ab8689bd	295fd15e-d8be-41e7-9179-17c3a8ef6b01	\N	اعتماد دفع الطلب 295fd15e-d8be-41e7-9179-17c3a8ef6b01	payment-verify-64016009-f976-4aa2-8414-a8e8ab8689bd-COMMISSION_INCOME	2026-12-20 10:49:46.197117+00
0195ae71-a3ae-48b9-9202-40165ca4784c	915d395d-a956-49e1-9f47-c2e3c8c5eb83	SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	85500	0	SETTLEMENT	85b2ba6a-e96e-44d1-9de1-1e034f012bb0	\N	2a901935-aa94-4843-90a5-23bec7371198	تنفيذ تسوية البائع 85b2ba6a-e96e-44d1-9de1-1e034f012bb0	settlement-complete-85b2ba6a-e96e-44d1-9de1-1e034f012bb0-SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	2026-12-20 10:49:46.403195+00
074973aa-5ad1-475f-87d1-166ff0f60b97	915d395d-a956-49e1-9f47-c2e3c8c5eb83	CASH_CLEARING	0	85500	SETTLEMENT	85b2ba6a-e96e-44d1-9de1-1e034f012bb0	\N	2a901935-aa94-4843-90a5-23bec7371198	تنفيذ تسوية البائع 85b2ba6a-e96e-44d1-9de1-1e034f012bb0	settlement-complete-85b2ba6a-e96e-44d1-9de1-1e034f012bb0-CASH_CLEARING	2026-12-20 10:49:46.403203+00
e4642360-64f6-4681-88ce-fefad7fa9836	9504e3d2-1481-4415-a380-00c36f0aa075	CASH_CLEARING	90000	0	PAYMENT	fc2575a9-7c2c-408b-aae8-73c2cdf2381d	ecb1268e-a382-4d18-ba05-a9fffe63e45c	\N	اعتماد دفع الطلب ecb1268e-a382-4d18-ba05-a9fffe63e45c	payment-verify-fc2575a9-7c2c-408b-aae8-73c2cdf2381d-CASH_CLEARING	2026-12-20 11:04:13.648392+00
3278c635-17ef-435b-b7f4-0f74539ee72b	9504e3d2-1481-4415-a380-00c36f0aa075	SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	0	85500	PAYMENT	fc2575a9-7c2c-408b-aae8-73c2cdf2381d	ecb1268e-a382-4d18-ba05-a9fffe63e45c	\N	اعتماد دفع الطلب ecb1268e-a382-4d18-ba05-a9fffe63e45c	payment-verify-fc2575a9-7c2c-408b-aae8-73c2cdf2381d-SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	2026-12-20 11:04:13.648405+00
10e4b09d-e56a-45fa-b765-76a55b652ce5	9504e3d2-1481-4415-a380-00c36f0aa075	COMMISSION_INCOME	0	4500	PAYMENT	fc2575a9-7c2c-408b-aae8-73c2cdf2381d	ecb1268e-a382-4d18-ba05-a9fffe63e45c	\N	اعتماد دفع الطلب ecb1268e-a382-4d18-ba05-a9fffe63e45c	payment-verify-fc2575a9-7c2c-408b-aae8-73c2cdf2381d-COMMISSION_INCOME	2026-12-20 11:04:13.648406+00
62d4ccfe-f6c0-4379-abd0-6204f31ac9b6	3de01c33-1fb2-4be7-a4ec-5de0fc35cb59	SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	85500	0	SETTLEMENT	5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3	\N	2a901935-aa94-4843-90a5-23bec7371198	تنفيذ تسوية البائع 5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3	settlement-complete-5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3-SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	2026-12-20 11:04:13.808992+00
469ded98-f95a-4238-aaac-1201a68fe525	3de01c33-1fb2-4be7-a4ec-5de0fc35cb59	CASH_CLEARING	0	85500	SETTLEMENT	5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3	\N	2a901935-aa94-4843-90a5-23bec7371198	تنفيذ تسوية البائع 5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3	settlement-complete-5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3-CASH_CLEARING	2026-12-20 11:04:13.809001+00
e56d2510-e7c1-478d-a274-caaea22095c5	7cc19fab-a6b4-439a-94fc-6ae90535f3d9	CASH_CLEARING	90000	0	PAYMENT	176950c8-e737-465a-9e5b-b5dd8904722a	d0349a17-3c9a-4cb6-94d0-f25658e4e962	\N	اعتماد دفع الطلب d0349a17-3c9a-4cb6-94d0-f25658e4e962	payment-verify-176950c8-e737-465a-9e5b-b5dd8904722a-CASH_CLEARING	2026-12-20 11:20:35.217657+00
ce34faf1-1dd8-4df1-acd3-5d6b58f106da	7cc19fab-a6b4-439a-94fc-6ae90535f3d9	SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	0	85500	PAYMENT	176950c8-e737-465a-9e5b-b5dd8904722a	d0349a17-3c9a-4cb6-94d0-f25658e4e962	\N	اعتماد دفع الطلب d0349a17-3c9a-4cb6-94d0-f25658e4e962	payment-verify-176950c8-e737-465a-9e5b-b5dd8904722a-SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	2026-12-20 11:20:35.217847+00
3de7bd5d-d087-4560-97a7-5f63e003b0e0	7cc19fab-a6b4-439a-94fc-6ae90535f3d9	COMMISSION_INCOME	0	4500	PAYMENT	176950c8-e737-465a-9e5b-b5dd8904722a	d0349a17-3c9a-4cb6-94d0-f25658e4e962	\N	اعتماد دفع الطلب d0349a17-3c9a-4cb6-94d0-f25658e4e962	payment-verify-176950c8-e737-465a-9e5b-b5dd8904722a-COMMISSION_INCOME	2026-12-20 11:20:35.217848+00
5872db9f-16f1-4a0c-bb6c-88495142c941	5200723a-ddab-40e0-a6ce-9610731fce09	CASH_CLEARING	45000	0	PAYMENT	51d445ca-2fb5-4772-b6b6-3a1c32a615da	57fc271a-0000-4215-af7d-df38fa52bfe8	\N	اعتماد دفع الطلب 57fc271a-0000-4215-af7d-df38fa52bfe8	payment-verify-51d445ca-2fb5-4772-b6b6-3a1c32a615da-CASH_CLEARING	2026-12-20 11:28:54.406906+00
fcc636c5-f231-4196-9d00-a71d944b1acd	5200723a-ddab-40e0-a6ce-9610731fce09	SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	0	42750	PAYMENT	51d445ca-2fb5-4772-b6b6-3a1c32a615da	57fc271a-0000-4215-af7d-df38fa52bfe8	\N	اعتماد دفع الطلب 57fc271a-0000-4215-af7d-df38fa52bfe8	payment-verify-51d445ca-2fb5-4772-b6b6-3a1c32a615da-SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	2026-12-20 11:28:54.406917+00
922e14e8-b713-421a-ae3c-ce02819f0cbe	5200723a-ddab-40e0-a6ce-9610731fce09	COMMISSION_INCOME	0	2250	PAYMENT	51d445ca-2fb5-4772-b6b6-3a1c32a615da	57fc271a-0000-4215-af7d-df38fa52bfe8	\N	اعتماد دفع الطلب 57fc271a-0000-4215-af7d-df38fa52bfe8	payment-verify-51d445ca-2fb5-4772-b6b6-3a1c32a615da-COMMISSION_INCOME	2026-12-20 11:28:54.406917+00
e67dad52-d2f7-4f78-86e1-18ccdb6792fc	ac7c3683-80a0-4bec-8656-fcab784d064a	CASH_CLEARING	45000	0	PAYMENT	8cd91cac-231b-49b0-a8da-a9feffabd093	ab102540-6886-4f3e-94f0-89c5ad45e5aa	\N	اعتماد دفع الطلب ab102540-6886-4f3e-94f0-89c5ad45e5aa	payment-verify-8cd91cac-231b-49b0-a8da-a9feffabd093-CASH_CLEARING	2026-12-20 11:30:51.903789+00
9b183ad4-e30a-4220-9ef1-e1712c1da1b1	ac7c3683-80a0-4bec-8656-fcab784d064a	SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	0	42750	PAYMENT	8cd91cac-231b-49b0-a8da-a9feffabd093	ab102540-6886-4f3e-94f0-89c5ad45e5aa	\N	اعتماد دفع الطلب ab102540-6886-4f3e-94f0-89c5ad45e5aa	payment-verify-8cd91cac-231b-49b0-a8da-a9feffabd093-SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	2026-12-20 11:30:51.9038+00
1b99ba45-895f-4161-b1bd-bd39a5e1dd54	ac7c3683-80a0-4bec-8656-fcab784d064a	COMMISSION_INCOME	0	2250	PAYMENT	8cd91cac-231b-49b0-a8da-a9feffabd093	ab102540-6886-4f3e-94f0-89c5ad45e5aa	\N	اعتماد دفع الطلب ab102540-6886-4f3e-94f0-89c5ad45e5aa	payment-verify-8cd91cac-231b-49b0-a8da-a9feffabd093-COMMISSION_INCOME	2026-12-20 11:30:51.903801+00
3953b6f7-1ffd-4ae0-8fa9-b5570b3fa4a9	edd81498-1cfc-4891-9c8f-1f237da6601a	CASH_CLEARING	5000	0	PAYMENT	1b2e736e-70f2-42bb-9d5a-5e6af1425335	fbc03d4b-17be-41b5-9761-e29da3e6fed0	\N	اعتماد دفع الطلب fbc03d4b-17be-41b5-9761-e29da3e6fed0	payment-verify-1b2e736e-70f2-42bb-9d5a-5e6af1425335-CASH_CLEARING	2026-12-20 11:32:19.392002+00
46275345-c629-4663-bbf9-af254232c4e6	edd81498-1cfc-4891-9c8f-1f237da6601a	SELLER_PAYABLE:2b05093e-7a0f-4305-b77f-f4f97ac51c9c	0	4750	PAYMENT	1b2e736e-70f2-42bb-9d5a-5e6af1425335	fbc03d4b-17be-41b5-9761-e29da3e6fed0	\N	اعتماد دفع الطلب fbc03d4b-17be-41b5-9761-e29da3e6fed0	payment-verify-1b2e736e-70f2-42bb-9d5a-5e6af1425335-SELLER_PAYABLE:2b05093e-7a0f-4305-b77f-f4f97ac51c9c	2026-12-20 11:32:19.392011+00
1469bc25-f075-4739-8b44-23f368165ae0	edd81498-1cfc-4891-9c8f-1f237da6601a	COMMISSION_INCOME	0	250	PAYMENT	1b2e736e-70f2-42bb-9d5a-5e6af1425335	fbc03d4b-17be-41b5-9761-e29da3e6fed0	\N	اعتماد دفع الطلب fbc03d4b-17be-41b5-9761-e29da3e6fed0	payment-verify-1b2e736e-70f2-42bb-9d5a-5e6af1425335-COMMISSION_INCOME	2026-12-20 11:32:19.392012+00
f725fcf3-d8a1-4547-9db0-b8181e4d5989	7cf826bd-61ef-44a7-a202-74e67ca8f0df	CASH_CLEARING	5000	0	PAYMENT	dd42948a-3278-438d-8126-6bd17f99bcb4	31206385-bd53-444e-a07f-72c4354cc819	\N	اعتماد دفع الطلب 31206385-bd53-444e-a07f-72c4354cc819	payment-verify-dd42948a-3278-438d-8126-6bd17f99bcb4-CASH_CLEARING	2026-12-20 11:35:54.779275+00
f83f455b-2e39-428e-b31c-9c42caac6a51	7cf826bd-61ef-44a7-a202-74e67ca8f0df	SELLER_PAYABLE:bc1125fb-5397-4c3a-8be8-51f496d2aabb	0	4750	PAYMENT	dd42948a-3278-438d-8126-6bd17f99bcb4	31206385-bd53-444e-a07f-72c4354cc819	\N	اعتماد دفع الطلب 31206385-bd53-444e-a07f-72c4354cc819	payment-verify-dd42948a-3278-438d-8126-6bd17f99bcb4-SELLER_PAYABLE:bc1125fb-5397-4c3a-8be8-51f496d2aabb	2026-12-20 11:35:54.779284+00
44635c70-3a3f-4952-a698-6245b1af5bce	7cf826bd-61ef-44a7-a202-74e67ca8f0df	COMMISSION_INCOME	0	250	PAYMENT	dd42948a-3278-438d-8126-6bd17f99bcb4	31206385-bd53-444e-a07f-72c4354cc819	\N	اعتماد دفع الطلب 31206385-bd53-444e-a07f-72c4354cc819	payment-verify-dd42948a-3278-438d-8126-6bd17f99bcb4-COMMISSION_INCOME	2026-12-20 11:35:54.779285+00
1398676a-ab0d-4da2-993e-4abe6795884d	53dd34ce-7e72-4577-a170-08ec2fd60391	CASH_CLEARING	45000	0	PAYMENT	eb5f7eb4-7d1d-4ee2-b5c0-8918c7148abe	31af7b79-e555-405d-807d-9174b5091912	\N	اعتماد دفع الطلب 31af7b79-e555-405d-807d-9174b5091912	payment-verify-eb5f7eb4-7d1d-4ee2-b5c0-8918c7148abe-CASH_CLEARING	2026-12-20 11:37:16.050499+00
834708d5-8796-4568-ae9a-18d67fc40f86	53dd34ce-7e72-4577-a170-08ec2fd60391	SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	0	42750	PAYMENT	eb5f7eb4-7d1d-4ee2-b5c0-8918c7148abe	31af7b79-e555-405d-807d-9174b5091912	\N	اعتماد دفع الطلب 31af7b79-e555-405d-807d-9174b5091912	payment-verify-eb5f7eb4-7d1d-4ee2-b5c0-8918c7148abe-SELLER_PAYABLE:2a901935-aa94-4843-90a5-23bec7371198	2026-12-20 11:37:16.050507+00
fcfc6e6e-4f38-4013-9896-a52ab020f2a0	53dd34ce-7e72-4577-a170-08ec2fd60391	COMMISSION_INCOME	0	2250	PAYMENT	eb5f7eb4-7d1d-4ee2-b5c0-8918c7148abe	31af7b79-e555-405d-807d-9174b5091912	\N	اعتماد دفع الطلب 31af7b79-e555-405d-807d-9174b5091912	payment-verify-eb5f7eb4-7d1d-4ee2-b5c0-8918c7148abe-COMMISSION_INCOME	2026-12-20 11:37:16.050508+00
\.


--
-- Data for Name: notifications; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.notifications (id, user_id, type, title, body, reference_type, reference_id, is_read, created_at) FROM stdin;
5ea8b78c-02e4-439a-a5fe-6446bd27fb28	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم e8eb5bae-4a90-4243-886d-c49a4558fd61	PARENT_ORDER	24f26b37-43f3-445f-9a45-233efb110eb2	f	2026-12-20 10:38:47.590815+00
3b32b0e1-5381-4258-a728-1378620715d9	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم 24f26b37-43f3-445f-9a45-233efb110eb2 قيد المراجعة من البائعين	PARENT_ORDER	24f26b37-43f3-445f-9a45-233efb110eb2	f	2026-12-20 10:38:47.604682+00
3461a44a-8469-46b3-8513-137b556619f1	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	تم قبول جزء من طلبك	قبل البائع طلبك، بانتظار الدفع	SELLER_ORDER	e8eb5bae-4a90-4243-886d-c49a4558fd61	f	2026-12-20 10:38:47.605337+00
a27c1d55-502d-4825-bb02-8216ead9a8a6	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	إيصال دفع بانتظار المراجعة	قدم المشتري إيصال دفع للطلب 24f26b37-43f3-445f-9a45-233efb110eb2	PAYMENT	33961419-11fd-40fd-a6c4-cf4016e889b5	f	2026-12-20 10:38:47.605792+00
61dcb93a-a824-42e1-8bf5-6a1af981596b	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	تم اعتماد دفعتك	تم اعتماد الدفع للطلب 24f26b37-43f3-445f-9a45-233efb110eb2	PARENT_ORDER	24f26b37-43f3-445f-9a45-233efb110eb2	f	2026-12-20 10:38:47.606262+00
32f4de40-ab81-4d7f-bcb2-87fec195bf2d	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	جارٍ تجهيز طلبك	بدأ البائع تجهيز الشحنة	SELLER_ORDER	e8eb5bae-4a90-4243-886d-c49a4558fd61	f	2026-12-20 10:38:47.606697+00
2b9a0c0b-2006-4771-9215-ee7fc69d2f64	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك جاهز للتسليم	يمكن الآن بدء التسليم	SELLER_ORDER	e8eb5bae-4a90-4243-886d-c49a4558fd61	f	2026-12-20 10:38:47.607013+00
41eac4fc-e13e-4297-8b48-f80ddee8b16c	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك في الطريق	بدأ تسليم طلبك	SELLER_ORDER	e8eb5bae-4a90-4243-886d-c49a4558fd61	f	2026-12-20 10:38:47.607361+00
72393e0d-4e4f-4c80-b159-f3c364144e46	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	اكتمل طلب	أكد المشتري استلام الطلب	SELLER_ORDER	e8eb5bae-4a90-4243-886d-c49a4558fd61	f	2026-12-20 10:38:47.60794+00
a24ddb1b-4423-4bbf-8d56-c52134ee1e1f	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_REQUESTED	طلب تسوية جديد	طلب بائع تسوية بمبلغ 85500 قرش	SETTLEMENT	f73c40bc-6591-44e0-ad00-ce7d955bba32	f	2026-12-20 10:38:47.608396+00
837a35fd-4d0d-496c-9926-8ba6d77adc6f	f056f2c6-1f2d-4a04-82dc-622fae50f009	SETTLEMENT_EVENT	تم تنفيذ التسوية	تم تحويل مستحقاتك، مرجع: BANK-b97ddcf8	SETTLEMENT	f73c40bc-6591-44e0-ad00-ce7d955bba32	f	2026-12-20 10:38:47.608862+00
e566cf6e-0da1-4ce1-a456-2814c0503b17	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم b48cf7a2-c72c-4cd6-9bcb-001d24e33940	PARENT_ORDER	6c5c483d-3f84-422f-a426-1705bed01e58	f	2026-12-20 10:39:57.728149+00
1497e6c0-6821-448d-84eb-df229386ae88	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم 6c5c483d-3f84-422f-a426-1705bed01e58 قيد المراجعة من البائعين	PARENT_ORDER	6c5c483d-3f84-422f-a426-1705bed01e58	f	2026-12-20 10:39:57.728881+00
022b66b1-9379-4740-b86e-936e841418fd	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	تم قبول جزء من طلبك	قبل البائع طلبك، بانتظار الدفع	SELLER_ORDER	b48cf7a2-c72c-4cd6-9bcb-001d24e33940	f	2026-12-20 10:39:57.729312+00
50fa3f13-e700-4bfe-a1f8-564ebdb1a830	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	إيصال دفع بانتظار المراجعة	قدم المشتري إيصال دفع للطلب 6c5c483d-3f84-422f-a426-1705bed01e58	PAYMENT	e97f78f6-c805-4cb9-82ee-bb72a2fc89c4	f	2026-12-20 10:39:57.729664+00
621c7472-ff67-4484-bbf0-ed00396a9a14	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	تم اعتماد دفعتك	تم اعتماد الدفع للطلب 6c5c483d-3f84-422f-a426-1705bed01e58	PARENT_ORDER	6c5c483d-3f84-422f-a426-1705bed01e58	f	2026-12-20 10:39:57.73005+00
7e2e3696-a3f4-4749-8f9d-cbdb776718a4	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	جارٍ تجهيز طلبك	بدأ البائع تجهيز الشحنة	SELLER_ORDER	b48cf7a2-c72c-4cd6-9bcb-001d24e33940	f	2026-12-20 10:39:57.730416+00
1c7fb3f4-53d8-4bea-8ab7-d9291975e788	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك جاهز للتسليم	يمكن الآن بدء التسليم	SELLER_ORDER	b48cf7a2-c72c-4cd6-9bcb-001d24e33940	f	2026-12-20 10:39:57.73071+00
05f5aa30-1bbb-4b07-bad7-f392edc6826b	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك في الطريق	بدأ تسليم طلبك	SELLER_ORDER	b48cf7a2-c72c-4cd6-9bcb-001d24e33940	f	2026-12-20 10:39:57.73197+00
9c19c927-c253-4789-b71c-d57327c74152	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	اكتمل طلب	أكد المشتري استلام الطلب	SELLER_ORDER	b48cf7a2-c72c-4cd6-9bcb-001d24e33940	f	2026-12-20 10:39:57.732507+00
14e72027-40c9-4e97-91f0-7bc4adccf030	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_REQUESTED	طلب تسوية جديد	طلب بائع تسوية بمبلغ 85500 قرش	SETTLEMENT	34e16fc1-8093-43b8-bced-8b7f702d2f58	f	2026-12-20 10:39:57.732831+00
127e21c5-9b6f-47c4-a20b-6cdc5ed94494	f056f2c6-1f2d-4a04-82dc-622fae50f009	SETTLEMENT_EVENT	تم تنفيذ التسوية	تم تحويل مستحقاتك، مرجع: BANK-47fa72f1	SETTLEMENT	34e16fc1-8093-43b8-bced-8b7f702d2f58	f	2026-12-20 10:39:57.733133+00
609dbc22-cb49-44ff-8950-75527e25807d	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم c1d09b8e-ff95-4d09-8f16-cd1a71b194db	PARENT_ORDER	1ac6b71e-a8fa-43ce-a8c2-c095806e3d83	f	2026-12-20 10:40:42.788552+00
5ffe588d-f203-4210-98b5-49f3ec93e2c2	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم 1ac6b71e-a8fa-43ce-a8c2-c095806e3d83 قيد المراجعة من البائعين	PARENT_ORDER	1ac6b71e-a8fa-43ce-a8c2-c095806e3d83	f	2026-12-20 10:40:42.78912+00
85ffb438-fcad-4eb7-a1e2-b49e37f1c0a8	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	إلغاء طلب	ألغى المشتري طلبه	SELLER_ORDER	c1d09b8e-ff95-4d09-8f16-cd1a71b194db	f	2026-12-20 10:41:27.843668+00
64b9fcfc-68e6-404f-867f-963ed55e8645	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم 788a6302-0978-4065-9cf0-6e840d251ec4	PARENT_ORDER	87c9ab2a-b63a-42cc-ae1a-67380cbdb4db	f	2026-12-20 10:42:17.896664+00
293beae9-f8f9-46e9-83cf-917a77f3e428	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم 87c9ab2a-b63a-42cc-ae1a-67380cbdb4db قيد المراجعة من البائعين	PARENT_ORDER	87c9ab2a-b63a-42cc-ae1a-67380cbdb4db	f	2026-12-20 10:42:17.897719+00
3dac2a6d-9223-4c97-ab95-76f6515f8d8d	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	إلغاء طلب	ألغى المشتري طلبه	SELLER_ORDER	788a6302-0978-4065-9cf0-6e840d251ec4	f	2026-12-20 10:42:17.898083+00
8981cf2e-09cb-4ab5-b622-081937feb551	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم 03dca6eb-a75e-4962-9732-9fe8bfb9d786	PARENT_ORDER	295fd15e-d8be-41e7-9179-17c3a8ef6b01	f	2026-12-20 10:49:47.541981+00
8116587c-dc19-4e6d-ad88-dd3bb651da05	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم 295fd15e-d8be-41e7-9179-17c3a8ef6b01 قيد المراجعة من البائعين	PARENT_ORDER	295fd15e-d8be-41e7-9179-17c3a8ef6b01	f	2026-12-20 10:49:47.558723+00
95a24237-ebb4-4eaf-a0a5-a495524337fc	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	تم قبول جزء من طلبك	قبل البائع طلبك، بانتظار الدفع	SELLER_ORDER	03dca6eb-a75e-4962-9732-9fe8bfb9d786	f	2026-12-20 10:49:47.559157+00
ee5662ec-071a-4d1e-b76e-e7689f6dd13b	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	إيصال دفع بانتظار المراجعة	قدم المشتري إيصال دفع للطلب 295fd15e-d8be-41e7-9179-17c3a8ef6b01	PAYMENT	64016009-f976-4aa2-8414-a8e8ab8689bd	f	2026-12-20 10:49:47.559447+00
61b9efac-9e25-4fc1-a26d-284a86dedc1f	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	تم اعتماد دفعتك	تم اعتماد الدفع للطلب 295fd15e-d8be-41e7-9179-17c3a8ef6b01	PARENT_ORDER	295fd15e-d8be-41e7-9179-17c3a8ef6b01	f	2026-12-20 10:49:47.559722+00
12fc40e6-77eb-42fc-a6df-b012ddb3d993	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	جارٍ تجهيز طلبك	بدأ البائع تجهيز الشحنة	SELLER_ORDER	03dca6eb-a75e-4962-9732-9fe8bfb9d786	f	2026-12-20 10:49:47.560088+00
d146abb3-0828-4e24-9caa-4e0773af8c8e	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك جاهز للتسليم	يمكن الآن بدء التسليم	SELLER_ORDER	03dca6eb-a75e-4962-9732-9fe8bfb9d786	f	2026-12-20 10:49:47.560437+00
f0be1dad-f5ed-4a37-9b0c-74d0e0feb5fd	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك في الطريق	بدأ تسليم طلبك	SELLER_ORDER	03dca6eb-a75e-4962-9732-9fe8bfb9d786	f	2026-12-20 10:49:47.560776+00
fc3d9aca-7cd6-4598-a51a-99efe439c21a	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	اكتمل طلب	أكد المشتري استلام الطلب	SELLER_ORDER	03dca6eb-a75e-4962-9732-9fe8bfb9d786	f	2026-12-20 10:49:47.561135+00
5c0dcad8-4f99-4c54-8b3c-f0c1391d61f4	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_REQUESTED	طلب تسوية جديد	طلب بائع تسوية بمبلغ 85500 قرش	SETTLEMENT	85b2ba6a-e96e-44d1-9de1-1e034f012bb0	f	2026-12-20 10:49:47.56142+00
329bd074-7b60-484f-864a-b505c305f471	f056f2c6-1f2d-4a04-82dc-622fae50f009	SETTLEMENT_EVENT	تم تنفيذ التسوية	تم تحويل مستحقاتك، مرجع: BANK-0eaa0985	SETTLEMENT	85b2ba6a-e96e-44d1-9de1-1e034f012bb0	f	2026-12-20 10:49:47.561766+00
2922d972-8a43-489d-8976-6981a56cd44f	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم 0804930f-e548-4b62-963d-c75e60fdfb76	PARENT_ORDER	e8901088-784b-428d-b0d6-4bc7db5fac2e	f	2026-12-20 10:54:32.852427+00
b5c52561-378c-4c79-a51a-70201c521a68	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم e8901088-784b-428d-b0d6-4bc7db5fac2e قيد المراجعة من البائعين	PARENT_ORDER	e8901088-784b-428d-b0d6-4bc7db5fac2e	f	2026-12-20 10:54:32.853075+00
205febf4-f45b-44a8-953e-9cc24a11b8dd	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	إلغاء طلب	ألغى المشتري طلبه	SELLER_ORDER	0804930f-e548-4b62-963d-c75e60fdfb76	f	2026-12-20 10:57:13.018936+00
afcd9c22-03ec-4e7e-acbf-7be5ff8e3f26	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم fa9ab4f4-74d0-4483-996b-3768a8e08e7c	PARENT_ORDER	ade1eebe-5b6c-42fe-a346-11be137917be	f	2026-12-20 10:58:28.101001+00
b17cb8b9-5491-4fa4-81a9-eb4c937550c2	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم ade1eebe-5b6c-42fe-a346-11be137917be قيد المراجعة من البائعين	PARENT_ORDER	ade1eebe-5b6c-42fe-a346-11be137917be	f	2026-12-20 10:58:28.101482+00
5278c005-a503-4047-899e-bc041e25924b	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	إلغاء طلب	ألغى المشتري طلبه	SELLER_ORDER	fa9ab4f4-74d0-4483-996b-3768a8e08e7c	f	2026-12-20 10:58:28.101818+00
e0d1a1f7-f4f5-448f-ac33-8473436a8112	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم 910845d5-48fb-4cd6-b3da-f42908c0fcf4	PARENT_ORDER	ecb1268e-a382-4d18-ba05-a9fffe63e45c	f	2026-12-20 11:04:13.401348+00
55d55956-4a27-4b0a-b27d-81623152ad6d	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم ecb1268e-a382-4d18-ba05-a9fffe63e45c قيد المراجعة من البائعين	PARENT_ORDER	ecb1268e-a382-4d18-ba05-a9fffe63e45c	f	2026-12-20 11:04:13.404419+00
118fb4ea-ea9a-4eed-81e4-774ded34faf9	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	تم قبول جزء من طلبك	قبل البائع طلبك، بانتظار الدفع	SELLER_ORDER	910845d5-48fb-4cd6-b3da-f42908c0fcf4	f	2026-12-20 11:04:13.405482+00
c8691c65-5af9-4af0-bad3-3da3562a6cd6	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	إيصال دفع بانتظار المراجعة	قدم المشتري إيصال دفع للطلب ecb1268e-a382-4d18-ba05-a9fffe63e45c	PAYMENT	fc2575a9-7c2c-408b-aae8-73c2cdf2381d	f	2026-12-20 11:04:18.420727+00
004e4875-f130-4e67-82f0-aca931ebb097	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	تم اعتماد دفعتك	تم اعتماد الدفع للطلب ecb1268e-a382-4d18-ba05-a9fffe63e45c	PARENT_ORDER	ecb1268e-a382-4d18-ba05-a9fffe63e45c	f	2026-12-20 11:04:18.421312+00
902275e3-4d0a-4754-a589-3649fddd740f	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	جارٍ تجهيز طلبك	بدأ البائع تجهيز الشحنة	SELLER_ORDER	910845d5-48fb-4cd6-b3da-f42908c0fcf4	f	2026-12-20 11:04:18.421846+00
43abd2f3-4f18-4394-bee0-16f7e62a0042	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك جاهز للتسليم	يمكن الآن بدء التسليم	SELLER_ORDER	910845d5-48fb-4cd6-b3da-f42908c0fcf4	f	2026-12-20 11:04:18.422091+00
75f4e7e5-3b2f-4e59-a5ae-35a1680f0a73	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك في الطريق	بدأ تسليم طلبك	SELLER_ORDER	910845d5-48fb-4cd6-b3da-f42908c0fcf4	f	2026-12-20 11:04:18.422361+00
799f8581-e7d8-4bad-9da8-bfffbda25e08	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	اكتمل طلب	أكد المشتري استلام الطلب	SELLER_ORDER	910845d5-48fb-4cd6-b3da-f42908c0fcf4	f	2026-12-20 11:04:18.422569+00
85943e86-2588-405a-a504-5b2b29357fd1	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_REQUESTED	طلب تسوية جديد	طلب بائع تسوية بمبلغ 85500 قرش	SETTLEMENT	5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3	f	2026-12-20 11:04:18.422809+00
d7f3ae5a-d53f-4b93-acb7-be50721de443	f056f2c6-1f2d-4a04-82dc-622fae50f009	SETTLEMENT_EVENT	تم تنفيذ التسوية	تم تحويل مستحقاتك، مرجع: BANK-0bda2a93	SETTLEMENT	5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3	f	2026-12-20 11:04:18.423033+00
7d459c05-3808-4613-9bff-5fdcbbb134cc	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم 980440a4-94ad-4e6a-b5b9-a860c6ef71fe	PARENT_ORDER	d0349a17-3c9a-4cb6-94d0-f25658e4e962	f	2026-12-20 11:20:24.60257+00
5e54fd21-70fd-40e0-8a59-bb495ffde57a	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم d0349a17-3c9a-4cb6-94d0-f25658e4e962 قيد المراجعة من البائعين	PARENT_ORDER	d0349a17-3c9a-4cb6-94d0-f25658e4e962	f	2026-12-20 11:20:24.615928+00
e0045345-7e7e-49a8-99f2-059b3d7667a6	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	إيصال دفع بانتظار المراجعة	قدم المشتري إيصال دفع للطلب d0349a17-3c9a-4cb6-94d0-f25658e4e962	PAYMENT	176950c8-e737-465a-9e5b-b5dd8904722a	f	2026-12-20 11:20:34.661375+00
2ff8f89a-d19d-46f4-bc1a-817a59985e49	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	تم قبول جزء من طلبك	قبل البائع طلبك، بانتظار الدفع	SELLER_ORDER	980440a4-94ad-4e6a-b5b9-a860c6ef71fe	f	2026-12-20 11:20:39.670637+00
721a632c-66a4-4bd9-aa8a-f75925f8de6f	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	تم اعتماد دفعتك	تم اعتماد الدفع للطلب d0349a17-3c9a-4cb6-94d0-f25658e4e962	PARENT_ORDER	d0349a17-3c9a-4cb6-94d0-f25658e4e962	f	2026-12-20 11:20:39.672448+00
14fd7175-c91d-4304-9090-6cc1a94dc3ff	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	جارٍ تجهيز طلبك	بدأ البائع تجهيز الشحنة	SELLER_ORDER	980440a4-94ad-4e6a-b5b9-a860c6ef71fe	f	2026-12-20 11:20:39.674197+00
a448f3e8-dd5a-428b-9d73-f908c5d3e3ac	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك جاهز للتسليم	يمكن الآن بدء التسليم	SELLER_ORDER	980440a4-94ad-4e6a-b5b9-a860c6ef71fe	f	2026-12-20 11:20:39.674911+00
e5a10c92-f555-4af0-8875-012c9e1c9879	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك في الطريق	بدأ تسليم طلبك	SELLER_ORDER	980440a4-94ad-4e6a-b5b9-a860c6ef71fe	f	2026-12-20 11:20:39.682022+00
cda67293-22da-437c-ab39-9cec7cbbab89	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	اكتمل طلب	أكد المشتري استلام الطلب	SELLER_ORDER	980440a4-94ad-4e6a-b5b9-a860c6ef71fe	f	2026-12-20 11:20:39.682369+00
9dbe09a4-7378-4f3e-801d-d4b9bf9d8e38	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم df202554-9b51-4fac-8792-ca09dfbc574e	PARENT_ORDER	c5d52953-e384-485d-961c-4460d1d4fda9	f	2026-12-20 11:23:39.928309+00
56e65a07-d905-48ff-ab51-06b453b21531	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم c5d52953-e384-485d-961c-4460d1d4fda9 قيد المراجعة من البائعين	PARENT_ORDER	c5d52953-e384-485d-961c-4460d1d4fda9	f	2026-12-20 11:23:39.929955+00
cbb9a58e-2319-4724-a3e2-351e8e703d1a	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	إيصال دفع بانتظار المراجعة	قدم المشتري إيصال دفع للطلب c5d52953-e384-485d-961c-4460d1d4fda9	PAYMENT	92e25207-4d84-42c0-b7bc-2b3ea43888be	f	2026-12-20 11:23:39.930491+00
0584c0b6-6172-4cbf-b207-120bf3b79463	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم fe3b0467-eac4-4ad8-8d7f-2ac5ec3add28	PARENT_ORDER	d6e74712-dead-4b47-937b-4bf2a09e8487	f	2026-12-20 11:25:15.037889+00
64efeee1-baaf-4f8a-a283-a1e2fd169872	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم d6e74712-dead-4b47-937b-4bf2a09e8487 قيد المراجعة من البائعين	PARENT_ORDER	d6e74712-dead-4b47-937b-4bf2a09e8487	f	2026-12-20 11:25:15.038653+00
de18fecb-5326-4b79-af83-17e900a3c0d4	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	إيصال دفع بانتظار المراجعة	قدم المشتري إيصال دفع للطلب d6e74712-dead-4b47-937b-4bf2a09e8487	PAYMENT	82ce944f-ec25-4198-9e5d-bc9d69e52a18	f	2026-12-20 11:25:15.038954+00
c6e897b8-886c-4673-9785-5a915b225503	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم cb7f9af0-9c31-426f-bbd0-d76aad038546	PARENT_ORDER	57fc271a-0000-4215-af7d-df38fa52bfe8	f	2026-12-20 11:27:45.198594+00
123fd645-8b98-422b-b8e7-413fd335b644	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم 57fc271a-0000-4215-af7d-df38fa52bfe8 قيد المراجعة من البائعين	PARENT_ORDER	57fc271a-0000-4215-af7d-df38fa52bfe8	f	2026-12-20 11:27:45.199335+00
6117e7fd-d9ca-4a1b-b568-5c6f0b0b7bbd	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	إيصال دفع بانتظار المراجعة	قدم المشتري إيصال دفع للطلب 57fc271a-0000-4215-af7d-df38fa52bfe8	PAYMENT	51d445ca-2fb5-4772-b6b6-3a1c32a615da	f	2026-12-20 11:27:45.199747+00
a99ea5bf-0dc2-4dca-aeab-c314be6de640	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	تم قبول جزء من طلبك	قبل البائع طلبك، بانتظار الدفع	SELLER_ORDER	cb7f9af0-9c31-426f-bbd0-d76aad038546	f	2026-12-20 11:28:55.270826+00
f9e6995a-19ab-4dbe-a646-9a60fa12f5f8	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	تم اعتماد دفعتك	تم اعتماد الدفع للطلب 57fc271a-0000-4215-af7d-df38fa52bfe8	PARENT_ORDER	57fc271a-0000-4215-af7d-df38fa52bfe8	f	2026-12-20 11:28:55.271377+00
f3adacff-93d9-461f-be87-d168c7191edb	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم db0a1908-2fdf-4ee6-a05d-09a451176f24	PARENT_ORDER	ab102540-6886-4f3e-94f0-89c5ad45e5aa	f	2026-12-20 11:29:45.345504+00
e300afe1-98db-40fd-8bc5-1b0f29376ec1	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم ab102540-6886-4f3e-94f0-89c5ad45e5aa قيد المراجعة من البائعين	PARENT_ORDER	ab102540-6886-4f3e-94f0-89c5ad45e5aa	f	2026-12-20 11:29:45.346683+00
44bb8f23-1e08-4500-89d2-d965d39f11c1	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	إيصال دفع بانتظار المراجعة	قدم المشتري إيصال دفع للطلب ab102540-6886-4f3e-94f0-89c5ad45e5aa	PAYMENT	8cd91cac-231b-49b0-a8da-a9feffabd093	f	2026-12-20 11:29:45.34707+00
78ab495b-d4a7-4541-9643-e62bf78365b3	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	تم قبول جزء من طلبك	قبل البائع طلبك، بانتظار الدفع	SELLER_ORDER	db0a1908-2fdf-4ee6-a05d-09a451176f24	f	2026-12-20 11:30:55.416492+00
b716e5b3-29c4-40f7-980b-86b3b8ff5c86	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	تم اعتماد دفعتك	تم اعتماد الدفع للطلب ab102540-6886-4f3e-94f0-89c5ad45e5aa	PARENT_ORDER	ab102540-6886-4f3e-94f0-89c5ad45e5aa	f	2026-12-20 11:30:55.417018+00
42e5d717-0c83-492e-8716-976e148ba248	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم b0a643af-af8b-4b8f-9ee6-62aa9791ad8d	PARENT_ORDER	fbc03d4b-17be-41b5-9761-e29da3e6fed0	f	2026-12-20 11:32:20.568398+00
ba33c580-22e0-412b-89ef-190194571981	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم fbc03d4b-17be-41b5-9761-e29da3e6fed0 قيد المراجعة من البائعين	PARENT_ORDER	fbc03d4b-17be-41b5-9761-e29da3e6fed0	f	2026-12-20 11:32:20.569099+00
998f8bc3-32a1-4837-8968-b2348ac98ecd	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	إيصال دفع بانتظار المراجعة	قدم المشتري إيصال دفع للطلب fbc03d4b-17be-41b5-9761-e29da3e6fed0	PAYMENT	1b2e736e-70f2-42bb-9d5a-5e6af1425335	f	2026-12-20 11:32:20.569381+00
3fa73201-40b2-41d1-ba7b-6271010a6400	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	تم قبول جزء من طلبك	قبل البائع طلبك، بانتظار الدفع	SELLER_ORDER	b0a643af-af8b-4b8f-9ee6-62aa9791ad8d	f	2026-12-20 11:32:20.569901+00
40372ebd-9035-438e-b8f6-d1e301fb2327	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	تم اعتماد دفعتك	تم اعتماد الدفع للطلب fbc03d4b-17be-41b5-9761-e29da3e6fed0	PARENT_ORDER	fbc03d4b-17be-41b5-9761-e29da3e6fed0	f	2026-12-20 11:32:20.570163+00
dfd33d83-8cd2-4a1c-aad7-c2bfe4b5bd80	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	جارٍ تجهيز طلبك	بدأ البائع تجهيز الشحنة	SELLER_ORDER	b0a643af-af8b-4b8f-9ee6-62aa9791ad8d	f	2026-12-20 11:32:20.57062+00
970a5c94-983a-4788-85e5-d435b1991a2b	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك جاهز للتسليم	يمكن الآن بدء التسليم	SELLER_ORDER	b0a643af-af8b-4b8f-9ee6-62aa9791ad8d	f	2026-12-20 11:32:20.570893+00
e68cf477-9c73-4b5c-829d-0b0ea640b3ad	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك في الطريق	بدأ تسليم طلبك	SELLER_ORDER	b0a643af-af8b-4b8f-9ee6-62aa9791ad8d	f	2026-12-20 11:32:20.571119+00
1fa25548-ddce-4874-815e-e6e6c1c72d77	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	ORDER_EVENT	نزاع على طلب	فتح المشتري نزاعاً: نزاع اختباري بصري: جودة المحصول	SELLER_ORDER	b0a643af-af8b-4b8f-9ee6-62aa9791ad8d	f	2026-12-20 11:32:20.571362+00
aa4a635d-5195-418f-ab56-b54c2f00d995	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم f1d2625e-3fab-4453-8ddb-bc5cfff5511d	PARENT_ORDER	2799ecb6-2a3a-452c-b0d3-101c3ff8c671	f	2026-12-20 11:32:30.600409+00
1a13387c-13af-4086-9d1d-21214a2c3e10	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم 2799ecb6-2a3a-452c-b0d3-101c3ff8c671 قيد المراجعة من البائعين	PARENT_ORDER	2799ecb6-2a3a-452c-b0d3-101c3ff8c671	f	2026-12-20 11:32:30.601821+00
b799c246-db0b-4fbd-988c-0fddeb139b8d	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	إيصال دفع بانتظار المراجعة	قدم المشتري إيصال دفع للطلب 2799ecb6-2a3a-452c-b0d3-101c3ff8c671	PAYMENT	65161df2-f3f7-4a76-9691-668b99e2903b	f	2026-12-20 11:32:30.610999+00
c1cf9ba5-b0cb-436e-b636-47ab55a473be	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	تم قبول جزء من طلبك	قبل البائع طلبك، بانتظار الدفع	SELLER_ORDER	fe3b0467-eac4-4ad8-8d7f-2ac5ec3add28	f	2026-12-20 11:33:40.717238+00
2f27989a-8d00-4bd4-a26c-831e8997cc2c	699a698b-b347-42cf-93c5-d63ddd7d1256	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم 3abcf03f-daaf-47ec-895c-b38f188501e7	PARENT_ORDER	31206385-bd53-444e-a07f-72c4354cc819	f	2026-12-20 11:35:55.929332+00
c76952f6-cff8-4172-9800-cdf5fedd419b	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم 31206385-bd53-444e-a07f-72c4354cc819 قيد المراجعة من البائعين	PARENT_ORDER	31206385-bd53-444e-a07f-72c4354cc819	f	2026-12-20 11:35:55.929931+00
e7f87e61-9a10-4af5-986e-2d5d091ced46	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	إيصال دفع بانتظار المراجعة	قدم المشتري إيصال دفع للطلب 31206385-bd53-444e-a07f-72c4354cc819	PAYMENT	dd42948a-3278-438d-8126-6bd17f99bcb4	f	2026-12-20 11:35:55.930208+00
5c639dc5-0536-4ce9-b131-859d96f3564a	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	تم قبول جزء من طلبك	قبل البائع طلبك، بانتظار الدفع	SELLER_ORDER	3abcf03f-daaf-47ec-895c-b38f188501e7	f	2026-12-20 11:35:55.930456+00
d22c6052-6b5a-415c-9745-af82344a9e67	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	تم اعتماد دفعتك	تم اعتماد الدفع للطلب 31206385-bd53-444e-a07f-72c4354cc819	PARENT_ORDER	31206385-bd53-444e-a07f-72c4354cc819	f	2026-12-20 11:35:55.930649+00
67ba6ce4-4fd4-4196-b14f-724397e03aeb	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	جارٍ تجهيز طلبك	بدأ البائع تجهيز الشحنة	SELLER_ORDER	3abcf03f-daaf-47ec-895c-b38f188501e7	f	2026-12-20 11:35:55.93086+00
251856d6-2880-483f-aecd-08b8aef665a9	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك جاهز للتسليم	يمكن الآن بدء التسليم	SELLER_ORDER	3abcf03f-daaf-47ec-895c-b38f188501e7	f	2026-12-20 11:35:55.931029+00
29dfd305-9051-4bbb-87a0-5adde6430dbc	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك في الطريق	بدأ تسليم طلبك	SELLER_ORDER	3abcf03f-daaf-47ec-895c-b38f188501e7	f	2026-12-20 11:35:55.931209+00
c9dbdeef-0131-4d34-8935-c43332d49eee	699a698b-b347-42cf-93c5-d63ddd7d1256	ORDER_EVENT	نزاع على طلب	فتح المشتري نزاعاً: نزاع اختباري بصري: جودة المحصول	SELLER_ORDER	3abcf03f-daaf-47ec-895c-b38f188501e7	f	2026-12-20 11:35:55.931389+00
acbac4a6-d83b-457f-b5c7-a9e45d7fff71	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	تم حل النزاع	قرار الإدارة: COMPLETED	SELLER_ORDER	3abcf03f-daaf-47ec-895c-b38f188501e7	f	2026-12-20 11:36:05.95848+00
25005713-1653-4e5f-a9a4-cff092919d62	699a698b-b347-42cf-93c5-d63ddd7d1256	ORDER_EVENT	تم حل النزاع	قرار الإدارة: COMPLETED	SELLER_ORDER	3abcf03f-daaf-47ec-895c-b38f188501e7	f	2026-12-20 11:36:05.959255+00
cb083df0-ec94-439a-8a52-e6aae755cb10	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	طلب جديد	لديك طلب جديد رقم 75726f40-e44e-41b3-95b9-16f575b01710	PARENT_ORDER	31af7b79-e555-405d-807d-9174b5091912	f	2026-12-20 11:36:10.970332+00
a7213d6c-bd82-4c74-ace6-8f8ad7c6764d	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	تم استلام طلبك	طلبك رقم 31af7b79-e555-405d-807d-9174b5091912 قيد المراجعة من البائعين	PARENT_ORDER	31af7b79-e555-405d-807d-9174b5091912	f	2026-12-20 11:36:10.971168+00
6d05ed1f-434b-415f-be02-79da439af43c	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	إيصال دفع بانتظار المراجعة	قدم المشتري إيصال دفع للطلب 31af7b79-e555-405d-807d-9174b5091912	PAYMENT	eb5f7eb4-7d1d-4ee2-b5c0-8918c7148abe	f	2026-12-20 11:36:10.971966+00
add6b9a6-515e-4dbb-8068-f233ed317795	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	تم قبول جزء من طلبك	قبل البائع طلبك، بانتظار الدفع	SELLER_ORDER	75726f40-e44e-41b3-95b9-16f575b01710	f	2026-12-20 11:37:16.055297+00
fc9513b5-f59e-4732-b458-a5b002b83759	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	تم اعتماد دفعتك	تم اعتماد الدفع للطلب 31af7b79-e555-405d-807d-9174b5091912	PARENT_ORDER	31af7b79-e555-405d-807d-9174b5091912	f	2026-12-20 11:37:21.060693+00
8aebe621-9d06-49fe-9572-c2b7385cd43a	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	جارٍ تجهيز طلبك	بدأ البائع تجهيز الشحنة	SELLER_ORDER	75726f40-e44e-41b3-95b9-16f575b01710	f	2026-12-20 11:37:21.061755+00
2831cc48-aaa2-4d05-961a-da1298225a35	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك جاهز للتسليم	يمكن الآن بدء التسليم	SELLER_ORDER	75726f40-e44e-41b3-95b9-16f575b01710	f	2026-12-20 11:37:21.062579+00
fe0bb043-6aee-4d98-9934-79030e7c7f9c	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	طلبك في الطريق	بدأ تسليم طلبك	SELLER_ORDER	75726f40-e44e-41b3-95b9-16f575b01710	f	2026-12-20 11:37:26.071674+00
1de20b40-0d06-4a54-8edf-11331b54c891	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	اكتمل طلب	أكد المشتري استلام الطلب	SELLER_ORDER	75726f40-e44e-41b3-95b9-16f575b01710	f	2026-12-20 11:37:26.072812+00
\.


--
-- Data for Name: order_items; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.order_items (id, seller_order_id, product_id, product_name, unit, unit_price_minor, quantity, line_total_minor) FROM stdin;
fa639305-9e11-4c2f-bcad-241994a0bdeb	e8eb5bae-4a90-4243-886d-c49a4558fd61	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	بصل أحمر	KG	45000	2	90000
23d7f56d-c05b-44a5-9a6f-7a7cec5fbbed	b48cf7a2-c72c-4cd6-9bcb-001d24e33940	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	بصل أحمر	KG	45000	2	90000
8771319f-2eae-4648-a956-e6e4e45a1131	c1d09b8e-ff95-4d09-8f16-cd1a71b194db	7c53439c-9973-4047-8e92-af66c827f6af	عسل طبيعي - كمية أخيرة	PIECE	900000	1	900000
478458bd-195d-40b9-89b1-e1a6953aa6ec	788a6302-0978-4065-9cf0-6e840d251ec4	7c53439c-9973-4047-8e92-af66c827f6af	عسل طبيعي - كمية أخيرة	PIECE	900000	1	900000
51e3b4b6-47c7-4583-bd83-e7b0a4a23ad4	03dca6eb-a75e-4962-9732-9fe8bfb9d786	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	بصل أحمر	KG	45000	2	90000
83237351-46b5-4e63-8f2e-acc98f81e884	0804930f-e548-4b62-963d-c75e60fdfb76	7c53439c-9973-4047-8e92-af66c827f6af	عسل طبيعي - كمية أخيرة	PIECE	900000	1	900000
2575f27c-7cf6-44fc-80e3-7012d308bf7c	fa9ab4f4-74d0-4483-996b-3768a8e08e7c	7c53439c-9973-4047-8e92-af66c827f6af	عسل طبيعي - كمية أخيرة	PIECE	900000	1	900000
2932ede6-7afc-44e3-8f76-5e4505d6c6b7	910845d5-48fb-4cd6-b3da-f42908c0fcf4	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	بصل أحمر	KG	45000	2	90000
17128e93-d7bf-48e9-847b-e32f6ef4deba	980440a4-94ad-4e6a-b5b9-a860c6ef71fe	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	بصل أحمر	KG	45000	2	90000
de218bab-0b94-460b-ba9e-b003bbd0cc0c	df202554-9b51-4fac-8792-ca09dfbc574e	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	بصل أحمر	KG	45000	1	45000
57c22f53-24f7-4184-9f5c-26fc5295ebd8	fe3b0467-eac4-4ad8-8d7f-2ac5ec3add28	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	بصل أحمر	KG	45000	1	45000
8092d6da-ce57-4c00-be8d-4b04dece949a	cb7f9af0-9c31-426f-bbd0-d76aad038546	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	بصل أحمر	KG	45000	1	45000
4a138c5a-dbfc-4c13-ae9e-61be25c1894e	db0a1908-2fdf-4ee6-a05d-09a451176f24	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	بصل أحمر	KG	45000	1	45000
65e6dc5c-fb1b-4e53-b7d6-a9024c6bf97f	b0a643af-af8b-4b8f-9ee6-62aa9791ad8d	0be33c98-9d80-45fc-8d89-a42f695b67a6	محصول بصري 1797766317056	KG	5000	1	5000
b0757dae-9e3c-4dcc-9804-9e40f4fcce23	f1d2625e-3fab-4453-8ddb-bc5cfff5511d	0be33c98-9d80-45fc-8d89-a42f695b67a6	محصول بصري 1797766317056	KG	5000	1	5000
b59b1bd2-68f4-4aee-bbd5-2988d0aeda45	3abcf03f-daaf-47ec-895c-b38f188501e7	02437309-f05e-4927-ada3-c700e1874727	محصول بصري 1797766532584	KG	5000	1	5000
4c403648-fb81-4bb1-b5ae-470739b3c382	75726f40-e44e-41b3-95b9-16f575b01710	52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	بصل أحمر	KG	45000	1	45000
\.


--
-- Data for Name: outbox_events; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.outbox_events (id, aggregate_type, aggregate_id, event_type, payload, status, attempts, last_error, created_at, processed_at) FROM stdin;
4d2c2980-63d1-4460-ab3f-34c2f7b4ba1c	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم 980440a4-94ad-4e6a-b5b9-a860c6ef71fe","referenceType":"PARENT_ORDER","referenceId":"d0349a17-3c9a-4cb6-94d0-f25658e4e962"}	SENT	0	\N	2026-12-20 11:20:21.369991+00	2026-12-20 11:20:24.614525+00
775e95c4-4981-4826-870b-a6dbe56f6219	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم d0349a17-3c9a-4cb6-94d0-f25658e4e962 قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"d0349a17-3c9a-4cb6-94d0-f25658e4e962"}	SENT	0	\N	2026-12-20 11:20:21.394723+00	2026-12-20 11:20:24.616138+00
45efe138-e785-439b-ab78-ec6726dc2525	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"تم قبول جزء من طلبك","body":"قبل البائع طلبك، بانتظار الدفع","referenceType":"SELLER_ORDER","referenceId":"980440a4-94ad-4e6a-b5b9-a860c6ef71fe"}	SENT	0	\N	2026-12-20 11:20:35.174461+00	2026-12-20 11:20:39.671622+00
f2f54e4b-5534-42d3-b2c0-6baeaec44bb9	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك في الطريق","body":"بدأ تسليم طلبك","referenceType":"SELLER_ORDER","referenceId":"980440a4-94ad-4e6a-b5b9-a860c6ef71fe"}	SENT	0	\N	2026-12-20 11:20:35.884624+00	2026-12-20 11:20:39.682147+00
9a3af7a3-7413-48f7-bd0c-134ddc8bd30b	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"PAYMENT_PENDING_VERIFICATION","title":"إيصال دفع بانتظار المراجعة","body":"قدم المشتري إيصال دفع للطلب c5d52953-e384-485d-961c-4460d1d4fda9","referenceType":"PAYMENT","referenceId":"92e25207-4d84-42c0-b7bc-2b3ea43888be"}	SENT	0	\N	2026-12-20 11:23:35.254698+00	2026-12-20 11:23:39.930803+00
f386c19b-f917-4a38-a127-6c715dd80c21	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم e8eb5bae-4a90-4243-886d-c49a4558fd61","referenceType":"PARENT_ORDER","referenceId":"24f26b37-43f3-445f-9a45-233efb110eb2"}	SENT	0	\N	2026-12-20 10:16:01.268088+00	2026-12-20 10:38:47.603017+00
4274bde8-c71b-4b4c-9435-7cda09856f08	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم 24f26b37-43f3-445f-9a45-233efb110eb2 قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"24f26b37-43f3-445f-9a45-233efb110eb2"}	SENT	0	\N	2026-12-20 10:16:01.278093+00	2026-12-20 10:38:47.604928+00
de7be2d0-6a65-4c07-8646-e07717e53262	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"تم قبول جزء من طلبك","body":"قبل البائع طلبك، بانتظار الدفع","referenceType":"SELLER_ORDER","referenceId":"e8eb5bae-4a90-4243-886d-c49a4558fd61"}	SENT	0	\N	2026-12-20 10:16:01.43063+00	2026-12-20 10:38:47.605579+00
20841393-519d-4d85-b653-a860f080d560	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"PAYMENT_PENDING_VERIFICATION","title":"إيصال دفع بانتظار المراجعة","body":"قدم المشتري إيصال دفع للطلب 24f26b37-43f3-445f-9a45-233efb110eb2","referenceType":"PAYMENT","referenceId":"33961419-11fd-40fd-a6c4-cf4016e889b5"}	SENT	0	\N	2026-12-20 10:16:01.551985+00	2026-12-20 10:38:47.605967+00
06fbc4c8-7891-4e92-9256-8c0ed4a5e4e0	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"PAYMENT_VERIFIED","title":"تم اعتماد دفعتك","body":"تم اعتماد الدفع للطلب 24f26b37-43f3-445f-9a45-233efb110eb2","referenceType":"PARENT_ORDER","referenceId":"24f26b37-43f3-445f-9a45-233efb110eb2"}	SENT	0	\N	2026-12-20 10:16:01.714458+00	2026-12-20 10:38:47.606482+00
dc2b504f-6189-46f4-8c22-b9925ab2dedf	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"جارٍ تجهيز طلبك","body":"بدأ البائع تجهيز الشحنة","referenceType":"SELLER_ORDER","referenceId":"e8eb5bae-4a90-4243-886d-c49a4558fd61"}	SENT	0	\N	2026-12-20 10:16:01.778781+00	2026-12-20 10:38:47.606845+00
1c16d006-fbfc-460c-9330-c6b7c2c7666f	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك جاهز للتسليم","body":"يمكن الآن بدء التسليم","referenceType":"SELLER_ORDER","referenceId":"e8eb5bae-4a90-4243-886d-c49a4558fd61"}	SENT	0	\N	2026-12-20 10:16:01.805943+00	2026-12-20 10:38:47.607163+00
9a25377c-0b29-41b5-8a81-0eae08639990	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك في الطريق","body":"بدأ تسليم طلبك","referenceType":"SELLER_ORDER","referenceId":"e8eb5bae-4a90-4243-886d-c49a4558fd61"}	SENT	0	\N	2026-12-20 10:16:01.833838+00	2026-12-20 10:38:47.607641+00
38717351-48b3-427b-8d5e-e9dd919d1f9a	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"ORDER_EVENT","title":"اكتمل طلب","body":"أكد المشتري استلام الطلب","referenceType":"SELLER_ORDER","referenceId":"e8eb5bae-4a90-4243-886d-c49a4558fd61"}	SENT	0	\N	2026-12-20 10:16:01.870681+00	2026-12-20 10:38:47.608151+00
3ec2e2b9-8570-4743-8c7f-9d0322d4daf4	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"PAYMENT_PENDING_VERIFICATION","title":"إيصال دفع بانتظار المراجعة","body":"قدم المشتري إيصال دفع للطلب 57fc271a-0000-4215-af7d-df38fa52bfe8","referenceType":"PAYMENT","referenceId":"51d445ca-2fb5-4772-b6b6-3a1c32a615da"}	SENT	0	\N	2026-12-20 11:27:44.357368+00	2026-12-20 11:27:45.199902+00
0905113b-7461-4be7-b94e-d833191e8a4d	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"تم قبول جزء من طلبك","body":"قبل البائع طلبك، بانتظار الدفع","referenceType":"SELLER_ORDER","referenceId":"cb7f9af0-9c31-426f-bbd0-d76aad038546"}	SENT	0	\N	2026-12-20 11:28:53.639058+00	2026-12-20 11:28:55.271141+00
0adc6dd4-f51e-4f66-902e-7caf6b7ec5a0	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"PAYMENT_VERIFIED","title":"تم اعتماد دفعتك","body":"تم اعتماد الدفع للطلب 57fc271a-0000-4215-af7d-df38fa52bfe8","referenceType":"PARENT_ORDER","referenceId":"57fc271a-0000-4215-af7d-df38fa52bfe8"}	SENT	0	\N	2026-12-20 11:28:54.407297+00	2026-12-20 11:28:55.27159+00
62678b6a-6e84-41ba-ac06-68b89945faca	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"تم قبول جزء من طلبك","body":"قبل البائع طلبك، بانتظار الدفع","referenceType":"SELLER_ORDER","referenceId":"fe3b0467-eac4-4ad8-8d7f-2ac5ec3add28"}	SENT	0	\N	2026-12-20 11:33:37.885187+00	2026-12-20 11:33:40.717703+00
8b4784b5-79c6-47d4-ad5e-0898dbfb3fdd	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_REQUESTED	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"SETTLEMENT_REQUESTED","title":"طلب تسوية جديد","body":"طلب بائع تسوية بمبلغ 85500 قرش","referenceType":"SETTLEMENT","referenceId":"f73c40bc-6591-44e0-ad00-ce7d955bba32"}	SENT	0	\N	2026-12-20 10:16:01.929503+00	2026-12-20 10:38:47.608609+00
641ba22b-9975-4e48-af66-325b820176e2	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SETTLEMENT_EVENT	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SETTLEMENT_EVENT","title":"تم تنفيذ التسوية","body":"تم تحويل مستحقاتك، مرجع: BANK-b97ddcf8","referenceType":"SETTLEMENT","referenceId":"f73c40bc-6591-44e0-ad00-ce7d955bba32"}	SENT	0	\N	2026-12-20 10:16:01.983089+00	2026-12-20 10:38:47.609055+00
af371e65-27f4-4a79-a481-b637c17f5073	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"PAYMENT_PENDING_VERIFICATION","title":"إيصال دفع بانتظار المراجعة","body":"قدم المشتري إيصال دفع للطلب d0349a17-3c9a-4cb6-94d0-f25658e4e962","referenceType":"PAYMENT","referenceId":"176950c8-e737-465a-9e5b-b5dd8904722a"}	SENT	0	\N	2026-12-20 11:20:34.457607+00	2026-12-20 11:20:34.661694+00
6f32641b-c62f-45ad-8377-3a2c9b43d432	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"PAYMENT_VERIFIED","title":"تم اعتماد دفعتك","body":"تم اعتماد الدفع للطلب d0349a17-3c9a-4cb6-94d0-f25658e4e962","referenceType":"PARENT_ORDER","referenceId":"d0349a17-3c9a-4cb6-94d0-f25658e4e962"}	SENT	0	\N	2026-12-20 11:20:35.219612+00	2026-12-20 11:20:39.673315+00
bf775d87-5fe3-48f2-911b-99cdc16f732b	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم b48cf7a2-c72c-4cd6-9bcb-001d24e33940","referenceType":"PARENT_ORDER","referenceId":"6c5c483d-3f84-422f-a426-1705bed01e58"}	SENT	0	\N	2026-12-20 10:39:55.503569+00	2026-12-20 10:39:57.728555+00
31986146-e37f-4ab8-8ff8-f24c511905a4	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم 6c5c483d-3f84-422f-a426-1705bed01e58 قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"6c5c483d-3f84-422f-a426-1705bed01e58"}	SENT	0	\N	2026-12-20 10:39:55.516892+00	2026-12-20 10:39:57.729078+00
f890a26a-f20c-4b5a-9e2e-881ed575e2b7	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"تم قبول جزء من طلبك","body":"قبل البائع طلبك، بانتظار الدفع","referenceType":"SELLER_ORDER","referenceId":"b48cf7a2-c72c-4cd6-9bcb-001d24e33940"}	SENT	0	\N	2026-12-20 10:39:55.669369+00	2026-12-20 10:39:57.729483+00
a1226a07-240a-44fb-a9bd-af07cadfb9b9	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"PAYMENT_PENDING_VERIFICATION","title":"إيصال دفع بانتظار المراجعة","body":"قدم المشتري إيصال دفع للطلب 6c5c483d-3f84-422f-a426-1705bed01e58","referenceType":"PAYMENT","referenceId":"e97f78f6-c805-4cb9-82ee-bb72a2fc89c4"}	SENT	0	\N	2026-12-20 10:39:56.405759+00	2026-12-20 10:39:57.729852+00
7660d8a8-f89b-4a90-a1c0-4556c0947f20	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"PAYMENT_VERIFIED","title":"تم اعتماد دفعتك","body":"تم اعتماد الدفع للطلب 6c5c483d-3f84-422f-a426-1705bed01e58","referenceType":"PARENT_ORDER","referenceId":"6c5c483d-3f84-422f-a426-1705bed01e58"}	SENT	0	\N	2026-12-20 10:39:56.507533+00	2026-12-20 10:39:57.730215+00
40c60d46-93a7-4bb1-b3a2-948885ce722f	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"جارٍ تجهيز طلبك","body":"بدأ البائع تجهيز الشحنة","referenceType":"SELLER_ORDER","referenceId":"b48cf7a2-c72c-4cd6-9bcb-001d24e33940"}	SENT	0	\N	2026-12-20 10:39:56.560985+00	2026-12-20 10:39:57.73056+00
16fef5bc-e69b-42ff-9ecd-90e5bfb407f1	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك جاهز للتسليم","body":"يمكن الآن بدء التسليم","referenceType":"SELLER_ORDER","referenceId":"b48cf7a2-c72c-4cd6-9bcb-001d24e33940"}	SENT	0	\N	2026-12-20 10:39:56.581772+00	2026-12-20 10:39:57.731217+00
9ad87897-faad-45d7-a558-32186476dcc7	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم c1d09b8e-ff95-4d09-8f16-cd1a71b194db","referenceType":"PARENT_ORDER","referenceId":"1ac6b71e-a8fa-43ce-a8c2-c095806e3d83"}	SENT	0	\N	2026-12-20 10:40:42.281967+00	2026-12-20 10:40:42.788843+00
9da28f95-5acd-461c-b3c5-2ec8b8e5b5a7	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم 1ac6b71e-a8fa-43ce-a8c2-c095806e3d83 قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"1ac6b71e-a8fa-43ce-a8c2-c095806e3d83"}	SENT	0	\N	2026-12-20 10:40:42.282668+00	2026-12-20 10:40:42.789278+00
8a4e39c8-2aa7-417e-9dc8-94bd8da7f07b	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"ORDER_EVENT","title":"إلغاء طلب","body":"ألغى المشتري طلبه","referenceType":"SELLER_ORDER","referenceId":"c1d09b8e-ff95-4d09-8f16-cd1a71b194db"}	SENT	0	\N	2026-12-20 10:41:25.644802+00	2026-12-20 10:41:27.843997+00
aab78367-25e5-42fc-a28f-f98c1f3ca731	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم 788a6302-0978-4065-9cf0-6e840d251ec4","referenceType":"PARENT_ORDER","referenceId":"87c9ab2a-b63a-42cc-ae1a-67380cbdb4db"}	SENT	0	\N	2026-12-20 10:42:13.857752+00	2026-12-20 10:42:17.89738+00
4ef4eee1-5ebe-4f5e-842b-42179a5cff0b	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم 87c9ab2a-b63a-42cc-ae1a-67380cbdb4db قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"87c9ab2a-b63a-42cc-ae1a-67380cbdb4db"}	SENT	0	\N	2026-12-20 10:42:13.860869+00	2026-12-20 10:42:17.897896+00
6712872c-60f3-425e-8c92-173673487d1c	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"ORDER_EVENT","title":"إلغاء طلب","body":"ألغى المشتري طلبه","referenceType":"SELLER_ORDER","referenceId":"788a6302-0978-4065-9cf0-6e840d251ec4"}	SENT	0	\N	2026-12-20 10:42:13.986181+00	2026-12-20 10:42:17.898357+00
da7d1716-e1e2-48e5-88e8-fc46e3588ef7	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك في الطريق","body":"بدأ تسليم طلبك","referenceType":"SELLER_ORDER","referenceId":"b48cf7a2-c72c-4cd6-9bcb-001d24e33940"}	SENT	0	\N	2026-12-20 10:39:56.60225+00	2026-12-20 10:39:57.732182+00
c258ceed-527c-4c40-9950-6ec5d786528f	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"ORDER_EVENT","title":"اكتمل طلب","body":"أكد المشتري استلام الطلب","referenceType":"SELLER_ORDER","referenceId":"b48cf7a2-c72c-4cd6-9bcb-001d24e33940"}	SENT	0	\N	2026-12-20 10:39:56.626319+00	2026-12-20 10:39:57.73267+00
e057162c-48b7-485f-8580-e80f650980b4	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_REQUESTED	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"SETTLEMENT_REQUESTED","title":"طلب تسوية جديد","body":"طلب بائع تسوية بمبلغ 85500 قرش","referenceType":"SETTLEMENT","referenceId":"34e16fc1-8093-43b8-bced-8b7f702d2f58"}	SENT	0	\N	2026-12-20 10:39:56.674811+00	2026-12-20 10:39:57.732968+00
745033a5-44f1-471e-a249-30641b52edcb	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SETTLEMENT_EVENT	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SETTLEMENT_EVENT","title":"تم تنفيذ التسوية","body":"تم تحويل مستحقاتك، مرجع: BANK-47fa72f1","referenceType":"SETTLEMENT","referenceId":"34e16fc1-8093-43b8-bced-8b7f702d2f58"}	SENT	0	\N	2026-12-20 10:39:56.719341+00	2026-12-20 10:39:57.733267+00
43f2ca6e-ebd5-455e-b6c7-b26a861da720	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"ORDER_EVENT","title":"اكتمل طلب","body":"أكد المشتري استلام الطلب","referenceType":"SELLER_ORDER","referenceId":"980440a4-94ad-4e6a-b5b9-a860c6ef71fe"}	SENT	0	\N	2026-12-20 11:20:38.211704+00	2026-12-20 11:20:39.682522+00
3c943879-118e-47e2-9d79-6ecab4ad301c	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم 03dca6eb-a75e-4962-9732-9fe8bfb9d786","referenceType":"PARENT_ORDER","referenceId":"295fd15e-d8be-41e7-9179-17c3a8ef6b01"}	SENT	0	\N	2026-12-20 10:49:45.58058+00	2026-12-20 10:49:47.556922+00
abed567e-76ea-41ff-aef0-e89577a625e7	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم 295fd15e-d8be-41e7-9179-17c3a8ef6b01 قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"295fd15e-d8be-41e7-9179-17c3a8ef6b01"}	SENT	0	\N	2026-12-20 10:49:45.593299+00	2026-12-20 10:49:47.558964+00
fa05c329-69ea-4d52-a3ad-8f67825ff072	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"تم قبول جزء من طلبك","body":"قبل البائع طلبك، بانتظار الدفع","referenceType":"SELLER_ORDER","referenceId":"03dca6eb-a75e-4962-9732-9fe8bfb9d786"}	SENT	0	\N	2026-12-20 10:49:45.736426+00	2026-12-20 10:49:47.559289+00
539ee9b6-4180-483e-96bb-c796bd8d1882	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"PAYMENT_PENDING_VERIFICATION","title":"إيصال دفع بانتظار المراجعة","body":"قدم المشتري إيصال دفع للطلب 295fd15e-d8be-41e7-9179-17c3a8ef6b01","referenceType":"PAYMENT","referenceId":"64016009-f976-4aa2-8414-a8e8ab8689bd"}	SENT	0	\N	2026-12-20 10:49:46.094801+00	2026-12-20 10:49:47.55958+00
60e72ce6-02f2-4f40-a6d0-c6302e45969b	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"PAYMENT_VERIFIED","title":"تم اعتماد دفعتك","body":"تم اعتماد الدفع للطلب 295fd15e-d8be-41e7-9179-17c3a8ef6b01","referenceType":"PARENT_ORDER","referenceId":"295fd15e-d8be-41e7-9179-17c3a8ef6b01"}	SENT	0	\N	2026-12-20 10:49:46.198427+00	2026-12-20 10:49:47.5599+00
36458e4c-b6fc-4c86-adda-3482cf157084	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم 0804930f-e548-4b62-963d-c75e60fdfb76","referenceType":"PARENT_ORDER","referenceId":"e8901088-784b-428d-b0d6-4bc7db5fac2e"}	SENT	0	\N	2026-12-20 10:54:28.317284+00	2026-12-20 10:54:32.852837+00
12bcd649-f7cb-4e52-a653-d1f9046a577c	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم e8901088-784b-428d-b0d6-4bc7db5fac2e قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"e8901088-784b-428d-b0d6-4bc7db5fac2e"}	SENT	0	\N	2026-12-20 10:54:28.318417+00	2026-12-20 10:54:32.853222+00
3a739a57-b07a-45b0-9f4e-803059d4e321	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"ORDER_EVENT","title":"إلغاء طلب","body":"ألغى المشتري طلبه","referenceType":"SELLER_ORDER","referenceId":"0804930f-e548-4b62-963d-c75e60fdfb76"}	SENT	0	\N	2026-12-20 10:57:08.904662+00	2026-12-20 10:57:13.019495+00
7410599b-ac5f-4a59-9d07-11bd2e633170	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم 910845d5-48fb-4cd6-b3da-f42908c0fcf4","referenceType":"PARENT_ORDER","referenceId":"ecb1268e-a382-4d18-ba05-a9fffe63e45c"}	SENT	0	\N	2026-12-20 11:04:13.094415+00	2026-12-20 11:04:13.403564+00
f75c5f97-7b3c-4855-8535-871e62dad58d	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم ecb1268e-a382-4d18-ba05-a9fffe63e45c قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"ecb1268e-a382-4d18-ba05-a9fffe63e45c"}	SENT	0	\N	2026-12-20 11:04:13.095723+00	2026-12-20 11:04:13.404914+00
269e79f7-507c-493d-ab81-a2e659d703e5	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"تم قبول جزء من طلبك","body":"قبل البائع طلبك، بانتظار الدفع","referenceType":"SELLER_ORDER","referenceId":"910845d5-48fb-4cd6-b3da-f42908c0fcf4"}	SENT	0	\N	2026-12-20 11:04:13.207818+00	2026-12-20 11:04:13.405738+00
c1cbda80-aecf-4f54-8c39-74331f4a759b	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"PAYMENT_VERIFIED","title":"تم اعتماد دفعتك","body":"تم اعتماد الدفع للطلب ecb1268e-a382-4d18-ba05-a9fffe63e45c","referenceType":"PARENT_ORDER","referenceId":"ecb1268e-a382-4d18-ba05-a9fffe63e45c"}	SENT	0	\N	2026-12-20 11:04:13.648925+00	2026-12-20 11:04:18.421652+00
981531b7-19dd-40c8-bcce-9eb948ef4109	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك جاهز للتسليم","body":"يمكن الآن بدء التسليم","referenceType":"SELLER_ORDER","referenceId":"910845d5-48fb-4cd6-b3da-f42908c0fcf4"}	SENT	0	\N	2026-12-20 11:04:13.698841+00	2026-12-20 11:04:18.422184+00
d2e93827-f08f-4ddf-90fe-bac69941bbbd	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"جارٍ تجهيز طلبك","body":"بدأ البائع تجهيز الشحنة","referenceType":"SELLER_ORDER","referenceId":"03dca6eb-a75e-4962-9732-9fe8bfb9d786"}	SENT	0	\N	2026-12-20 10:49:46.243035+00	2026-12-20 10:49:47.560229+00
5ebeaf9b-fe46-4f78-ac71-b9cb21739e32	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك جاهز للتسليم","body":"يمكن الآن بدء التسليم","referenceType":"SELLER_ORDER","referenceId":"03dca6eb-a75e-4962-9732-9fe8bfb9d786"}	SENT	0	\N	2026-12-20 10:49:46.262904+00	2026-12-20 10:49:47.560564+00
44824512-8c95-41f7-8004-864e61b7f1e2	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك في الطريق","body":"بدأ تسليم طلبك","referenceType":"SELLER_ORDER","referenceId":"03dca6eb-a75e-4962-9732-9fe8bfb9d786"}	SENT	0	\N	2026-12-20 10:49:46.283664+00	2026-12-20 10:49:47.560929+00
e479d00e-9327-414c-b98b-b630086603ce	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"ORDER_EVENT","title":"اكتمل طلب","body":"أكد المشتري استلام الطلب","referenceType":"SELLER_ORDER","referenceId":"03dca6eb-a75e-4962-9732-9fe8bfb9d786"}	SENT	0	\N	2026-12-20 10:49:46.309647+00	2026-12-20 10:49:47.561266+00
512081a1-01eb-42ad-be8c-d5e10f512a1a	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_REQUESTED	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"SETTLEMENT_REQUESTED","title":"طلب تسوية جديد","body":"طلب بائع تسوية بمبلغ 85500 قرش","referenceType":"SETTLEMENT","referenceId":"85b2ba6a-e96e-44d1-9de1-1e034f012bb0"}	SENT	0	\N	2026-12-20 10:49:46.358784+00	2026-12-20 10:49:47.561591+00
c33f36d9-4680-48a9-86ec-065ace13fe27	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SETTLEMENT_EVENT	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SETTLEMENT_EVENT","title":"تم تنفيذ التسوية","body":"تم تحويل مستحقاتك، مرجع: BANK-0eaa0985","referenceType":"SETTLEMENT","referenceId":"85b2ba6a-e96e-44d1-9de1-1e034f012bb0"}	SENT	0	\N	2026-12-20 10:49:46.40475+00	2026-12-20 10:49:47.561906+00
bb9c4225-771e-4113-9c16-cdc195b3b760	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"جارٍ تجهيز طلبك","body":"بدأ البائع تجهيز الشحنة","referenceType":"SELLER_ORDER","referenceId":"980440a4-94ad-4e6a-b5b9-a860c6ef71fe"}	SENT	0	\N	2026-12-20 11:20:35.839967+00	2026-12-20 11:20:39.674707+00
32777b7c-344c-4f00-b913-68a14dd7ca24	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك جاهز للتسليم","body":"يمكن الآن بدء التسليم","referenceType":"SELLER_ORDER","referenceId":"980440a4-94ad-4e6a-b5b9-a860c6ef71fe"}	SENT	0	\N	2026-12-20 11:20:35.861518+00	2026-12-20 11:20:39.681776+00
2258b4db-9007-44a5-8425-118f6c977bd1	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم df202554-9b51-4fac-8792-ca09dfbc574e","referenceType":"PARENT_ORDER","referenceId":"c5d52953-e384-485d-961c-4460d1d4fda9"}	SENT	0	\N	2026-12-20 11:23:35.159809+00	2026-12-20 11:23:39.929288+00
03fcf6a3-29f3-4287-8701-3f182f53a193	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم fa9ab4f4-74d0-4483-996b-3768a8e08e7c","referenceType":"PARENT_ORDER","referenceId":"ade1eebe-5b6c-42fe-a346-11be137917be"}	SENT	0	\N	2026-12-20 10:58:25.178929+00	2026-12-20 10:58:28.101283+00
e520bfb0-43fb-42ee-ac5b-66d0ac733063	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم ade1eebe-5b6c-42fe-a346-11be137917be قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"ade1eebe-5b6c-42fe-a346-11be137917be"}	SENT	0	\N	2026-12-20 10:58:25.180048+00	2026-12-20 10:58:28.101647+00
b8befbd4-997a-4c7c-867a-9e0558898749	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"ORDER_EVENT","title":"إلغاء طلب","body":"ألغى المشتري طلبه","referenceType":"SELLER_ORDER","referenceId":"fa9ab4f4-74d0-4483-996b-3768a8e08e7c"}	SENT	0	\N	2026-12-20 10:58:25.28572+00	2026-12-20 10:58:28.101947+00
ddedc321-a113-46a6-8ab6-bc85e35bb628	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم c5d52953-e384-485d-961c-4460d1d4fda9 قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"c5d52953-e384-485d-961c-4460d1d4fda9"}	SENT	0	\N	2026-12-20 11:23:35.162651+00	2026-12-20 11:23:39.930203+00
12609c31-8bf3-48cc-a3be-e99228c7fd04	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم fe3b0467-eac4-4ad8-8d7f-2ac5ec3add28","referenceType":"PARENT_ORDER","referenceId":"d6e74712-dead-4b47-937b-4bf2a09e8487"}	SENT	0	\N	2026-12-20 11:25:14.177717+00	2026-12-20 11:25:15.038358+00
4c780fbe-0003-4a0c-b7d2-491fc2e28a6f	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم d6e74712-dead-4b47-937b-4bf2a09e8487 قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"d6e74712-dead-4b47-937b-4bf2a09e8487"}	SENT	0	\N	2026-12-20 11:25:14.178976+00	2026-12-20 11:25:15.038805+00
01561db6-e455-45aa-bc26-8eabfdbf6ca9	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم cb7f9af0-9c31-426f-bbd0-d76aad038546","referenceType":"PARENT_ORDER","referenceId":"57fc271a-0000-4215-af7d-df38fa52bfe8"}	SENT	0	\N	2026-12-20 11:27:44.297407+00	2026-12-20 11:27:45.199051+00
0f4d7da1-d833-4f03-8ad4-23491b950c35	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"PAYMENT_PENDING_VERIFICATION","title":"إيصال دفع بانتظار المراجعة","body":"قدم المشتري إيصال دفع للطلب ecb1268e-a382-4d18-ba05-a9fffe63e45c","referenceType":"PAYMENT","referenceId":"fc2575a9-7c2c-408b-aae8-73c2cdf2381d"}	SENT	0	\N	2026-12-20 11:04:13.53757+00	2026-12-20 11:04:18.421048+00
a16711e3-7104-4a30-b534-7d70b633be36	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"جارٍ تجهيز طلبك","body":"بدأ البائع تجهيز الشحنة","referenceType":"SELLER_ORDER","referenceId":"910845d5-48fb-4cd6-b3da-f42908c0fcf4"}	SENT	0	\N	2026-12-20 11:04:13.681023+00	2026-12-20 11:04:18.421967+00
921ddde0-38d5-406e-a74f-b4119ab4ee66	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك في الطريق","body":"بدأ تسليم طلبك","referenceType":"SELLER_ORDER","referenceId":"910845d5-48fb-4cd6-b3da-f42908c0fcf4"}	SENT	0	\N	2026-12-20 11:04:13.718725+00	2026-12-20 11:04:18.422462+00
4b6aa4d5-6326-4161-9f90-e8c7a2697f52	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	SETTLEMENT_REQUESTED	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"SETTLEMENT_REQUESTED","title":"طلب تسوية جديد","body":"طلب بائع تسوية بمبلغ 85500 قرش","referenceType":"SETTLEMENT","referenceId":"5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3"}	SENT	0	\N	2026-12-20 11:04:13.775722+00	2026-12-20 11:04:18.422907+00
c4ef4949-f9d1-441c-a62c-58d6f66c8289	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"PAYMENT_PENDING_VERIFICATION","title":"إيصال دفع بانتظار المراجعة","body":"قدم المشتري إيصال دفع للطلب d6e74712-dead-4b47-937b-4bf2a09e8487","referenceType":"PAYMENT","referenceId":"82ce944f-ec25-4198-9e5d-bc9d69e52a18"}	SENT	0	\N	2026-12-20 11:25:14.255921+00	2026-12-20 11:25:15.039065+00
52996e3c-d57f-4f31-a00b-966c267347b4	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"ORDER_EVENT","title":"اكتمل طلب","body":"أكد المشتري استلام الطلب","referenceType":"SELLER_ORDER","referenceId":"910845d5-48fb-4cd6-b3da-f42908c0fcf4"}	SENT	0	\N	2026-12-20 11:04:13.739346+00	2026-12-20 11:04:18.422698+00
e4c0815f-87c2-450e-a659-068431dc3380	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SETTLEMENT_EVENT	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SETTLEMENT_EVENT","title":"تم تنفيذ التسوية","body":"تم تحويل مستحقاتك، مرجع: BANK-0bda2a93","referenceType":"SETTLEMENT","referenceId":"5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3"}	SENT	0	\N	2026-12-20 11:04:13.809891+00	2026-12-20 11:04:18.423136+00
1ff671f7-8d89-4644-9b8d-09ec339ea069	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم 57fc271a-0000-4215-af7d-df38fa52bfe8 قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"57fc271a-0000-4215-af7d-df38fa52bfe8"}	SENT	0	\N	2026-12-20 11:27:44.298976+00	2026-12-20 11:27:45.199535+00
1cff1dc6-b81c-4c79-a745-7f18200c0401	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم db0a1908-2fdf-4ee6-a05d-09a451176f24","referenceType":"PARENT_ORDER","referenceId":"ab102540-6886-4f3e-94f0-89c5ad45e5aa"}	SENT	0	\N	2026-12-20 11:29:41.418806+00	2026-12-20 11:29:45.346355+00
10458282-8ead-4010-a29b-2606e08e4719	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم ab102540-6886-4f3e-94f0-89c5ad45e5aa قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"ab102540-6886-4f3e-94f0-89c5ad45e5aa"}	SENT	0	\N	2026-12-20 11:29:41.420821+00	2026-12-20 11:29:45.346831+00
64f28ee4-3c4a-43ff-bff9-4620f4fc6a83	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"PAYMENT_PENDING_VERIFICATION","title":"إيصال دفع بانتظار المراجعة","body":"قدم المشتري إيصال دفع للطلب ab102540-6886-4f3e-94f0-89c5ad45e5aa","referenceType":"PAYMENT","referenceId":"8cd91cac-231b-49b0-a8da-a9feffabd093"}	SENT	0	\N	2026-12-20 11:29:41.474003+00	2026-12-20 11:29:45.347174+00
d9103c86-6421-48c6-8966-ce27cf4c0a05	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"تم قبول جزء من طلبك","body":"قبل البائع طلبك، بانتظار الدفع","referenceType":"SELLER_ORDER","referenceId":"db0a1908-2fdf-4ee6-a05d-09a451176f24"}	SENT	0	\N	2026-12-20 11:30:51.083213+00	2026-12-20 11:30:55.4168+00
880c9af7-0730-4fca-9a6b-6ac2938dda46	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"PAYMENT_VERIFIED","title":"تم اعتماد دفعتك","body":"تم اعتماد الدفع للطلب ab102540-6886-4f3e-94f0-89c5ad45e5aa","referenceType":"PARENT_ORDER","referenceId":"ab102540-6886-4f3e-94f0-89c5ad45e5aa"}	SENT	0	\N	2026-12-20 11:30:51.904405+00	2026-12-20 11:30:55.417161+00
da241c8b-5ab4-45c1-9512-1dac9605b745	USER	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	SELLER_ORDER_CREATED	{"recipientUserId":"f19fdfec-b0a3-4f5e-b211-01c2d368ae7e","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم b0a643af-af8b-4b8f-9ee6-62aa9791ad8d","referenceType":"PARENT_ORDER","referenceId":"fbc03d4b-17be-41b5-9761-e29da3e6fed0"}	SENT	0	\N	2026-12-20 11:32:19.238511+00	2026-12-20 11:32:20.568826+00
fca04d51-2335-4885-8d52-3aaa251520a4	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم fbc03d4b-17be-41b5-9761-e29da3e6fed0 قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"fbc03d4b-17be-41b5-9761-e29da3e6fed0"}	SENT	0	\N	2026-12-20 11:32:19.23901+00	2026-12-20 11:32:20.569254+00
abbcf585-c31f-4a56-9b1f-5998584860d6	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"PAYMENT_PENDING_VERIFICATION","title":"إيصال دفع بانتظار المراجعة","body":"قدم المشتري إيصال دفع للطلب fbc03d4b-17be-41b5-9761-e29da3e6fed0","referenceType":"PAYMENT","referenceId":"1b2e736e-70f2-42bb-9d5a-5e6af1425335"}	SENT	0	\N	2026-12-20 11:32:19.276968+00	2026-12-20 11:32:20.569611+00
b361513a-ceed-4ca7-9f3d-95125bb528f7	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"تم قبول جزء من طلبك","body":"قبل البائع طلبك، بانتظار الدفع","referenceType":"SELLER_ORDER","referenceId":"b0a643af-af8b-4b8f-9ee6-62aa9791ad8d"}	SENT	0	\N	2026-12-20 11:32:19.296015+00	2026-12-20 11:32:20.570043+00
36a37208-06b2-4bd8-8b63-c250d8aa4db1	USER	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	ORDER_EVENT	{"recipientUserId":"f19fdfec-b0a3-4f5e-b211-01c2d368ae7e","type":"ORDER_EVENT","title":"نزاع على طلب","body":"فتح المشتري نزاعاً: نزاع اختباري بصري: جودة المحصول","referenceType":"SELLER_ORDER","referenceId":"b0a643af-af8b-4b8f-9ee6-62aa9791ad8d"}	SENT	0	\N	2026-12-20 11:32:19.475446+00	2026-12-20 11:32:20.57173+00
c5a10951-0d5a-4e7c-883d-f183cdde8fd2	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"PAYMENT_VERIFIED","title":"تم اعتماد دفعتك","body":"تم اعتماد الدفع للطلب fbc03d4b-17be-41b5-9761-e29da3e6fed0","referenceType":"PARENT_ORDER","referenceId":"fbc03d4b-17be-41b5-9761-e29da3e6fed0"}	SENT	0	\N	2026-12-20 11:32:19.39243+00	2026-12-20 11:32:20.570269+00
4e30cc2c-d36d-4902-a789-0243227906b1	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"جارٍ تجهيز طلبك","body":"بدأ البائع تجهيز الشحنة","referenceType":"SELLER_ORDER","referenceId":"b0a643af-af8b-4b8f-9ee6-62aa9791ad8d"}	SENT	0	\N	2026-12-20 11:32:19.412479+00	2026-12-20 11:32:20.570733+00
80f79ae4-3bf8-464c-8a51-4e9d3c6803c4	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك جاهز للتسليم","body":"يمكن الآن بدء التسليم","referenceType":"SELLER_ORDER","referenceId":"b0a643af-af8b-4b8f-9ee6-62aa9791ad8d"}	SENT	0	\N	2026-12-20 11:32:19.429709+00	2026-12-20 11:32:20.570974+00
3e1d6e43-6e20-4c8f-b9e8-621f50d0d3f4	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك في الطريق","body":"بدأ تسليم طلبك","referenceType":"SELLER_ORDER","referenceId":"b0a643af-af8b-4b8f-9ee6-62aa9791ad8d"}	SENT	0	\N	2026-12-20 11:32:19.44929+00	2026-12-20 11:32:20.571226+00
94c72b54-a0a4-4eea-908b-a6bd257874f2	USER	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	SELLER_ORDER_CREATED	{"recipientUserId":"f19fdfec-b0a3-4f5e-b211-01c2d368ae7e","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم f1d2625e-3fab-4453-8ddb-bc5cfff5511d","referenceType":"PARENT_ORDER","referenceId":"2799ecb6-2a3a-452c-b0d3-101c3ff8c671"}	SENT	0	\N	2026-12-20 11:32:29.086177+00	2026-12-20 11:32:30.601227+00
49eaa05b-123e-4fcc-bacd-699e6477f2fb	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم 2799ecb6-2a3a-452c-b0d3-101c3ff8c671 قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"2799ecb6-2a3a-452c-b0d3-101c3ff8c671"}	SENT	0	\N	2026-12-20 11:32:29.086933+00	2026-12-20 11:32:30.602036+00
7e4f7fc4-1716-4a3f-a413-67144c46deb8	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"PAYMENT_PENDING_VERIFICATION","title":"إيصال دفع بانتظار المراجعة","body":"قدم المشتري إيصال دفع للطلب 2799ecb6-2a3a-452c-b0d3-101c3ff8c671","referenceType":"PAYMENT","referenceId":"65161df2-f3f7-4a76-9691-668b99e2903b"}	SENT	0	\N	2026-12-20 11:32:29.144503+00	2026-12-20 11:32:30.611283+00
2c34bd24-f731-4dd3-adb3-75d8f5a9d360	USER	699a698b-b347-42cf-93c5-d63ddd7d1256	SELLER_ORDER_CREATED	{"recipientUserId":"699a698b-b347-42cf-93c5-d63ddd7d1256","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم 3abcf03f-daaf-47ec-895c-b38f188501e7","referenceType":"PARENT_ORDER","referenceId":"31206385-bd53-444e-a07f-72c4354cc819"}	SENT	0	\N	2026-12-20 11:35:54.636627+00	2026-12-20 11:35:55.929702+00
316917ae-2ac6-4582-8702-d697e131132c	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم 31206385-bd53-444e-a07f-72c4354cc819 قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"31206385-bd53-444e-a07f-72c4354cc819"}	SENT	0	\N	2026-12-20 11:35:54.637355+00	2026-12-20 11:35:55.930046+00
55adfc25-020d-4402-b436-880968b7d882	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"تم قبول جزء من طلبك","body":"قبل البائع طلبك، بانتظار الدفع","referenceType":"SELLER_ORDER","referenceId":"3abcf03f-daaf-47ec-895c-b38f188501e7"}	SENT	0	\N	2026-12-20 11:35:54.688927+00	2026-12-20 11:35:55.930545+00
3f2f10fe-097e-45af-b212-737e98aff10d	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"PAYMENT_VERIFIED","title":"تم اعتماد دفعتك","body":"تم اعتماد الدفع للطلب 31206385-bd53-444e-a07f-72c4354cc819","referenceType":"PARENT_ORDER","referenceId":"31206385-bd53-444e-a07f-72c4354cc819"}	SENT	0	\N	2026-12-20 11:35:54.779543+00	2026-12-20 11:35:55.930745+00
184f3664-51af-4b2d-89ad-62be0ffabb8c	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك جاهز للتسليم","body":"يمكن الآن بدء التسليم","referenceType":"SELLER_ORDER","referenceId":"3abcf03f-daaf-47ec-895c-b38f188501e7"}	SENT	0	\N	2026-12-20 11:35:54.806874+00	2026-12-20 11:35:55.931112+00
d3753176-4e81-4819-8537-ed9430be9b89	USER	699a698b-b347-42cf-93c5-d63ddd7d1256	ORDER_EVENT	{"recipientUserId":"699a698b-b347-42cf-93c5-d63ddd7d1256","type":"ORDER_EVENT","title":"نزاع على طلب","body":"فتح المشتري نزاعاً: نزاع اختباري بصري: جودة المحصول","referenceType":"SELLER_ORDER","referenceId":"3abcf03f-daaf-47ec-895c-b38f188501e7"}	SENT	0	\N	2026-12-20 11:35:54.838458+00	2026-12-20 11:35:55.931472+00
f28b7b87-1ac4-4581-aab8-144441235a66	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"تم حل النزاع","body":"قرار الإدارة: COMPLETED","referenceType":"SELLER_ORDER","referenceId":"3abcf03f-daaf-47ec-895c-b38f188501e7"}	SENT	0	\N	2026-12-20 11:36:04.70425+00	2026-12-20 11:36:05.958949+00
8eabdfec-db7b-4ab1-8fa8-434e9ff8bafb	USER	699a698b-b347-42cf-93c5-d63ddd7d1256	ORDER_EVENT	{"recipientUserId":"699a698b-b347-42cf-93c5-d63ddd7d1256","type":"ORDER_EVENT","title":"تم حل النزاع","body":"قرار الإدارة: COMPLETED","referenceType":"SELLER_ORDER","referenceId":"3abcf03f-daaf-47ec-895c-b38f188501e7"}	SENT	0	\N	2026-12-20 11:36:04.705265+00	2026-12-20 11:36:05.959419+00
5dd48b8f-cb40-48bb-b49e-ec0add6d1535	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	SELLER_ORDER_CREATED	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"SELLER_ORDER_CREATED","title":"طلب جديد","body":"لديك طلب جديد رقم 75726f40-e44e-41b3-95b9-16f575b01710","referenceType":"PARENT_ORDER","referenceId":"31af7b79-e555-405d-807d-9174b5091912"}	SENT	0	\N	2026-12-20 11:36:06.490176+00	2026-12-20 11:36:10.970806+00
767d13d5-fa7a-4618-a71c-92cc8de2cc4c	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_CREATED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_CREATED","title":"تم استلام طلبك","body":"طلبك رقم 31af7b79-e555-405d-807d-9174b5091912 قيد المراجعة من البائعين","referenceType":"PARENT_ORDER","referenceId":"31af7b79-e555-405d-807d-9174b5091912"}	SENT	0	\N	2026-12-20 11:36:06.490776+00	2026-12-20 11:36:10.971333+00
a5e8cc6e-8471-497e-b900-6f8065180b46	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"تم قبول جزء من طلبك","body":"قبل البائع طلبك، بانتظار الدفع","referenceType":"SELLER_ORDER","referenceId":"75726f40-e44e-41b3-95b9-16f575b01710"}	SENT	0	\N	2026-12-20 11:37:15.30174+00	2026-12-20 11:37:16.055864+00
2a56b50c-4a2b-45d7-851a-35c7f2e6cad3	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAYMENT_VERIFIED	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"PAYMENT_VERIFIED","title":"تم اعتماد دفعتك","body":"تم اعتماد الدفع للطلب 31af7b79-e555-405d-807d-9174b5091912","referenceType":"PARENT_ORDER","referenceId":"31af7b79-e555-405d-807d-9174b5091912"}	SENT	0	\N	2026-12-20 11:37:16.050707+00	2026-12-20 11:37:21.061048+00
cc6d8702-f4ae-44c1-a705-4af5805c985d	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"PAYMENT_PENDING_VERIFICATION","title":"إيصال دفع بانتظار المراجعة","body":"قدم المشتري إيصال دفع للطلب 31206385-bd53-444e-a07f-72c4354cc819","referenceType":"PAYMENT","referenceId":"dd42948a-3278-438d-8126-6bd17f99bcb4"}	SENT	0	\N	2026-12-20 11:35:54.672543+00	2026-12-20 11:35:55.930343+00
a6088097-53f7-4731-b029-7cbc00b23572	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"جارٍ تجهيز طلبك","body":"بدأ البائع تجهيز الشحنة","referenceType":"SELLER_ORDER","referenceId":"3abcf03f-daaf-47ec-895c-b38f188501e7"}	SENT	0	\N	2026-12-20 11:35:54.793785+00	2026-12-20 11:35:55.930928+00
7a72cdaa-e1e7-4b9a-9b16-34a357bc634a	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك في الطريق","body":"بدأ تسليم طلبك","referenceType":"SELLER_ORDER","referenceId":"3abcf03f-daaf-47ec-895c-b38f188501e7"}	SENT	0	\N	2026-12-20 11:35:54.822922+00	2026-12-20 11:35:55.931294+00
6a23f492-fe61-433f-95b9-9fb258f518d8	USER	51462bfc-3f15-4c73-a8e0-a81900b923ac	PAYMENT_PENDING_VERIFICATION	{"recipientUserId":"51462bfc-3f15-4c73-a8e0-a81900b923ac","type":"PAYMENT_PENDING_VERIFICATION","title":"إيصال دفع بانتظار المراجعة","body":"قدم المشتري إيصال دفع للطلب 31af7b79-e555-405d-807d-9174b5091912","referenceType":"PAYMENT","referenceId":"eb5f7eb4-7d1d-4ee2-b5c0-8918c7148abe"}	SENT	0	\N	2026-12-20 11:36:06.530096+00	2026-12-20 11:36:10.972148+00
39040171-fbfb-4747-b708-3824ee984bc9	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"جارٍ تجهيز طلبك","body":"بدأ البائع تجهيز الشحنة","referenceType":"SELLER_ORDER","referenceId":"75726f40-e44e-41b3-95b9-16f575b01710"}	SENT	0	\N	2026-12-20 11:37:18.376223+00	2026-12-20 11:37:21.062003+00
54916226-0e58-482a-b933-165dfb5e74bf	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك جاهز للتسليم","body":"يمكن الآن بدء التسليم","referenceType":"SELLER_ORDER","referenceId":"75726f40-e44e-41b3-95b9-16f575b01710"}	SENT	0	\N	2026-12-20 11:37:20.83158+00	2026-12-20 11:37:21.062763+00
eb08a38b-841e-46e5-8f38-e3042dbe9031	USER	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	ORDER_EVENT	{"recipientUserId":"68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf","type":"ORDER_EVENT","title":"طلبك في الطريق","body":"بدأ تسليم طلبك","referenceType":"SELLER_ORDER","referenceId":"75726f40-e44e-41b3-95b9-16f575b01710"}	SENT	0	\N	2026-12-20 11:37:23.292155+00	2026-12-20 11:37:26.072221+00
6bb40dd1-94c9-4d05-be79-ea3ad7a90907	USER	f056f2c6-1f2d-4a04-82dc-622fae50f009	ORDER_EVENT	{"recipientUserId":"f056f2c6-1f2d-4a04-82dc-622fae50f009","type":"ORDER_EVENT","title":"اكتمل طلب","body":"أكد المشتري استلام الطلب","referenceType":"SELLER_ORDER","referenceId":"75726f40-e44e-41b3-95b9-16f575b01710"}	SENT	0	\N	2026-12-20 11:37:23.980847+00	2026-12-20 11:37:26.073352+00
\.


--
-- Data for Name: parent_orders; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.parent_orders (id, buyer_id, status, partially_fulfilled, total_minor, commission_total_minor, shipping_total_minor, payment_method, buyer_name, buyer_phone, delivery_city, delivery_address, notes, idempotency_key, created_at, updated_at, completed_at) FROM stdin;
ecb1268e-a382-4d18-ba05-a9fffe63e45c	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	COMPLETED	f	90000	4500	0	BANK_TRANSFER	Smoke Buyer	+249900000000	Dongola	Nile Street 12	smoke	78e288cc-da3e-48bb-b010-28028fe74f7b	2026-12-20 11:04:13.092513+00	2026-12-20 11:04:13.742579+00	2026-12-20 11:04:13.738583+00
24f26b37-43f3-445f-9a45-233efb110eb2	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	COMPLETED	f	90000	4500	0	BANK_TRANSFER	Smoke Buyer	+249900000000	Dongola	Nile Street 12	smoke	141c8ef3-ae67-4673-95eb-fb4e06a16d82	2026-12-20 10:16:01.257728+00	2026-12-20 10:16:01.874884+00	2026-12-20 10:16:01.867333+00
fbc03d4b-17be-41b5-9761-e29da3e6fed0	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	DISPUTED	f	5000	250	0	BANK_TRANSFER	مشتري بصري	+249900000000	دنقلا	عنوان بصري	\N	5dfcf9d2-adf8-43e4-ac3e-8d792f7e5f37	2026-12-20 11:32:19.237507+00	2026-12-20 11:32:19.477541+00	\N
2799ecb6-2a3a-452c-b0d3-101c3ff8c671	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PENDING	f	5000	250	0	BANK_TRANSFER	مشتري بصري	+249900000000	دنقلا	عنوان اختبار بصري	\N	47ea1565-b7e4-4992-87ec-767feb907707	2026-12-20 11:32:29.084841+00	2026-12-20 11:32:29.084841+00	\N
d6e74712-dead-4b47-937b-4bf2a09e8487	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	AWAITING_PAYMENT	f	45000	2250	0	BANK_TRANSFER	مشتري بصري	+249900000000	دنقلا	عنوان اختبار بصري	\N	6bc82d45-106c-4693-87fb-a603e8bb73bd	2026-12-20 11:25:14.175472+00	2026-12-20 11:33:37.887236+00	\N
6c5c483d-3f84-422f-a426-1705bed01e58	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	COMPLETED	f	90000	4500	0	BANK_TRANSFER	Smoke Buyer	+249900000000	Dongola	Nile Street 12	smoke	91855a98-612c-492a-a629-4ffb14180c39	2026-12-20 10:39:55.491846+00	2026-12-20 10:39:56.628718+00	2026-12-20 10:39:56.625178+00
1ac6b71e-a8fa-43ce-a8c2-c095806e3d83	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	CANCELLED	f	900000	45000	0	BANK_TRANSFER	Buyer One	+249900000000	Dongola	Test Street 1	\N	1815844c-914f-417c-855d-d8ff44e7d82d	2026-12-20 10:40:42.280636+00	2026-12-20 10:41:25.648359+00	\N
87c9ab2a-b63a-42cc-ae1a-67380cbdb4db	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	CANCELLED	f	900000	45000	0	BANK_TRANSFER	Buyer One	+249900000000	Dongola	Test Street 1	\N	e7475152-b920-42f3-872e-9928a545267f	2026-12-20 10:42:13.856046+00	2026-12-20 10:42:13.989306+00	\N
d0349a17-3c9a-4cb6-94d0-f25658e4e962	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	COMPLETED	f	90000	4500	0	BANK_TRANSFER	مشتري تجريبي	+249900000000	دنقلا	شارع النيل، مبنى 12		e39245f8-f305-4b7c-b496-c74d0e94cc60	2026-12-20 11:20:21.348814+00	2026-12-20 11:20:38.214904+00	2026-12-20 11:20:38.210461+00
c5d52953-e384-485d-961c-4460d1d4fda9	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PENDING	f	45000	2250	0	BANK_TRANSFER	مشتري بصري	+249900000000	دنقلا	عنوان اختبار بصري	\N	399fc9ce-7362-4cf5-9548-a47a5d2440dc	2026-12-20 11:23:35.15756+00	2026-12-20 11:23:35.15756+00	\N
295fd15e-d8be-41e7-9179-17c3a8ef6b01	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	COMPLETED	f	90000	4500	0	BANK_TRANSFER	Smoke Buyer	+249900000000	Dongola	Nile Street 12	smoke	4f32ba84-8373-4b91-9ab0-0e928daf68f0	2026-12-20 10:49:45.570444+00	2026-12-20 10:49:46.31202+00	2026-12-20 10:49:46.308414+00
e8901088-784b-428d-b0d6-4bc7db5fac2e	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	CANCELLED	f	900000	45000	0	BANK_TRANSFER	مشتري تجريبي		دنقلا	شارع النيل، مبنى 12		91ccdc60-7e8f-492b-9a4c-5431560d67fe	2026-12-20 10:54:28.315042+00	2026-12-20 10:57:08.909222+00	\N
ade1eebe-5b6c-42fe-a346-11be137917be	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	CANCELLED	f	900000	45000	0	BANK_TRANSFER	مشتري تجريبي		دنقلا	شارع النيل، مبنى 12		2affeba9-bf08-4cfe-8fec-375bbc57697c	2026-12-20 10:58:25.17712+00	2026-12-20 10:58:25.289907+00	\N
31af7b79-e555-405d-807d-9174b5091912	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	COMPLETED	f	45000	2250	0	BANK_TRANSFER	مشتري بصري	+249900000000	دنقلا	عنوان اختبار بصري	\N	60388e7f-4d32-49c2-9df3-65664db5001a	2026-12-20 11:36:06.489404+00	2026-12-20 11:37:23.982115+00	2026-12-20 11:37:23.980358+00
57fc271a-0000-4215-af7d-df38fa52bfe8	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAID	f	45000	2250	0	BANK_TRANSFER	مشتري بصري	+249900000000	دنقلا	عنوان اختبار بصري	\N	a78da1b3-52ea-4127-9cbb-ddd452f6f03c	2026-12-20 11:27:44.295615+00	2026-12-20 11:28:54.410578+00	\N
ab102540-6886-4f3e-94f0-89c5ad45e5aa	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	PAID	f	45000	2250	0	BANK_TRANSFER	مشتري بصري	+249900000000	دنقلا	عنوان اختبار بصري	\N	5c9c7520-d38b-4b74-954d-dd192875f194	2026-12-20 11:29:41.416524+00	2026-12-20 11:30:51.908887+00	\N
31206385-bd53-444e-a07f-72c4354cc819	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	COMPLETED	f	5000	250	0	BANK_TRANSFER	مشتري بصري	+249900000000	دنقلا	عنوان بصري	\N	bc1ea52d-3a8e-42fa-a197-6c5cf1a2b7e5	2026-12-20 11:35:54.635803+00	2026-12-20 11:36:04.706985+00	2026-12-20 11:36:04.703171+00
\.


--
-- Data for Name: payments; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.payments (id, parent_order_id, attempt_no, status, method, amount_minor, external_reference, receipt_url, receipt_notes, submitted_by, submitted_at, verified_by, verified_at, rejection_reason, created_at, updated_at, version) FROM stdin;
33961419-11fd-40fd-a6c4-cf4016e889b5	24f26b37-43f3-445f-9a45-233efb110eb2	1	VERIFIED	BANK_TRANSFER	90000	SMOKE-8f368366	local:receipts/302b82ed-c77f-468f-b665-afa4ca941b7e-smoke-receipt.png	smoke test	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	2026-12-20 10:16:01.54008+00	51462bfc-3f15-4c73-a8e0-a81900b923ac	2026-12-20 10:16:01.705575+00	\N	2026-12-20 10:16:01.274093+00	2026-12-20 10:16:01.707296+00	2
e97f78f6-c805-4cb9-82ee-bb72a2fc89c4	6c5c483d-3f84-422f-a426-1705bed01e58	1	VERIFIED	BANK_TRANSFER	90000	SMOKE-ac509710	s3:receipts/receipts/3de34e8c-bcc1-4823-8352-2c09e3bb48f8-smoke-receipt.png	smoke test	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	2026-12-20 10:39:56.395223+00	51462bfc-3f15-4c73-a8e0-a81900b923ac	2026-12-20 10:39:56.500437+00	\N	2026-12-20 10:39:55.5118+00	2026-12-20 10:39:56.502029+00	2
df29e477-20b7-46c3-a799-af16e457742e	1ac6b71e-a8fa-43ce-a8c2-c095806e3d83	1	EXPIRED	BANK_TRANSFER	900000	\N	\N	\N	\N	\N	\N	\N	\N	2026-12-20 10:40:42.2824+00	2026-12-20 10:41:25.64871+00	1
715f6596-4ae0-46a0-bd46-8c55432fbc8b	87c9ab2a-b63a-42cc-ae1a-67380cbdb4db	1	EXPIRED	BANK_TRANSFER	900000	\N	\N	\N	\N	\N	\N	\N	\N	2026-12-20 10:42:13.860342+00	2026-12-20 10:42:13.990707+00	1
64016009-f976-4aa2-8414-a8e8ab8689bd	295fd15e-d8be-41e7-9179-17c3a8ef6b01	1	VERIFIED	BANK_TRANSFER	90000	SMOKE-abe67975	s3:receipts/receipts/670f92ae-c03d-44e2-bcb6-afaca7003d06-smoke-receipt.png	smoke test	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	2026-12-20 10:49:46.08379+00	51462bfc-3f15-4c73-a8e0-a81900b923ac	2026-12-20 10:49:46.19142+00	\N	2026-12-20 10:49:45.588224+00	2026-12-20 10:49:46.193145+00	2
3a418ae4-e440-4395-80f3-9fc3bca94cab	e8901088-784b-428d-b0d6-4bc7db5fac2e	1	EXPIRED	BANK_TRANSFER	900000	\N	\N	\N	\N	\N	\N	\N	\N	2026-12-20 10:54:28.318097+00	2026-12-20 10:57:08.909537+00	1
f489917c-6747-4e9b-badc-5e9b9cd6c5b1	ade1eebe-5b6c-42fe-a346-11be137917be	1	EXPIRED	BANK_TRANSFER	900000	\N	\N	\N	\N	\N	\N	\N	\N	2026-12-20 10:58:25.179554+00	2026-12-20 10:58:25.29027+00	1
fc2575a9-7c2c-408b-aae8-73c2cdf2381d	ecb1268e-a382-4d18-ba05-a9fffe63e45c	1	VERIFIED	BANK_TRANSFER	90000	SMOKE-23e600f1	s3:receipts/receipts/80439570-bf4c-4332-8609-d9f760e291c0-smoke-receipt.png	smoke test	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	2026-12-20 11:04:13.531205+00	51462bfc-3f15-4c73-a8e0-a81900b923ac	2026-12-20 11:04:13.644044+00	\N	2026-12-20 11:04:13.0953+00	2026-12-20 11:04:13.64562+00	2
176950c8-e737-465a-9e5b-b5dd8904722a	d0349a17-3c9a-4cb6-94d0-f25658e4e962	1	VERIFIED	BANK_TRANSFER	90000	BANK-VISUAL-1797765627359	s3:receipts/receipts/58b7c9ea-dcd0-4062-a132-52edb7350d1c-receipt.png	\N	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	2026-12-20 11:20:34.449491+00	51462bfc-3f15-4c73-a8e0-a81900b923ac	2026-12-20 11:20:35.199254+00	\N	2026-12-20 11:20:21.386775+00	2026-12-20 11:20:35.213236+00	2
92e25207-4d84-42c0-b7bc-2b3ea43888be	c5d52953-e384-485d-961c-4460d1d4fda9	1	PENDING_VERIFICATION	BANK_TRANSFER	45000	SELLER-VIS-1797765815201	s3:receipts/receipts/e1daa5d2-865c-4818-b427-03997e1b088d-receipt.png	\N	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	2026-12-20 11:23:35.243365+00	\N	\N	\N	2026-12-20 11:23:35.16087+00	2026-12-20 11:23:35.257345+00	1
82ce944f-ec25-4198-9e5d-bc9d69e52a18	d6e74712-dead-4b47-937b-4bf2a09e8487	1	PENDING_VERIFICATION	BANK_TRANSFER	45000	SELLER-VIS-1797765914204	s3:receipts/receipts/26f1d29c-9992-4e7f-8e58-74a1c20d04c1-receipt.png	\N	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	2026-12-20 11:25:14.247813+00	\N	\N	\N	2026-12-20 11:25:14.178472+00	2026-12-20 11:25:14.258903+00	1
51d445ca-2fb5-4772-b6b6-3a1c32a615da	57fc271a-0000-4215-af7d-df38fa52bfe8	1	VERIFIED	BANK_TRANSFER	45000	SELLER-VIS-1797766064309	s3:receipts/receipts/0362161e-f312-4b8f-9140-a1094737372e-receipt.png	\N	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	2026-12-20 11:27:44.351002+00	51462bfc-3f15-4c73-a8e0-a81900b923ac	2026-12-20 11:28:54.402959+00	\N	2026-12-20 11:27:44.298589+00	2026-12-20 11:28:54.404473+00	2
8cd91cac-231b-49b0-a8da-a9feffabd093	ab102540-6886-4f3e-94f0-89c5ad45e5aa	1	VERIFIED	BANK_TRANSFER	45000	SELLER-VIS-1797766181441	s3:receipts/receipts/63c7ba68-0348-4fc3-b77b-71386be4600c-receipt.png	\N	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	2026-12-20 11:29:41.469559+00	51462bfc-3f15-4c73-a8e0-a81900b923ac	2026-12-20 11:30:51.900671+00	\N	2026-12-20 11:29:41.420308+00	2026-12-20 11:30:51.901515+00	2
1b2e736e-70f2-42bb-9d5a-5e6af1425335	fbc03d4b-17be-41b5-9761-e29da3e6fed0	1	VERIFIED	BANK_TRANSFER	5000	OPS-VIS-1797766317056	s3:receipts/receipts/22c61c27-f101-4d8f-860f-1c36b76a4aea-receipt.png	\N	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	2026-12-20 11:32:19.272553+00	51462bfc-3f15-4c73-a8e0-a81900b923ac	2026-12-20 11:32:19.389172+00	\N	2026-12-20 11:32:19.238821+00	2026-12-20 11:32:19.390017+00	2
65161df2-f3f7-4a76-9691-668b99e2903b	2799ecb6-2a3a-452c-b0d3-101c3ff8c671	1	PENDING_VERIFICATION	BANK_TRANSFER	5000	SELLER-VIS-1797766349103	s3:receipts/receipts/406be5e7-9047-49fd-9244-a79c1d9c1575-receipt.png	\N	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	2026-12-20 11:32:29.136604+00	\N	\N	\N	2026-12-20 11:32:29.086638+00	2026-12-20 11:32:29.145883+00	1
dd42948a-3278-438d-8126-6bd17f99bcb4	31206385-bd53-444e-a07f-72c4354cc819	1	VERIFIED	BANK_TRANSFER	5000	OPS-VIS-1797766532584	s3:receipts/receipts/9a149e5b-ee68-4731-94ff-115039e312d8-receipt.png	\N	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	2026-12-20 11:35:54.669147+00	51462bfc-3f15-4c73-a8e0-a81900b923ac	2026-12-20 11:35:54.77734+00	\N	2026-12-20 11:35:54.637095+00	2026-12-20 11:35:54.777875+00	2
eb5f7eb4-7d1d-4ee2-b5c0-8918c7148abe	31af7b79-e555-405d-807d-9174b5091912	1	VERIFIED	BANK_TRANSFER	45000	SELLER-VIS-1797766566507	s3:receipts/receipts/e302ffd9-fcbc-4469-9815-a6795b2654f3-receipt.png	\N	68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	2026-12-20 11:36:06.526168+00	51462bfc-3f15-4c73-a8e0-a81900b923ac	2026-12-20 11:37:16.048781+00	\N	2026-12-20 11:36:06.490595+00	2026-12-20 11:37:16.049242+00	2
\.


--
-- Data for Name: platform_settings; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.platform_settings (setting_key, setting_value, updated_at) FROM stdin;
commission_bps	500	2026-12-20 10:08:29.320346+00
reservation_ttl_minutes	60	2026-12-20 10:08:29.320346+00
payment_verification_grace_hours	48	2026-12-20 10:08:29.320346+00
dispute_window_days	7	2026-12-20 10:08:29.320346+00
settlement_min_minor	0	2026-12-20 10:08:29.320346+00
currency_code	SDG	2026-12-20 10:08:29.320346+00
\.


--
-- Data for Name: products; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.products (id, store_id, seller_id, category_id, name, description, unit, price_minor, image_url, status, moderation_reason, reviewed_by, reviewed_at, created_at, updated_at, version) FROM stdin;
2ade8cb0-a2fd-4216-92d4-55ffa18c89d3	18b5cd4b-3c54-4b12-913c-53fad255aa25	2a901935-aa94-4843-90a5-23bec7371198	5eaf5fa9-c569-47ad-a8c9-f9745525793b	قمح بلدي	قمح بلدي من دنقلا — جودة مزرعة مباشرة.	KG	85000	\N	PUBLISHED	\N	\N	\N	2026-12-20 10:08:33.817623+00	2026-12-20 10:08:33.817623+00	0
cb2ac9d3-991a-4143-abbe-c68b8985f0d5	18b5cd4b-3c54-4b12-913c-53fad255aa25	2a901935-aa94-4843-90a5-23bec7371198	dac370e2-2e15-408e-ba73-b25c820bb7e6	تمر سكري	تمر سكري من دنقلا — جودة مزرعة مباشرة.	KG	240000	\N	PUBLISHED	\N	\N	\N	2026-12-20 10:08:33.82278+00	2026-12-20 10:08:33.82278+00	0
52f425d8-19a5-4f5c-b865-0dc52d5c9e4e	18b5cd4b-3c54-4b12-913c-53fad255aa25	2a901935-aa94-4843-90a5-23bec7371198	b91e010a-d231-4282-9008-0a0d0216e0f9	بصل أحمر	بصل أحمر من دنقلا — جودة مزرعة مباشرة.	KG	45000	\N	PUBLISHED	\N	\N	\N	2026-12-20 10:08:33.82278+00	2026-12-20 10:08:33.82278+00	0
7c53439c-9973-4047-8e92-af66c827f6af	18b5cd4b-3c54-4b12-913c-53fad255aa25	2a901935-aa94-4843-90a5-23bec7371198	b362eba8-d50e-47eb-ac2e-f05b5a6959c1	عسل طبيعي - كمية أخيرة	عسل طبيعي - كمية أخيرة من دنقلا — جودة مزرعة مباشرة.	PIECE	900000	\N	PUBLISHED	\N	\N	\N	2026-12-20 10:08:33.823784+00	2026-12-20 10:08:33.823784+00	0
dbec86b1-cf27-42d0-b63d-b13e5de1a1f7	18b5cd4b-3c54-4b12-913c-53fad255aa25	2a901935-aa94-4843-90a5-23bec7371198	5eaf5fa9-c569-47ad-a8c9-f9745525793b	منتج بصري 1797765913809 محدث	منتج أُنشئ أثناء الاختبار البصري	KG	17500	\N	DRAFT	\N	\N	\N	2026-12-20 11:25:57.174369+00	2026-12-20 11:26:10.487728+00	1
f31992c8-b256-43a3-893f-3feb2186b9db	18b5cd4b-3c54-4b12-913c-53fad255aa25	2a901935-aa94-4843-90a5-23bec7371198	5eaf5fa9-c569-47ad-a8c9-f9745525793b	منتج بصري 1797766064007 محدث	منتج أُنشئ أثناء الاختبار البصري	KG	17500	\N	DRAFT	\N	\N	\N	2026-12-20 11:28:23.637474+00	2026-12-20 11:28:37.159393+00	1
c3009c14-52aa-4d66-be23-2c41c10276ce	18b5cd4b-3c54-4b12-913c-53fad255aa25	2a901935-aa94-4843-90a5-23bec7371198	5eaf5fa9-c569-47ad-a8c9-f9745525793b	منتج بصري 1797766180996 محدث	منتج أُنشئ أثناء الاختبار البصري	KG	17500	\N	DRAFT	\N	\N	\N	2026-12-20 11:30:20.68686+00	2026-12-20 11:30:34.30062+00	1
0be33c98-9d80-45fc-8d89-a42f695b67a6	5d8d7ff5-ba31-4070-b302-188dba7b4511	2b05093e-7a0f-4305-b77f-f4f97ac51c9c	5eaf5fa9-c569-47ad-a8c9-f9745525793b	محصول بصري 1797766317056	منتج بصري للمراجعة	KG	5000	\N	PUBLISHED	\N	05dc1579-e829-4eda-b5ab-e5867b3c62a7	2026-12-20 11:32:18.465172+00	2026-12-20 11:32:14.136623+00	2026-12-20 11:32:18.469449+00	2
8f6f75ba-ffe2-4325-8c8b-ada4fc0d5272	18b5cd4b-3c54-4b12-913c-53fad255aa25	2a901935-aa94-4843-90a5-23bec7371198	5eaf5fa9-c569-47ad-a8c9-f9745525793b	منتج بصري 1797766348804 محدث	منتج أُنشئ أثناء الاختبار البصري	KG	17500	\N	DRAFT	\N	\N	\N	2026-12-20 11:33:07.880074+00	2026-12-20 11:33:21.42509+00	1
02437309-f05e-4927-ada3-c700e1874727	efbfe825-58e3-4bce-b003-d73d4b09fbcd	bc1125fb-5397-4c3a-8be8-51f496d2aabb	5eaf5fa9-c569-47ad-a8c9-f9745525793b	محصول بصري 1797766532584	منتج بصري للمراجعة	KG	5000	\N	PUBLISHED	\N	05dc1579-e829-4eda-b5ab-e5867b3c62a7	2026-12-20 11:35:53.845394+00	2026-12-20 11:35:49.5241+00	2026-12-20 11:35:53.847787+00	2
2f81823c-2ad7-45cc-afa8-1a16c12c159a	18b5cd4b-3c54-4b12-913c-53fad255aa25	2a901935-aa94-4843-90a5-23bec7371198	5eaf5fa9-c569-47ad-a8c9-f9745525793b	منتج بصري 1797766566257 محدث	منتج أُنشئ أثناء الاختبار البصري	KG	17500	\N	DRAFT	\N	\N	\N	2026-12-20 11:36:45.263859+00	2026-12-20 11:36:58.9123+00	1
\.


--
-- Data for Name: reviews; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.reviews (id, product_id, buyer_id, seller_order_id, rating, comment, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: seller_orders; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.seller_orders (id, parent_order_id, seller_id, store_id, status, subtotal_minor, commission_minor, commission_rate_bps, shipping_minor, rejection_reason, dispute_reason, accepted_at, completed_at, created_at, updated_at) FROM stdin;
e8eb5bae-4a90-4243-886d-c49a4558fd61	24f26b37-43f3-445f-9a45-233efb110eb2	2a901935-aa94-4843-90a5-23bec7371198	18b5cd4b-3c54-4b12-913c-53fad255aa25	COMPLETED	90000	4500	500	0	\N	\N	2026-12-20 10:16:01.418773+00	2026-12-20 10:16:01.860169+00	2026-12-20 10:16:01.261031+00	2026-12-20 10:16:01.861316+00
3abcf03f-daaf-47ec-895c-b38f188501e7	31206385-bd53-444e-a07f-72c4354cc819	bc1125fb-5397-4c3a-8be8-51f496d2aabb	efbfe825-58e3-4bce-b003-d73d4b09fbcd	COMPLETED	5000	250	500	0	\N	نزاع اختباري بصري: جودة المحصول	2026-12-20 11:35:54.684107+00	2026-12-20 11:36:04.699344+00	2026-12-20 11:35:54.636062+00	2026-12-20 11:36:04.700753+00
b48cf7a2-c72c-4cd6-9bcb-001d24e33940	6c5c483d-3f84-422f-a426-1705bed01e58	2a901935-aa94-4843-90a5-23bec7371198	18b5cd4b-3c54-4b12-913c-53fad255aa25	COMPLETED	90000	4500	500	0	\N	\N	2026-12-20 10:39:55.659037+00	2026-12-20 10:39:56.622214+00	2026-12-20 10:39:55.495465+00	2026-12-20 10:39:56.623041+00
c1d09b8e-ff95-4d09-8f16-cd1a71b194db	1ac6b71e-a8fa-43ce-a8c2-c095806e3d83	2a901935-aa94-4843-90a5-23bec7371198	18b5cd4b-3c54-4b12-913c-53fad255aa25	CANCELLED	900000	45000	500	0	\N	\N	\N	\N	2026-12-20 10:40:42.280937+00	2026-12-20 10:41:25.648489+00
788a6302-0978-4065-9cf0-6e840d251ec4	87c9ab2a-b63a-42cc-ae1a-67380cbdb4db	2a901935-aa94-4843-90a5-23bec7371198	18b5cd4b-3c54-4b12-913c-53fad255aa25	CANCELLED	900000	45000	500	0	\N	\N	\N	\N	2026-12-20 10:42:13.85639+00	2026-12-20 10:42:13.990376+00
75726f40-e44e-41b3-95b9-16f575b01710	31af7b79-e555-405d-807d-9174b5091912	2a901935-aa94-4843-90a5-23bec7371198	18b5cd4b-3c54-4b12-913c-53fad255aa25	COMPLETED	45000	2250	500	0	\N	\N	2026-12-20 11:37:15.297214+00	2026-12-20 11:37:23.978745+00	2026-12-20 11:36:06.489634+00	2026-12-20 11:37:23.979154+00
03dca6eb-a75e-4962-9732-9fe8bfb9d786	295fd15e-d8be-41e7-9179-17c3a8ef6b01	2a901935-aa94-4843-90a5-23bec7371198	18b5cd4b-3c54-4b12-913c-53fad255aa25	COMPLETED	90000	4500	500	0	\N	\N	2026-12-20 10:49:45.72635+00	2026-12-20 10:49:46.305153+00	2026-12-20 10:49:45.573689+00	2026-12-20 10:49:46.306024+00
0804930f-e548-4b62-963d-c75e60fdfb76	e8901088-784b-428d-b0d6-4bc7db5fac2e	2a901935-aa94-4843-90a5-23bec7371198	18b5cd4b-3c54-4b12-913c-53fad255aa25	CANCELLED	900000	45000	500	0	\N	\N	\N	\N	2026-12-20 10:54:28.315551+00	2026-12-20 10:57:08.909354+00
fa9ab4f4-74d0-4483-996b-3768a8e08e7c	ade1eebe-5b6c-42fe-a346-11be137917be	2a901935-aa94-4843-90a5-23bec7371198	18b5cd4b-3c54-4b12-913c-53fad255aa25	CANCELLED	900000	45000	500	0	\N	\N	\N	\N	2026-12-20 10:58:25.177524+00	2026-12-20 10:58:25.290077+00
910845d5-48fb-4cd6-b3da-f42908c0fcf4	ecb1268e-a382-4d18-ba05-a9fffe63e45c	2a901935-aa94-4843-90a5-23bec7371198	18b5cd4b-3c54-4b12-913c-53fad255aa25	COMPLETED	90000	4500	500	0	\N	\N	2026-12-20 11:04:13.202654+00	2026-12-20 11:04:13.735916+00	2026-12-20 11:04:13.093097+00	2026-12-20 11:04:13.736552+00
980440a4-94ad-4e6a-b5b9-a860c6ef71fe	d0349a17-3c9a-4cb6-94d0-f25658e4e962	2a901935-aa94-4843-90a5-23bec7371198	18b5cd4b-3c54-4b12-913c-53fad255aa25	COMPLETED	90000	4500	500	0	\N	\N	2026-12-20 11:20:35.163491+00	2026-12-20 11:20:38.206395+00	2026-12-20 11:20:21.353626+00	2026-12-20 11:20:38.207243+00
df202554-9b51-4fac-8792-ca09dfbc574e	c5d52953-e384-485d-961c-4460d1d4fda9	2a901935-aa94-4843-90a5-23bec7371198	18b5cd4b-3c54-4b12-913c-53fad255aa25	PENDING	45000	2250	500	0	\N	\N	\N	\N	2026-12-20 11:23:35.15815+00	2026-12-20 11:23:35.15815+00
cb7f9af0-9c31-426f-bbd0-d76aad038546	57fc271a-0000-4215-af7d-df38fa52bfe8	2a901935-aa94-4843-90a5-23bec7371198	18b5cd4b-3c54-4b12-913c-53fad255aa25	PAID	45000	2250	500	0	\N	\N	2026-12-20 11:28:53.633263+00	\N	2026-12-20 11:27:44.295973+00	2026-12-20 11:28:54.404681+00
db0a1908-2fdf-4ee6-a05d-09a451176f24	ab102540-6886-4f3e-94f0-89c5ad45e5aa	2a901935-aa94-4843-90a5-23bec7371198	18b5cd4b-3c54-4b12-913c-53fad255aa25	PAID	45000	2250	500	0	\N	\N	2026-12-20 11:30:51.079237+00	\N	2026-12-20 11:29:41.416945+00	2026-12-20 11:30:51.90169+00
b0a643af-af8b-4b8f-9ee6-62aa9791ad8d	fbc03d4b-17be-41b5-9761-e29da3e6fed0	2b05093e-7a0f-4305-b77f-f4f97ac51c9c	5d8d7ff5-ba31-4070-b302-188dba7b4511	DISPUTED	5000	250	500	0	\N	نزاع اختباري بصري: جودة المحصول	2026-12-20 11:32:19.291244+00	\N	2026-12-20 11:32:19.237772+00	2026-12-20 11:32:19.47355+00
f1d2625e-3fab-4453-8ddb-bc5cfff5511d	2799ecb6-2a3a-452c-b0d3-101c3ff8c671	2b05093e-7a0f-4305-b77f-f4f97ac51c9c	5d8d7ff5-ba31-4070-b302-188dba7b4511	PENDING	5000	250	500	0	\N	\N	\N	\N	2026-12-20 11:32:29.085123+00	2026-12-20 11:32:29.085123+00
fe3b0467-eac4-4ad8-8d7f-2ac5ec3add28	d6e74712-dead-4b47-937b-4bf2a09e8487	2a901935-aa94-4843-90a5-23bec7371198	18b5cd4b-3c54-4b12-913c-53fad255aa25	AWAITING_PAYMENT	45000	2250	500	0	\N	\N	2026-12-20 11:33:37.880432+00	\N	2026-12-20 11:25:14.176173+00	2026-12-20 11:33:37.88358+00
\.


--
-- Data for Name: seller_profiles; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.seller_profiles (id, user_id, status, business_name, description, city, contact_phone, documents_note, rejection_reason, reviewed_by, reviewed_at, created_at, updated_at) FROM stdin;
2a901935-aa94-4843-90a5-23bec7371198	f056f2c6-1f2d-4a04-82dc-622fae50f009	APPROVED	مزرعة دنقلا النموذجية	مزرعة عائلية في الولاية الشمالية تنتج الحبوب والتمور والخضروات.	دنقلا	+249900000000	\N	\N	\N	\N	2026-12-20 10:08:33.809589+00	2026-12-20 10:08:33.809589+00
2b05093e-7a0f-4305-b77f-f4f97ac51c9c	f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	APPROVED	بائع بصري 1797766317056	بائع أُنشئ أثناء الاختبار البصري	دنقلا	+249900000001	\N	\N	05dc1579-e829-4eda-b5ab-e5867b3c62a7	2026-12-20 11:32:13.401667+00	2026-12-20 11:31:57.254199+00	2026-12-20 11:32:13.402184+00
bc1125fb-5397-4c3a-8be8-51f496d2aabb	699a698b-b347-42cf-93c5-d63ddd7d1256	APPROVED	بائع بصري 1797766532584	بائع أُنشئ أثناء الاختبار البصري	دنقلا	+249900000001	\N	\N	05dc1579-e829-4eda-b5ab-e5867b3c62a7	2026-12-20 11:35:48.83396+00	2026-12-20 11:35:32.701938+00	2026-12-20 11:35:48.834706+00
\.


--
-- Data for Name: settlements; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.settlements (id, seller_id, status, amount_minor, transfer_reference, transfer_method, notes, rejection_reason, requested_by, reviewed_by, reviewed_at, paid_at, created_at, updated_at) FROM stdin;
f73c40bc-6591-44e0-ad00-ce7d955bba32	2a901935-aa94-4843-90a5-23bec7371198	COMPLETED	85500	BANK-b97ddcf8	BANK_TRANSFER	smoke settlement	\N	f056f2c6-1f2d-4a04-82dc-622fae50f009	51462bfc-3f15-4c73-a8e0-a81900b923ac	2026-12-20 10:16:01.948129+00	2026-12-20 10:16:01.980392+00	2026-12-20 10:16:01.925019+00	2026-12-20 10:16:01.983657+00
34e16fc1-8093-43b8-bced-8b7f702d2f58	2a901935-aa94-4843-90a5-23bec7371198	COMPLETED	85500	BANK-47fa72f1	BANK_TRANSFER	smoke settlement	\N	f056f2c6-1f2d-4a04-82dc-622fae50f009	51462bfc-3f15-4c73-a8e0-a81900b923ac	2026-12-20 10:39:56.689963+00	2026-12-20 10:39:56.717605+00	2026-12-20 10:39:56.670708+00	2026-12-20 10:39:56.719915+00
85b2ba6a-e96e-44d1-9de1-1e034f012bb0	2a901935-aa94-4843-90a5-23bec7371198	COMPLETED	85500	BANK-0eaa0985	BANK_TRANSFER	smoke settlement	\N	f056f2c6-1f2d-4a04-82dc-622fae50f009	51462bfc-3f15-4c73-a8e0-a81900b923ac	2026-12-20 10:49:46.373929+00	2026-12-20 10:49:46.40289+00	2026-12-20 10:49:46.354285+00	2026-12-20 10:49:46.405391+00
5ae800c9-48bf-4a3c-a72b-2d58b6dec9a3	2a901935-aa94-4843-90a5-23bec7371198	COMPLETED	85500	BANK-0bda2a93	BANK_TRANSFER	smoke settlement	\N	f056f2c6-1f2d-4a04-82dc-622fae50f009	51462bfc-3f15-4c73-a8e0-a81900b923ac	2026-12-20 11:04:13.787172+00	2026-12-20 11:04:13.808759+00	2026-12-20 11:04:13.773832+00	2026-12-20 11:04:13.810784+00
\.


--
-- Data for Name: spatial_ref_sys; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.spatial_ref_sys (srid, auth_name, auth_srid, srtext, proj4text) FROM stdin;
\.


--
-- Data for Name: stock_adjustments; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.stock_adjustments (id, product_id, delta_qty, reason, adjusted_by, created_at) FROM stdin;
42fa6655-b15e-454c-a609-de688e787a90	dbec86b1-cf27-42d0-b63d-b13e5de1a1f7	5	جرد بصري	f056f2c6-1f2d-4a04-82dc-622fae50f009	2026-12-20 11:26:21.870955+00
839c0c06-189b-4832-97ff-5232a529c088	f31992c8-b256-43a3-893f-3feb2186b9db	5	جرد بصري	f056f2c6-1f2d-4a04-82dc-622fae50f009	2026-12-20 11:28:48.634534+00
a8050754-df0c-40ba-89d1-55b4c4fb76e2	c3009c14-52aa-4d66-be23-2c41c10276ce	5	جرد بصري	f056f2c6-1f2d-4a04-82dc-622fae50f009	2026-12-20 11:30:45.914812+00
55a11e66-89ad-4f40-bc15-7177cdc4c0a3	8f6f75ba-ffe2-4325-8c8b-ada4fc0d5272	5	جرد بصري	f056f2c6-1f2d-4a04-82dc-622fae50f009	2026-12-20 11:33:32.837977+00
51af3c98-19d7-4269-acf3-cafdb1e1fc9a	2f81823c-2ad7-45cc-afa8-1a16c12c159a	5	جرد بصري	f056f2c6-1f2d-4a04-82dc-622fae50f009	2026-12-20 11:37:10.311255+00
\.


--
-- Data for Name: stores; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.stores (id, seller_id, name, slug, description, logo_url, city, latitude, longitude, created_at, updated_at) FROM stdin;
18b5cd4b-3c54-4b12-913c-53fad255aa25	2a901935-aa94-4843-90a5-23bec7371198	متجر مزرعة دنقلا	dongola-model-farm	محاصيل طازجة من قلب الولاية الشمالية.	\N	دنقلا	19.17	30.48	2026-12-20 10:08:33.813589+00	2026-12-20 10:08:33.813589+00
5d8d7ff5-ba31-4070-b302-188dba7b4511	2b05093e-7a0f-4305-b77f-f4f97ac51c9c	متجر بصري 1797766317056	1797766317056	متجر أُنشئ أثناء الاختبار البصري	\N	دنقلا	19.17	30.48	2026-12-20 11:32:14.096856+00	2026-12-20 11:32:14.096856+00
efbfe825-58e3-4bce-b003-d73d4b09fbcd	bc1125fb-5397-4c3a-8be8-51f496d2aabb	متجر بصري 1797766532584	1797766532584	متجر أُنشئ أثناء الاختبار البصري	\N	دنقلا	19.17	30.48	2026-12-20 11:35:49.512586+00	2026-12-20 11:35:49.512586+00
\.


--
-- Data for Name: user_addresses; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.user_addresses (id, user_id, label, city, address_line, phone, is_default, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.users (id, full_name, email, phone, password_hash, role, account_type, business_name, enabled, created_at, updated_at) FROM stdin;
47ebee20-8412-49a0-871c-475a11f8598a	مدير المنصة	admin@sudanmarket.local	+249900000000	$2a$10$Ipn5TGGecrHAPBJ7Xil3aeLN/438xv5XBgB.9onWycTM999N/3/AO	PLATFORM_ADMIN	INDIVIDUAL	\N	t	2026-12-20 10:08:33.494083+00	2026-12-20 10:08:33.494083+00
05dc1579-e829-4eda-b5ab-e5867b3c62a7	مسؤول العمليات	ops@sudanmarket.local	+249900000000	$2a$10$4xJO2DSBiWmpmJba7Kyj0uHphulpt.29yIM/EetUyHP.TYAeG0uva	OPERATIONS_ADMIN	INDIVIDUAL	\N	t	2026-12-20 10:08:33.566898+00	2026-12-20 10:08:33.566898+00
51462bfc-3f15-4c73-a8e0-a81900b923ac	المسؤول المالي	finance@sudanmarket.local	+249900000000	$2a$10$3/lL2qgAOPfBf2M6iMwnveOFVV1mE0y9VJfSU.aAQc/695qeERrR6	FINANCIAL_ADMIN	INDIVIDUAL	\N	t	2026-12-20 10:08:33.626739+00	2026-12-20 10:08:33.626739+00
f056f2c6-1f2d-4a04-82dc-622fae50f009	مزارع دنقلا	seller@sudanmarket.local	+249900000000	$2a$10$iWkRjH4OlRg3Bys61fYD3e4C8BrWJUKoozx.FL0JZQeI5/Yu.i4im	SELLER	INDIVIDUAL	\N	t	2026-12-20 10:08:33.686832+00	2026-12-20 10:08:33.686832+00
68ca8fe9-6eec-48dd-bb7a-8e8b272c74cf	مشتري تجريبي	buyer@sudanmarket.local	+249900000000	$2a$10$cMvevU67y46F4i4rP7ppUuhAnAdOCKuyIuKnzoOPrckn9vQn.jA1q	BUYER	INDIVIDUAL	\N	t	2026-12-20 10:08:33.746076+00	2026-12-20 10:08:33.746076+00
e1eb0b4f-8d07-4916-9494-9daec41bd771	مشتري ثانٍ	buyer2@sudanmarket.local	+249900000000	$2a$10$fbhkBFiFzlH9ly3yoBlW6OHHtt8rRXpnqcH0NnsW3OUQe.tphpety	BUYER	INDIVIDUAL	\N	t	2026-12-20 10:08:33.805585+00	2026-12-20 10:08:33.805585+00
f19fdfec-b0a3-4f5e-b211-01c2d368ae7e	بائع بصري	visual-seller-1797766317056@test.local	\N	$2a$10$Izq5sYddBcMNpgWc6EKPwuNpOiWNN0hqPfAzVFv3Jm2yEOhlf5GAu	SELLER	INDIVIDUAL	\N	t	2026-12-20 11:31:57.191775+00	2026-12-20 11:31:57.191775+00
699a698b-b347-42cf-93c5-d63ddd7d1256	بائع بصري	visual-seller-1797766532584@test.local	\N	$2a$10$hdk/Nm/SfkhG6L13BOfOQOmomrpSiwZ6Ssqgfmc2GTeFqGjMYGHta	SELLER	INDIVIDUAL	\N	t	2026-12-20 11:35:32.672694+00	2026-12-20 11:35:32.672694+00
\.


--
-- Data for Name: geocode_settings; Type: TABLE DATA; Schema: tiger; Owner: -
--

COPY tiger.geocode_settings (name, setting, unit, category, short_desc) FROM stdin;
\.


--
-- Data for Name: pagc_gaz; Type: TABLE DATA; Schema: tiger; Owner: -
--

COPY tiger.pagc_gaz (id, seq, word, stdword, token, is_custom) FROM stdin;
\.


--
-- Data for Name: pagc_lex; Type: TABLE DATA; Schema: tiger; Owner: -
--

COPY tiger.pagc_lex (id, seq, word, stdword, token, is_custom) FROM stdin;
\.


--
-- Data for Name: pagc_rules; Type: TABLE DATA; Schema: tiger; Owner: -
--

COPY tiger.pagc_rules (id, rule, is_custom) FROM stdin;
\.


--
-- Data for Name: topology; Type: TABLE DATA; Schema: topology; Owner: -
--

COPY topology.topology (id, name, srid, "precision", hasz) FROM stdin;
\.


--
-- Data for Name: layer; Type: TABLE DATA; Schema: topology; Owner: -
--

COPY topology.layer (topology_id, layer_id, schema_name, table_name, feature_column, feature_type, level, child_id) FROM stdin;
\.


--
-- Name: topology_id_seq; Type: SEQUENCE SET; Schema: topology; Owner: -
--

SELECT pg_catalog.setval('topology.topology_id_seq', 1, false);


--
-- Name: audit_logs audit_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT audit_logs_pkey PRIMARY KEY (id);


--
-- Name: cart_items cart_items_cart_id_product_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_cart_id_product_id_key UNIQUE (cart_id, product_id);


--
-- Name: cart_items cart_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_pkey PRIMARY KEY (id);


--
-- Name: carts carts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_pkey PRIMARY KEY (id);


--
-- Name: carts carts_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_user_id_key UNIQUE (user_id);


--
-- Name: categories categories_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT categories_pkey PRIMARY KEY (id);


--
-- Name: categories categories_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT categories_slug_key UNIQUE (slug);


--
-- Name: farms farms_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.farms
    ADD CONSTRAINT farms_pkey PRIMARY KEY (id);


--
-- Name: flyway_schema_history flyway_schema_history_pk; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flyway_schema_history
    ADD CONSTRAINT flyway_schema_history_pk PRIMARY KEY (installed_rank);


--
-- Name: inventory inventory_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.inventory
    ADD CONSTRAINT inventory_pkey PRIMARY KEY (id);


--
-- Name: inventory inventory_product_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.inventory
    ADD CONSTRAINT inventory_product_id_key UNIQUE (product_id);


--
-- Name: inventory_reservations inventory_reservations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.inventory_reservations
    ADD CONSTRAINT inventory_reservations_pkey PRIMARY KEY (id);


--
-- Name: ledger_entries ledger_entries_idempotency_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ledger_entries
    ADD CONSTRAINT ledger_entries_idempotency_key_key UNIQUE (idempotency_key);


--
-- Name: ledger_entries ledger_entries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ledger_entries
    ADD CONSTRAINT ledger_entries_pkey PRIMARY KEY (id);


--
-- Name: notifications notifications_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_pkey PRIMARY KEY (id);


--
-- Name: order_items order_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_pkey PRIMARY KEY (id);


--
-- Name: outbox_events outbox_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.outbox_events
    ADD CONSTRAINT outbox_events_pkey PRIMARY KEY (id);


--
-- Name: parent_orders parent_orders_buyer_id_idempotency_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.parent_orders
    ADD CONSTRAINT parent_orders_buyer_id_idempotency_key_key UNIQUE (buyer_id, idempotency_key);


--
-- Name: parent_orders parent_orders_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.parent_orders
    ADD CONSTRAINT parent_orders_pkey PRIMARY KEY (id);


--
-- Name: payments payments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_pkey PRIMARY KEY (id);


--
-- Name: platform_settings platform_settings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.platform_settings
    ADD CONSTRAINT platform_settings_pkey PRIMARY KEY (setting_key);


--
-- Name: products products_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_pkey PRIMARY KEY (id);


--
-- Name: reviews reviews_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_pkey PRIMARY KEY (id);


--
-- Name: reviews reviews_product_id_buyer_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_product_id_buyer_id_key UNIQUE (product_id, buyer_id);


--
-- Name: seller_orders seller_orders_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.seller_orders
    ADD CONSTRAINT seller_orders_pkey PRIMARY KEY (id);


--
-- Name: seller_profiles seller_profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.seller_profiles
    ADD CONSTRAINT seller_profiles_pkey PRIMARY KEY (id);


--
-- Name: seller_profiles seller_profiles_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.seller_profiles
    ADD CONSTRAINT seller_profiles_user_id_key UNIQUE (user_id);


--
-- Name: settlements settlements_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.settlements
    ADD CONSTRAINT settlements_pkey PRIMARY KEY (id);


--
-- Name: stock_adjustments stock_adjustments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stock_adjustments
    ADD CONSTRAINT stock_adjustments_pkey PRIMARY KEY (id);


--
-- Name: stores stores_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stores
    ADD CONSTRAINT stores_pkey PRIMARY KEY (id);


--
-- Name: stores stores_seller_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stores
    ADD CONSTRAINT stores_seller_id_key UNIQUE (seller_id);


--
-- Name: stores stores_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stores
    ADD CONSTRAINT stores_slug_key UNIQUE (slug);


--
-- Name: user_addresses user_addresses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_addresses
    ADD CONSTRAINT user_addresses_pkey PRIMARY KEY (id);


--
-- Name: users users_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_email_key UNIQUE (email);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: flyway_schema_history_s_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX flyway_schema_history_s_idx ON public.flyway_schema_history USING btree (success);


--
-- Name: idx_audit_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_audit_created ON public.audit_logs USING btree (created_at DESC);


--
-- Name: idx_ledger_account; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ledger_account ON public.ledger_entries USING btree (account_code, created_at);


--
-- Name: idx_ledger_journal; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ledger_journal ON public.ledger_entries USING btree (journal_id);


--
-- Name: idx_ledger_seller; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ledger_seller ON public.ledger_entries USING btree (seller_id, created_at);


--
-- Name: idx_notifications_user_unread; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_notifications_user_unread ON public.notifications USING btree (user_id, is_read, created_at DESC);


--
-- Name: idx_outbox_pending; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_outbox_pending ON public.outbox_events USING btree (status, created_at);


--
-- Name: idx_payments_parent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_payments_parent ON public.payments USING btree (parent_order_id);


--
-- Name: idx_payments_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_payments_status ON public.payments USING btree (status);


--
-- Name: idx_products_name; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_products_name ON public.products USING btree (lower((name)::text));


--
-- Name: idx_products_seller; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_products_seller ON public.products USING btree (seller_id);


--
-- Name: idx_products_status_category; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_products_status_category ON public.products USING btree (status, category_id);


--
-- Name: idx_reservations_active_expiry; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_reservations_active_expiry ON public.inventory_reservations USING btree (status, expires_at);


--
-- Name: idx_seller_orders_parent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_seller_orders_parent ON public.seller_orders USING btree (parent_order_id);


--
-- Name: idx_seller_orders_seller_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_seller_orders_seller_status ON public.seller_orders USING btree (seller_id, status);


--
-- Name: idx_settlements_seller_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_settlements_seller_status ON public.settlements USING btree (seller_id, status);


--
-- Name: uq_one_verified_payment; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_one_verified_payment ON public.payments USING btree (parent_order_id) WHERE ((status)::text = 'VERIFIED'::text);


--
-- Name: ledger_entries trg_ledger_no_update; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_ledger_no_update BEFORE DELETE OR UPDATE ON public.ledger_entries FOR EACH ROW EXECUTE FUNCTION public.prevent_ledger_mutation();


--
-- Name: audit_logs audit_logs_actor_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT audit_logs_actor_user_id_fkey FOREIGN KEY (actor_user_id) REFERENCES public.users(id);


--
-- Name: cart_items cart_items_cart_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_cart_id_fkey FOREIGN KEY (cart_id) REFERENCES public.carts(id) ON DELETE CASCADE;


--
-- Name: cart_items cart_items_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_items
    ADD CONSTRAINT cart_items_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE CASCADE;


--
-- Name: carts carts_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.carts
    ADD CONSTRAINT carts_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: categories categories_parent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.categories
    ADD CONSTRAINT categories_parent_id_fkey FOREIGN KEY (parent_id) REFERENCES public.categories(id) ON DELETE CASCADE;


--
-- Name: farms farms_seller_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.farms
    ADD CONSTRAINT farms_seller_id_fkey FOREIGN KEY (seller_id) REFERENCES public.seller_profiles(id) ON DELETE CASCADE;


--
-- Name: inventory inventory_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.inventory
    ADD CONSTRAINT inventory_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE CASCADE;


--
-- Name: inventory_reservations inventory_reservations_order_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.inventory_reservations
    ADD CONSTRAINT inventory_reservations_order_item_id_fkey FOREIGN KEY (order_item_id) REFERENCES public.order_items(id) ON DELETE CASCADE;


--
-- Name: inventory_reservations inventory_reservations_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.inventory_reservations
    ADD CONSTRAINT inventory_reservations_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id);


--
-- Name: inventory_reservations inventory_reservations_seller_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.inventory_reservations
    ADD CONSTRAINT inventory_reservations_seller_order_id_fkey FOREIGN KEY (seller_order_id) REFERENCES public.seller_orders(id) ON DELETE CASCADE;


--
-- Name: ledger_entries ledger_entries_parent_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ledger_entries
    ADD CONSTRAINT ledger_entries_parent_order_id_fkey FOREIGN KEY (parent_order_id) REFERENCES public.parent_orders(id);


--
-- Name: ledger_entries ledger_entries_seller_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ledger_entries
    ADD CONSTRAINT ledger_entries_seller_id_fkey FOREIGN KEY (seller_id) REFERENCES public.seller_profiles(id);


--
-- Name: notifications notifications_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: order_items order_items_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id);


--
-- Name: order_items order_items_seller_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.order_items
    ADD CONSTRAINT order_items_seller_order_id_fkey FOREIGN KEY (seller_order_id) REFERENCES public.seller_orders(id) ON DELETE CASCADE;


--
-- Name: parent_orders parent_orders_buyer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.parent_orders
    ADD CONSTRAINT parent_orders_buyer_id_fkey FOREIGN KEY (buyer_id) REFERENCES public.users(id);


--
-- Name: payments payments_parent_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_parent_order_id_fkey FOREIGN KEY (parent_order_id) REFERENCES public.parent_orders(id) ON DELETE CASCADE;


--
-- Name: payments payments_submitted_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_submitted_by_fkey FOREIGN KEY (submitted_by) REFERENCES public.users(id);


--
-- Name: payments payments_verified_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payments
    ADD CONSTRAINT payments_verified_by_fkey FOREIGN KEY (verified_by) REFERENCES public.users(id);


--
-- Name: products products_category_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_category_id_fkey FOREIGN KEY (category_id) REFERENCES public.categories(id);


--
-- Name: products products_reviewed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES public.users(id);


--
-- Name: products products_seller_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_seller_id_fkey FOREIGN KEY (seller_id) REFERENCES public.seller_profiles(id) ON DELETE CASCADE;


--
-- Name: products products_store_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.products
    ADD CONSTRAINT products_store_id_fkey FOREIGN KEY (store_id) REFERENCES public.stores(id) ON DELETE CASCADE;


--
-- Name: reviews reviews_buyer_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_buyer_id_fkey FOREIGN KEY (buyer_id) REFERENCES public.users(id);


--
-- Name: reviews reviews_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE CASCADE;


--
-- Name: reviews reviews_seller_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reviews
    ADD CONSTRAINT reviews_seller_order_id_fkey FOREIGN KEY (seller_order_id) REFERENCES public.seller_orders(id);


--
-- Name: seller_orders seller_orders_parent_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.seller_orders
    ADD CONSTRAINT seller_orders_parent_order_id_fkey FOREIGN KEY (parent_order_id) REFERENCES public.parent_orders(id) ON DELETE CASCADE;


--
-- Name: seller_orders seller_orders_seller_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.seller_orders
    ADD CONSTRAINT seller_orders_seller_id_fkey FOREIGN KEY (seller_id) REFERENCES public.seller_profiles(id);


--
-- Name: seller_orders seller_orders_store_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.seller_orders
    ADD CONSTRAINT seller_orders_store_id_fkey FOREIGN KEY (store_id) REFERENCES public.stores(id);


--
-- Name: seller_profiles seller_profiles_reviewed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.seller_profiles
    ADD CONSTRAINT seller_profiles_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES public.users(id);


--
-- Name: seller_profiles seller_profiles_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.seller_profiles
    ADD CONSTRAINT seller_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: settlements settlements_requested_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.settlements
    ADD CONSTRAINT settlements_requested_by_fkey FOREIGN KEY (requested_by) REFERENCES public.users(id);


--
-- Name: settlements settlements_reviewed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.settlements
    ADD CONSTRAINT settlements_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES public.users(id);


--
-- Name: settlements settlements_seller_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.settlements
    ADD CONSTRAINT settlements_seller_id_fkey FOREIGN KEY (seller_id) REFERENCES public.seller_profiles(id);


--
-- Name: stock_adjustments stock_adjustments_adjusted_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stock_adjustments
    ADD CONSTRAINT stock_adjustments_adjusted_by_fkey FOREIGN KEY (adjusted_by) REFERENCES public.users(id);


--
-- Name: stock_adjustments stock_adjustments_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stock_adjustments
    ADD CONSTRAINT stock_adjustments_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE CASCADE;


--
-- Name: stores stores_seller_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stores
    ADD CONSTRAINT stores_seller_id_fkey FOREIGN KEY (seller_id) REFERENCES public.seller_profiles(id) ON DELETE CASCADE;


--
-- Name: user_addresses user_addresses_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_addresses
    ADD CONSTRAINT user_addresses_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

