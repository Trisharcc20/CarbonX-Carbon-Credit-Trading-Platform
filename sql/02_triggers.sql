USE carbon_credit_platform;

DELIMITER $$

CREATE TRIGGER trg_credit_before_insert
BEFORE INSERT ON carbon_credits
FOR EACH ROW
BEGIN
    DECLARE v_status VARCHAR(20);
    DECLARE v_developer INT;

    SELECT verification_status, developer_company_id
      INTO v_status, v_developer
    FROM projects
    WHERE project_id = NEW.project_id;

    IF v_status <> 'VERIFIED' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Credits can be issued only for a verified project';
    END IF;

    /* Original issuance belongs to the project developer.
       Transfer-generated lots carry a transaction suffix (-T<id>). */
    IF NEW.owner_company_id <> v_developer
       AND NEW.serial_number NOT REGEXP '-T[0-9]+$' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Initial credit owner must be the project developer';
    END IF;

    IF NEW.available_tons <> NEW.total_tons THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'New credit batch must start fully available';
    END IF;
END$$

CREATE TRIGGER trg_credit_after_insert
AFTER INSERT ON carbon_credits
FOR EACH ROW
BEGIN
    UPDATE companies
       SET carbon_balance = carbon_balance + NEW.available_tons
     WHERE company_id = NEW.owner_company_id;

    INSERT INTO system_audit_log(table_name, record_id, action_type, description)
    VALUES(
        'carbon_credits', NEW.credit_id, 'ISSUED',
        CONCAT('Issued ', NEW.total_tons, ' tCO2e under serial ', NEW.serial_number)
    );
END$$

CREATE TRIGGER trg_trade_before_insert
BEFORE INSERT ON transactions
FOR EACH ROW
BEGIN
    DECLARE v_owner INT;
    DECLARE v_available DECIMAL(14,2);
    DECLARE v_credit_status VARCHAR(20);
    DECLARE v_seller_status VARCHAR(20);
    DECLARE v_buyer_status VARCHAR(20);

    IF NEW.trade_status = 'COMPLETED' THEN
        SELECT owner_company_id, available_tons, credit_status
          INTO v_owner, v_available, v_credit_status
        FROM carbon_credits
        WHERE credit_id = NEW.credit_id
        FOR UPDATE;

        SELECT status INTO v_seller_status
        FROM companies WHERE company_id = NEW.seller_company_id;

        SELECT status INTO v_buyer_status
        FROM companies WHERE company_id = NEW.buyer_company_id;

        IF v_owner <> NEW.seller_company_id THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Seller does not own this credit batch';
        END IF;

        IF v_credit_status <> 'ACTIVE' THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Credit batch is not active';
        END IF;

        IF v_available < NEW.quantity_tons THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Insufficient credits in selected batch';
        END IF;

        IF v_seller_status <> 'ACTIVE' OR v_buyer_status <> 'ACTIVE' THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Both companies must be active';
        END IF;

        IF ROUND(NEW.quantity_tons * NEW.price_per_ton, 2) <> NEW.total_amount THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Total amount does not match quantity multiplied by price';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_trade_after_insert
AFTER INSERT ON transactions
FOR EACH ROW
BEGIN
    DECLARE v_project_id INT;
    DECLARE v_vintage YEAR;
    DECLARE v_source_serial VARCHAR(100);
    DECLARE v_remaining DECIMAL(14,2);

    IF NEW.trade_status = 'COMPLETED' THEN
        SELECT project_id, vintage_year, serial_number,
               available_tons - NEW.quantity_tons
          INTO v_project_id, v_vintage, v_source_serial, v_remaining
        FROM carbon_credits
        WHERE credit_id = NEW.credit_id;

        UPDATE carbon_credits
           SET available_tons = v_remaining,
               credit_status = IF(v_remaining = 0, 'EXHAUSTED', 'ACTIVE')
         WHERE credit_id = NEW.credit_id;

        INSERT INTO carbon_credits(
            project_id, owner_company_id, serial_number, vintage_year,
            total_tons, available_tons, price_per_ton, credit_status, issued_date
        )
        VALUES(
            v_project_id, NEW.buyer_company_id,
            CONCAT(v_source_serial, '-T', NEW.transaction_id),
            v_vintage, NEW.quantity_tons, NEW.quantity_tons,
            NEW.price_per_ton, 'ACTIVE', CURRENT_DATE
        );

        /* The new buyer credit insert trigger adds the buyer balance. */
        UPDATE companies
           SET carbon_balance = carbon_balance - NEW.quantity_tons
         WHERE company_id = NEW.seller_company_id;

        INSERT INTO system_audit_log(table_name, record_id, action_type, description)
        VALUES(
            'transactions', NEW.transaction_id, 'TRADE_COMPLETED',
            CONCAT(
                NEW.quantity_tons, ' tCO2e transferred from company ',
                NEW.seller_company_id, ' to company ', NEW.buyer_company_id
            )
        );
    END IF;
END$$

CREATE TRIGGER trg_payment_before_insert
BEFORE INSERT ON payments
FOR EACH ROW
BEGIN
    DECLARE v_trade_total DECIMAL(16,2);
    SELECT total_amount INTO v_trade_total
    FROM transactions WHERE transaction_id=NEW.transaction_id;

    IF NEW.amount <> v_trade_total THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Payment amount must equal transaction total';
    END IF;
END$$

CREATE TRIGGER trg_project_verified_after_update
AFTER UPDATE ON projects
FOR EACH ROW
BEGIN
    IF OLD.verification_status <> 'VERIFIED'
       AND NEW.verification_status = 'VERIFIED' THEN
        INSERT INTO system_audit_log(table_name, record_id, action_type, description)
        VALUES(
            'projects', NEW.project_id, 'PROJECT_VERIFIED',
            CONCAT('Project verified: ', NEW.project_name)
        );
    END IF;
END$$

DELIMITER ;
