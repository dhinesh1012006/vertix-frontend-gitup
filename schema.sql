-- ═══════════════════════════════════════════════════════
--  VERTIX — PostgreSQL Schema (AWS RDS)
-- ═══════════════════════════════════════════════════════

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ─── Users ────────────────────────────────────────────
CREATE TABLE users (
  id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  name        VARCHAR(120)  NOT NULL,
  email       VARCHAR(255)  UNIQUE NOT NULL,
  phone       VARCHAR(20),
  password    VARCHAR(255)  NOT NULL,           -- bcrypt hash
  photo_url   TEXT,                              -- S3 URL
  dob         DATE,
  gender      VARCHAR(30),
  bio         TEXT,
  role        VARCHAR(20)   DEFAULT 'buyer',    -- buyer | seller | admin
  is_verified BOOLEAN       DEFAULT false,
  created_at  TIMESTAMPTZ   DEFAULT NOW(),
  updated_at  TIMESTAMPTZ   DEFAULT NOW()
);

-- ─── Products ─────────────────────────────────────────
CREATE TABLE products (
  id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  seller_id   UUID REFERENCES users(id) ON DELETE CASCADE,
  name        VARCHAR(255)  NOT NULL,
  description TEXT,
  category    VARCHAR(60)   NOT NULL,
  price       NUMERIC(12,2) NOT NULL,
  orig_price  NUMERIC(12,2),
  stock       INTEGER       DEFAULT 0,
  emoji       VARCHAR(10)   DEFAULT '📦',
  image_url   TEXT,                              -- S3 URL
  badge       VARCHAR(30),
  rating      NUMERIC(3,1)  DEFAULT 0,
  review_count INTEGER      DEFAULT 0,
  is_active   BOOLEAN       DEFAULT true,
  created_at  TIMESTAMPTZ   DEFAULT NOW(),
  updated_at  TIMESTAMPTZ   DEFAULT NOW()
);

-- ─── Cart ─────────────────────────────────────────────
CREATE TABLE cart (
  id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id     UUID REFERENCES users(id) ON DELETE CASCADE,
  product_id  UUID REFERENCES products(id) ON DELETE CASCADE,
  qty         INTEGER NOT NULL DEFAULT 1,
  added_at    TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE (user_id, product_id)
);

-- ─── Wishlist ─────────────────────────────────────────
CREATE TABLE wishlist (
  user_id    UUID REFERENCES users(id) ON DELETE CASCADE,
  product_id UUID REFERENCES products(id) ON DELETE CASCADE,
  added_at   TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (user_id, product_id)
);

-- ─── Addresses ────────────────────────────────────────
CREATE TABLE addresses (
  id         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id    UUID REFERENCES users(id) ON DELETE CASCADE,
  label      VARCHAR(30)  DEFAULT 'Home',
  name       VARCHAR(120) NOT NULL,
  phone      VARCHAR(20),
  street     TEXT         NOT NULL,
  city       VARCHAR(80)  NOT NULL,
  state      VARCHAR(80),
  zip        VARCHAR(12),
  country    VARCHAR(60)  DEFAULT 'India',
  is_default BOOLEAN      DEFAULT false,
  created_at TIMESTAMPTZ  DEFAULT NOW()
);

-- ─── Orders ───────────────────────────────────────────
CREATE TABLE orders (
  id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id       UUID REFERENCES users(id),
  address_id    UUID REFERENCES addresses(id),
  status        VARCHAR(20) DEFAULT 'processing',  -- processing|shipped|delivered|cancelled
  payment_mode  VARCHAR(20) DEFAULT 'upi',
  subtotal      NUMERIC(12,2) NOT NULL,
  gst           NUMERIC(12,2) NOT NULL,
  total         NUMERIC(12,2) NOT NULL,
  placed_at     TIMESTAMPTZ DEFAULT NOW(),
  updated_at    TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE order_items (
  id         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  order_id   UUID REFERENCES orders(id) ON DELETE CASCADE,
  product_id UUID REFERENCES products(id),
  name       VARCHAR(255),       -- snapshot at purchase time
  emoji      VARCHAR(10),
  image_url  TEXT,
  qty        INTEGER NOT NULL,
  price      NUMERIC(12,2) NOT NULL
);

-- ─── Reviews ──────────────────────────────────────────
CREATE TABLE reviews (
  id         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  product_id UUID REFERENCES products(id) ON DELETE CASCADE,
  user_id    UUID REFERENCES users(id),
  rating     INTEGER CHECK (rating BETWEEN 1 AND 5),
  comment    TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ─── Notifications ────────────────────────────────────
CREATE TABLE notifications (
  id         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id    UUID REFERENCES users(id) ON DELETE CASCADE,
  type       VARCHAR(20),        -- order|deal|seller|system
  title      VARCHAR(200),
  message    TEXT,
  icon       VARCHAR(10),
  is_read    BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ─── Seller Listings (view) ───────────────────────────
CREATE VIEW seller_stats AS
  SELECT
    p.seller_id,
    COUNT(DISTINCT p.id)                   AS total_listings,
    COALESCE(SUM(oi.qty), 0)              AS total_sold,
    COALESCE(SUM(oi.qty * oi.price), 0)   AS total_revenue
  FROM products p
  LEFT JOIN order_items oi ON oi.product_id = p.id
  LEFT JOIN orders o       ON o.id = oi.order_id AND o.status != 'cancelled'
  GROUP BY p.seller_id;

-- ─── Indexes ──────────────────────────────────────────
CREATE INDEX idx_products_category   ON products(category);
CREATE INDEX idx_products_seller     ON products(seller_id);
CREATE INDEX idx_orders_user         ON orders(user_id);
CREATE INDEX idx_notifs_user         ON notifications(user_id, is_read);
CREATE INDEX idx_cart_user           ON cart(user_id);

-- ─── Seed Products ────────────────────────────────────
INSERT INTO users (id, name, email, phone, password, role, is_verified)
VALUES ('00000000-0000-0000-0000-000000000001', 'VERTIX Official', 'official@vertix.in', '', '$2b$10$placeholder', 'seller', true);

INSERT INTO products (seller_id, name, description, category, price, orig_price, stock, emoji, badge, rating, review_count) VALUES
('00000000-0000-0000-0000-000000000001','Nexus Pro Headphones','Studio-grade ANC, 40hr battery, Hi-Res Audio certified.','Audio',24900,33200,50,'🎧','BESTSELLER',4.2,1240),
('00000000-0000-0000-0000-000000000001','Quantum V1 Laptop','12-core CPU, 32GB RAM, 2TB NVMe, OLED 120Hz, 18hr battery.','Computers',124900,149900,20,'💻','NEW',4.7,865),
('00000000-0000-0000-0000-000000000001','Quantum V1 Smartwatch','Always-on AMOLED, ECG+SpO2, GPS, 5ATM water-resistant.','Wearables',37400,41600,35,'⌚','SALE',4.5,632),
('00000000-0000-0000-0000-000000000001','ArcPad Pro Tablet','12.9" Liquid Retina, M3 chip, USB-C Thunderbolt 4.','Computers',66600,83200,15,'📱',NULL,4.4,418),
('00000000-0000-0000-0000-000000000001','Vortex Gaming Mouse','26000 DPI, 8 buttons, 95hr battery, ergonomic shell.','Gaming',7400,9900,120,'🖱️','TOP PICK',4.8,2103),
('00000000-0000-0000-0000-000000000001','NovaBuds X','Adaptive ANC, spatial audio, 36hr case battery, IPX4.','Audio',12400,16600,80,'🎵','SALE',4.3,987),
('00000000-0000-0000-0000-000000000001','Phantom Keyboard','Hall-effect switches, 8000Hz polling, per-key RGB.','Gaming',14900,18200,45,'⌨️',NULL,4.6,761),
('00000000-0000-0000-0000-000000000001','StreamDeck Elite','32 LCD keys, drag-and-drop actions, USB-C hub.','Gaming',20700,24900,30,'🎮','NEW',4.5,534),
('00000000-0000-0000-0000-000000000001','UltraWide Monitor','34" IPS, 165Hz, 1ms, HDR600, USB-C 90W, curved.','Computers',54100,66600,18,'🖥️',NULL,4.6,312),
('00000000-0000-0000-0000-000000000001','Nomad Drone','4K/60fps camera, 45min flight, obstacle avoidance.','Electronics',74900,91600,10,'🚁','NEW',4.3,187),
('00000000-0000-0000-0000-000000000001','Carbon Wallet','RFID blocking carbon fibre, 12 cards, ultra-slim 2mm.','Accessories',6600,8200,200,'👛','TOP PICK',4.9,2400),
('00000000-0000-0000-0000-000000000001','Apex Speaker','360° sound, IPX7 waterproof, 24hr playtime.','Audio',16600,20700,60,'🔊','SALE',4.5,678),
('00000000-0000-0000-0000-000000000001','PowerBank 30000','30000mAh, 65W fast charge, USB-C + 3 USB-A ports.','Electronics',3499,4999,150,'🔋','SALE',4.4,890),
('00000000-0000-0000-0000-000000000001','Mechanical Gamepad','Hall-effect thumbsticks, 12hr battery, cross-platform.','Gaming',4999,6499,70,'🕹️',NULL,4.3,445),
('00000000-0000-0000-0000-000000000001','Smart LED Desk Lamp','Touch-dimmer, 5 colour temps, USB-C charging port.','Electronics',2299,2999,200,'💡',NULL,4.6,1120),
('00000000-0000-0000-0000-000000000001','Titanium Laptop Stand','Aerospace titanium, 8-angle adjustable, 12kg load.','Accessories',5499,6999,90,'🗂️','TOP PICK',4.7,760);
