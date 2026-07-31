DROP DATABASE IF EXISTS carbon_credit_platform;
CREATE DATABASE carbon_credit_platform
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE carbon_credit_platform;

CREATE TABLE companies (
    company_id INT PRIMARY KEY AUTO_INCREMENT,
    company_name VARCHAR(150) NOT NULL,
    registration_number VARCHAR(80) NOT NULL UNIQUE,
    company_type ENUM('BUYER','SELLER','BOTH','PROJECT_DEVELOPER') NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE,
    phone VARCHAR(25),
    carbon_balance DECIMAL(14,2) NOT NULL DEFAULT 0.00,
    status ENUM('ACTIVE','SUSPENDED','INACTIVE') NOT NULL DEFAULT 'ACTIVE',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_company_balance CHECK (carbon_balance >= 0)
);

CREATE TABLE projects (
    project_id INT PRIMARY KEY AUTO_INCREMENT,
    developer_company_id INT NOT NULL,
    project_name VARCHAR(180) NOT NULL,
    project_type ENUM(
        'REFORESTATION','RENEWABLE_ENERGY','METHANE_CAPTURE',
        'ENERGY_EFFICIENCY','WASTE_MANAGEMENT','OTHER'
    ) NOT NULL,
    location VARCHAR(180) NOT NULL,
    estimated_reduction_tons DECIMAL(14,2) NOT NULL,
    verification_status ENUM('PENDING','VERIFIED','REJECTED') NOT NULL DEFAULT 'PENDING',
    start_date DATE NOT NULL,
    end_date DATE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_project_company
        FOREIGN KEY (developer_company_id) REFERENCES companies(company_id),
    CONSTRAINT chk_project_reduction CHECK (estimated_reduction_tons > 0),
    CONSTRAINT chk_project_dates CHECK (end_date IS NULL OR end_date >= start_date)
);

CREATE TABLE carbon_credits (
    credit_id INT PRIMARY KEY AUTO_INCREMENT,
    project_id INT NOT NULL,
    owner_company_id INT NOT NULL,
    serial_number VARCHAR(100) NOT NULL UNIQUE,
    vintage_year YEAR NOT NULL,
    total_tons DECIMAL(14,2) NOT NULL,
    available_tons DECIMAL(14,2) NOT NULL,
    price_per_ton DECIMAL(12,2) NOT NULL,
    credit_status ENUM('ACTIVE','EXHAUSTED','RETIRED','SUSPENDED') NOT NULL DEFAULT 'ACTIVE',
    issued_date DATE NOT NULL DEFAULT (CURRENT_DATE),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_credit_project
        FOREIGN KEY (project_id) REFERENCES projects(project_id),
    CONSTRAINT fk_credit_owner
        FOREIGN KEY (owner_company_id) REFERENCES companies(company_id),
    CONSTRAINT chk_credit_total CHECK (total_tons > 0),
    CONSTRAINT chk_credit_available CHECK (
        available_tons >= 0 AND available_tons <= total_tons
    ),
    CONSTRAINT chk_credit_price CHECK (price_per_ton > 0)
);

CREATE TABLE transactions (
    transaction_id BIGINT PRIMARY KEY AUTO_INCREMENT,
    credit_id INT NOT NULL,
    seller_company_id INT NOT NULL,
    buyer_company_id INT NOT NULL,
    quantity_tons DECIMAL(14,2) NOT NULL,
    price_per_ton DECIMAL(12,2) NOT NULL,
    total_amount DECIMAL(16,2) NOT NULL,
    trade_status ENUM('PENDING','COMPLETED','CANCELLED','FAILED') NOT NULL DEFAULT 'PENDING',
    trade_date TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_trade_credit FOREIGN KEY (credit_id) REFERENCES carbon_credits(credit_id),
    CONSTRAINT fk_trade_seller FOREIGN KEY (seller_company_id) REFERENCES companies(company_id),
    CONSTRAINT fk_trade_buyer FOREIGN KEY (buyer_company_id) REFERENCES companies(company_id),
    CONSTRAINT chk_trade_parties CHECK (seller_company_id <> buyer_company_id),
    CONSTRAINT chk_trade_qty CHECK (quantity_tons > 0),
    CONSTRAINT chk_trade_price CHECK (price_per_ton > 0),
    CONSTRAINT chk_trade_total CHECK (total_amount > 0)
);

CREATE TABLE government_agencies (
    agency_id INT PRIMARY KEY AUTO_INCREMENT,
    agency_name VARCHAR(160) NOT NULL,
    department_name VARCHAR(160),
    official_email VARCHAR(150) UNIQUE,
    jurisdiction VARCHAR(120),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE government_audits (
    audit_id BIGINT PRIMARY KEY AUTO_INCREMENT,
    agency_id INT,
    entity_type ENUM('COMPANY','PROJECT','CREDIT','TRANSACTION') NOT NULL,
    entity_id BIGINT NOT NULL,
    audit_type ENUM('VERIFICATION','COMPLIANCE','FINANCIAL','RANDOM') NOT NULL,
    audit_status ENUM('SCHEDULED','IN_PROGRESS','PASSED','FAILED') NOT NULL DEFAULT 'SCHEDULED',
    findings TEXT,
    audit_date DATE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_audit_agency FOREIGN KEY (agency_id) REFERENCES government_agencies(agency_id)
);

CREATE TABLE certificates (
    certificate_id BIGINT PRIMARY KEY AUTO_INCREMENT,
    certificate_number VARCHAR(100) NOT NULL UNIQUE,
    certificate_type ENUM('PROJECT_VERIFICATION','CREDIT_ISSUANCE','COMPLIANCE') NOT NULL,
    company_id INT,
    project_id INT,
    issued_by_agency_id INT,
    issue_date DATE NOT NULL,
    expiry_date DATE,
    certificate_status ENUM('VALID','EXPIRED','REVOKED') NOT NULL DEFAULT 'VALID',
    document_url VARCHAR(500),
    CONSTRAINT fk_cert_company FOREIGN KEY (company_id) REFERENCES companies(company_id),
    CONSTRAINT fk_cert_project FOREIGN KEY (project_id) REFERENCES projects(project_id),
    CONSTRAINT fk_cert_agency FOREIGN KEY (issued_by_agency_id) REFERENCES government_agencies(agency_id),
    CONSTRAINT chk_cert_subject CHECK (company_id IS NOT NULL OR project_id IS NOT NULL),
    CONSTRAINT chk_cert_dates CHECK (expiry_date IS NULL OR expiry_date >= issue_date)
);

CREATE TABLE payments (
    payment_id BIGINT PRIMARY KEY AUTO_INCREMENT,
    transaction_id BIGINT NOT NULL UNIQUE,
    amount DECIMAL(16,2) NOT NULL,
    payment_method ENUM('BANK_TRANSFER','UPI','CARD','OTHER') NOT NULL,
    payment_status ENUM('PENDING','SUCCESS','FAILED','REFUNDED') NOT NULL DEFAULT 'PENDING',
    payment_reference VARCHAR(120) UNIQUE,
    paid_at TIMESTAMP NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_payment_trade FOREIGN KEY (transaction_id) REFERENCES transactions(transaction_id),
    CONSTRAINT chk_payment_amount CHECK (amount > 0)
);

CREATE TABLE reports (
    report_id BIGINT PRIMARY KEY AUTO_INCREMENT,
    report_name VARCHAR(180) NOT NULL,
    report_type ENUM('TRADING','COMPLIANCE','PROJECT','FINANCIAL','AUDIT') NOT NULL,
    generated_by VARCHAR(120) NOT NULL,
    report_period_start DATE,
    report_period_end DATE,
    file_path VARCHAR(500),
    generated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_report_dates CHECK (
        report_period_end IS NULL OR report_period_start IS NULL
        OR report_period_end >= report_period_start
    )
);

CREATE TABLE system_audit_log (
    log_id BIGINT PRIMARY KEY AUTO_INCREMENT,
    table_name VARCHAR(80) NOT NULL,
    record_id BIGINT NOT NULL,
    action_type VARCHAR(50) NOT NULL,
    description VARCHAR(500) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_credit_owner_status ON carbon_credits(owner_company_id, credit_status);
CREATE INDEX idx_trade_date_status ON transactions(trade_date, trade_status);
CREATE INDEX idx_project_verification ON projects(verification_status);
CREATE INDEX idx_audit_entity ON government_audits(entity_type, entity_id);
