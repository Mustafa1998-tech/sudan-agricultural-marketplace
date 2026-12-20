-- Sudan Agricultural Marketplace — V1 initial schema (Phase 1+)
-- Money: all amounts are long minor units (100 per SDG), suffixed _minor.
-- Inventory available quantity is DERIVED (total - reserved - sold), never stored.

CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ============================================================ identity
CREATE TABLE users (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    full_name      VARCHAR(255) NOT NULL,
    email          VARCHAR(255) NOT NULL UNIQUE,
    phone          VARCHAR(32),
    password_hash  VARCHAR(255) NOT NULL,
    role           VARCHAR(32) NOT NULL CHECK (role IN
                     ('BUYER','SELLER','OPERATIONS_ADMIN','FINANCIAL_ADMIN','PLATFORM_ADMIN')),
    account_type   VARCHAR(16) NOT NULL DEFAULT 'INDIVIDUAL'
                     CHECK (account_type IN ('INDIVIDUAL','BUSINESS')),
    business_name  VARCHAR(255),
    enabled        BOOLEAN NOT NULL DEFAULT TRUE,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE user_addresses (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    label        VARCHAR(64),
    city         VARCHAR(128) NOT NULL,
    address_line TEXT NOT NULL,
    phone        VARCHAR(32),
    is_default   BOOLEAN NOT NULL DEFAULT FALSE,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ============================================================ sellers / farms / stores
CREATE TABLE seller_profiles (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id          UUID NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    status           VARCHAR(24) NOT NULL DEFAULT 'REGISTERED' CHECK (status IN
                       ('REGISTERED','PROFILE_COMPLETED','PENDING_VERIFICATION','APPROVED','REJECTED','SUSPENDED')),
    business_name    VARCHAR(255) NOT NULL,
    description      TEXT,
    city             VARCHAR(128),
    contact_phone    VARCHAR(32),
    documents_note   TEXT,
    rejection_reason TEXT,
    reviewed_by      UUID REFERENCES users(id),
    reviewed_at      TIMESTAMPTZ,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE farms (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    seller_id   UUID NOT NULL REFERENCES seller_profiles(id) ON DELETE CASCADE,
    name        VARCHAR(255) NOT NULL,
    city        VARCHAR(128),
    latitude    DOUBLE PRECISION,
    longitude   DOUBLE PRECISION,
    size_note   VARCHAR(255),
    description TEXT,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE stores (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    seller_id   UUID NOT NULL UNIQUE REFERENCES seller_profiles(id) ON DELETE CASCADE,
    name        VARCHAR(255) NOT NULL,
    slug        VARCHAR(128) NOT NULL UNIQUE,
    description TEXT,
    logo_url    TEXT,
    city        VARCHAR(128),
    latitude    DOUBLE PRECISION,
    longitude   DOUBLE PRECISION,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ============================================================ catalog / products
CREATE TABLE categories (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    parent_id  UUID REFERENCES categories(id) ON DELETE CASCADE,
    name_ar    VARCHAR(255) NOT NULL,
    name_en    VARCHAR(255),
    slug       VARCHAR(128) NOT NULL UNIQUE,
    sort_order INTEGER NOT NULL DEFAULT 0,
    active     BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE products (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    store_id          UUID NOT NULL REFERENCES stores(id) ON DELETE CASCADE,
    seller_id         UUID NOT NULL REFERENCES seller_profiles(id) ON DELETE CASCADE,
    category_id       UUID NOT NULL REFERENCES categories(id),
    name              VARCHAR(255) NOT NULL,
    description       TEXT,
    unit              VARCHAR(16) NOT NULL CHECK (unit IN ('KG','TON','PIECE','SACK','BUNDLE','LITER')),
    price_minor       BIGINT NOT NULL CHECK (price_minor > 0),
    image_url         TEXT,
    status            VARCHAR(20) NOT NULL DEFAULT 'DRAFT' CHECK (status IN
                        ('DRAFT','UNDER_REVIEW','PUBLISHED','REJECTED','SUSPENDED')),
    moderation_reason TEXT,
    reviewed_by       UUID REFERENCES users(id),
    reviewed_at       TIMESTAMPTZ,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    version           BIGINT NOT NULL DEFAULT 0
);
CREATE INDEX idx_products_status_category ON products(status, category_id);
CREATE INDEX idx_products_seller ON products(seller_id);
CREATE INDEX idx_products_name ON products(lower(name));

CREATE TABLE inventory (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id   UUID NOT NULL UNIQUE REFERENCES products(id) ON DELETE CASCADE,
    total_qty    BIGINT NOT NULL DEFAULT 0 CHECK (total_qty >= 0),
    reserved_qty BIGINT NOT NULL DEFAULT 0 CHECK (reserved_qty >= 0),
    sold_qty     BIGINT NOT NULL DEFAULT 0 CHECK (sold_qty >= 0),
    CHECK (reserved_qty + sold_qty <= total_qty),
    version      BIGINT NOT NULL DEFAULT 0,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE stock_adjustments (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id  UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    delta_qty   BIGINT NOT NULL,
    reason      TEXT NOT NULL,
    adjusted_by UUID NOT NULL REFERENCES users(id),
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ============================================================ cart
CREATE TABLE carts (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id    UUID NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE cart_items (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    cart_id    UUID NOT NULL REFERENCES carts(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    quantity   BIGINT NOT NULL CHECK (quantity > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (cart_id, product_id)
);

-- ============================================================ orders
CREATE TABLE parent_orders (
    id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    buyer_id              UUID NOT NULL REFERENCES users(id),
    status                VARCHAR(24) NOT NULL DEFAULT 'PENDING' CHECK (status IN
                            ('PENDING','ACCEPTED','REJECTED','AWAITING_PAYMENT','PAID','PREPARING',
                             'READY_FOR_DELIVERY','IN_DELIVERY','COMPLETED','CANCELLED','REFUNDED','DISPUTED')),
    partially_fulfilled   BOOLEAN NOT NULL DEFAULT FALSE,
    total_minor           BIGINT NOT NULL CHECK (total_minor >= 0),
    commission_total_minor BIGINT NOT NULL DEFAULT 0,
    shipping_total_minor  BIGINT NOT NULL DEFAULT 0,
    payment_method        VARCHAR(24),
    buyer_name            VARCHAR(255),
    buyer_phone           VARCHAR(32),
    delivery_city         VARCHAR(128),
    delivery_address      TEXT,
    notes                 TEXT,
    idempotency_key       VARCHAR(128) NOT NULL,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
    completed_at          TIMESTAMPTZ,
    UNIQUE (buyer_id, idempotency_key)
);

CREATE TABLE seller_orders (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    parent_order_id  UUID NOT NULL REFERENCES parent_orders(id) ON DELETE CASCADE,
    seller_id        UUID NOT NULL REFERENCES seller_profiles(id),
    store_id         UUID NOT NULL REFERENCES stores(id),
    status           VARCHAR(24) NOT NULL DEFAULT 'PENDING' CHECK (status IN
                       ('PENDING','ACCEPTED','REJECTED','AWAITING_PAYMENT','PAID','PREPARING',
                        'READY_FOR_DELIVERY','IN_DELIVERY','COMPLETED','CANCELLED','REFUNDED','DISPUTED')),
    subtotal_minor   BIGINT NOT NULL CHECK (subtotal_minor >= 0),
    commission_minor BIGINT NOT NULL DEFAULT 0 CHECK (commission_minor >= 0),
    commission_rate_bps INTEGER NOT NULL DEFAULT 0,
    shipping_minor   BIGINT NOT NULL DEFAULT 0 CHECK (shipping_minor >= 0),
    rejection_reason TEXT,
    dispute_reason   TEXT,
    accepted_at      TIMESTAMPTZ,
    completed_at     TIMESTAMPTZ,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_seller_orders_parent ON seller_orders(parent_order_id);
CREATE INDEX idx_seller_orders_seller_status ON seller_orders(seller_id, status);

CREATE TABLE order_items (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    seller_order_id  UUID NOT NULL REFERENCES seller_orders(id) ON DELETE CASCADE,
    product_id       UUID NOT NULL REFERENCES products(id),
    product_name     VARCHAR(255) NOT NULL,
    unit             VARCHAR(16) NOT NULL,
    unit_price_minor BIGINT NOT NULL,
    quantity         BIGINT NOT NULL CHECK (quantity > 0),
    line_total_minor BIGINT NOT NULL
);

CREATE TABLE inventory_reservations (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    seller_order_id UUID NOT NULL REFERENCES seller_orders(id) ON DELETE CASCADE,
    order_item_id   UUID NOT NULL REFERENCES order_items(id) ON DELETE CASCADE,
    product_id      UUID NOT NULL REFERENCES products(id),
    quantity        BIGINT NOT NULL CHECK (quantity > 0),
    status          VARCHAR(16) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','RELEASED','CONFIRMED','EXPIRED')),
    expires_at      TIMESTAMPTZ NOT NULL,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_reservations_active_expiry ON inventory_reservations(status, expires_at);

-- ============================================================ payments / ledger / settlements
CREATE TABLE payments (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    parent_order_id   UUID NOT NULL REFERENCES parent_orders(id) ON DELETE CASCADE,
    attempt_no        INTEGER NOT NULL DEFAULT 1,
    status            VARCHAR(24) NOT NULL DEFAULT 'INITIATED' CHECK (status IN
                        ('INITIATED','PENDING_VERIFICATION','VERIFIED','FAILED','REJECTED','EXPIRED','REFUNDED','PARTIALLY_REFUNDED')),
    method            VARCHAR(24),
    amount_minor      BIGINT NOT NULL CHECK (amount_minor >= 0),
    external_reference VARCHAR(128),
    receipt_url       TEXT,
    receipt_notes     TEXT,
    submitted_by      UUID REFERENCES users(id),
    submitted_at      TIMESTAMPTZ,
    verified_by       UUID REFERENCES users(id),
    verified_at       TIMESTAMPTZ,
    rejection_reason  TEXT,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    version           BIGINT NOT NULL DEFAULT 0
);
CREATE INDEX idx_payments_parent ON payments(parent_order_id);
CREATE INDEX idx_payments_status ON payments(status);
-- Exactly one verified payment per parent order
CREATE UNIQUE INDEX uq_one_verified_payment ON payments(parent_order_id) WHERE status = 'VERIFIED';

CREATE TABLE ledger_entries (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    journal_id      UUID NOT NULL,
    account_code    VARCHAR(128) NOT NULL,
    debit_minor     BIGINT NOT NULL DEFAULT 0 CHECK (debit_minor >= 0),
    credit_minor    BIGINT NOT NULL DEFAULT 0 CHECK (credit_minor >= 0),
    CHECK ((debit_minor > 0 AND credit_minor = 0) OR (credit_minor > 0 AND debit_minor = 0)),
    reference_type  VARCHAR(64) NOT NULL,
    reference_id    UUID,
    parent_order_id UUID REFERENCES parent_orders(id),
    seller_id       UUID REFERENCES seller_profiles(id),
    description     TEXT,
    idempotency_key VARCHAR(255) NOT NULL UNIQUE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_ledger_journal ON ledger_entries(journal_id);
CREATE INDEX idx_ledger_seller ON ledger_entries(seller_id, created_at);
CREATE INDEX idx_ledger_account ON ledger_entries(account_code, created_at);

CREATE OR REPLACE FUNCTION prevent_ledger_mutation() RETURNS trigger AS $$
BEGIN
    RAISE EXCEPTION 'ledger_entries are append-only';
END;
$$ LANGUAGE plpgsql;
CREATE TRIGGER trg_ledger_no_update BEFORE UPDATE OR DELETE ON ledger_entries
    FOR EACH ROW EXECUTE FUNCTION prevent_ledger_mutation();

CREATE TABLE settlements (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    seller_id         UUID NOT NULL REFERENCES seller_profiles(id),
    status            VARCHAR(24) NOT NULL DEFAULT 'REQUESTED' CHECK (status IN
                        ('REQUESTED','UNDER_REVIEW','APPROVED','REJECTED','PROCESSING','COMPLETED','CANCELLED')),
    amount_minor      BIGINT NOT NULL CHECK (amount_minor >= 0),
    transfer_reference VARCHAR(128),
    transfer_method   VARCHAR(64),
    notes             TEXT,
    rejection_reason  TEXT,
    requested_by      UUID NOT NULL REFERENCES users(id),
    reviewed_by       UUID REFERENCES users(id),
    reviewed_at       TIMESTAMPTZ,
    paid_at           TIMESTAMPTZ,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_settlements_seller_status ON settlements(seller_id, status);

-- ============================================================ reviews / notifications / audit / outbox / settings
CREATE TABLE reviews (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id      UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    buyer_id        UUID NOT NULL REFERENCES users(id),
    seller_order_id UUID REFERENCES seller_orders(id),
    rating          INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment         TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (product_id, buyer_id)
);

CREATE TABLE notifications (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id        UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    type           VARCHAR(64) NOT NULL,
    title          TEXT NOT NULL,
    body           TEXT,
    reference_type VARCHAR(64),
    reference_id   UUID,
    is_read        BOOLEAN NOT NULL DEFAULT FALSE,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_notifications_user_unread ON notifications(user_id, is_read, created_at DESC);

CREATE TABLE audit_logs (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    actor_user_id UUID REFERENCES users(id),
    action       VARCHAR(128) NOT NULL,
    entity_type  VARCHAR(64),
    entity_id    UUID,
    details      TEXT,
    ip_address   VARCHAR(64),
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_audit_created ON audit_logs(created_at DESC);

CREATE TABLE outbox_events (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    aggregate_type VARCHAR(64) NOT NULL,
    aggregate_id   UUID,
    event_type     VARCHAR(128) NOT NULL,
    payload        TEXT NOT NULL,
    status         VARCHAR(16) NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','SENT','FAILED')),
    attempts       INTEGER NOT NULL DEFAULT 0,
    last_error     TEXT,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    processed_at   TIMESTAMPTZ
);
CREATE INDEX idx_outbox_pending ON outbox_events(status, created_at);

CREATE TABLE platform_settings (
    setting_key   VARCHAR(128) PRIMARY KEY,
    setting_value VARCHAR(512) NOT NULL,
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

INSERT INTO platform_settings(setting_key, setting_value) VALUES
    ('commission_bps', '500'),
    ('reservation_ttl_minutes', '60'),
    ('payment_verification_grace_hours', '48'),
    ('dispute_window_days', '7'),
    ('settlement_min_minor', '0'),
    ('currency_code', 'SDG');
