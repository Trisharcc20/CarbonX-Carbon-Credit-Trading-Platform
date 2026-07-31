USE carbon_credit_platform;

CREATE OR REPLACE VIEW vw_marketplace_credits AS
SELECT
    cc.credit_id,
    cc.serial_number,
    p.project_name,
    p.project_type,
    p.location,
    c.company_name AS owner_company,
    cc.vintage_year,
    cc.available_tons,
    cc.price_per_ton
FROM carbon_credits cc
JOIN projects p ON p.project_id = cc.project_id
JOIN companies c ON c.company_id = cc.owner_company_id
WHERE cc.credit_status='ACTIVE'
  AND cc.available_tons > 0
  AND p.verification_status='VERIFIED';

CREATE OR REPLACE VIEW vw_trade_history AS
SELECT
    t.transaction_id,
    s.company_name AS seller,
    b.company_name AS buyer,
    cc.serial_number,
    t.quantity_tons,
    t.price_per_ton,
    t.total_amount,
    t.trade_status,
    t.trade_date
FROM transactions t
JOIN companies s ON s.company_id=t.seller_company_id
JOIN companies b ON b.company_id=t.buyer_company_id
JOIN carbon_credits cc ON cc.credit_id=t.credit_id;

-- Useful project demonstration queries:
-- SELECT * FROM vw_marketplace_credits;
-- SELECT * FROM vw_trade_history ORDER BY trade_date DESC;
-- SELECT * FROM companies ORDER BY carbon_balance DESC;
-- SHOW TRIGGERS FROM carbon_credit_platform;
-- SELECT * FROM system_audit_log ORDER BY created_at DESC;
