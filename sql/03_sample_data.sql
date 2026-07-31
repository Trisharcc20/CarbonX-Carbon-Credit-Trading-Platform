USE carbon_credit_platform;

INSERT INTO companies
(company_name, registration_number, company_type, email, phone)
VALUES
('GreenEarth Projects Pvt Ltd', 'CIN-GEP-1001', 'PROJECT_DEVELOPER', 'contact@greenearth.example', '9000000001'),
('EcoTrade Industries Ltd', 'CIN-ETI-1002', 'BOTH', 'trade@ecotrade.example', '9000000002'),
('Urban Manufacturing Ltd', 'CIN-UML-1003', 'BUYER', 'sustainability@urbanmfg.example', '9000000003'),
('CleanFuture Energy Ltd', 'CIN-CFE-1004', 'PROJECT_DEVELOPER', 'projects@cleanfuture.example', '9000000004');

INSERT INTO government_agencies
(agency_name, department_name, official_email, jurisdiction)
VALUES
('National Carbon Registry Authority', 'Climate Markets Division', 'registry@ncr.example', 'India'),
('State Environmental Audit Board', 'Project Verification Unit', 'audit@seab.example', 'West Bengal');

INSERT INTO projects
(developer_company_id, project_name, project_type, location,
 estimated_reduction_tons, verification_status, start_date, end_date)
VALUES
(1, 'Sundarbans Mangrove Restoration', 'REFORESTATION', 'West Bengal, India',
 12000.00, 'VERIFIED', '2025-01-01', '2030-12-31'),
(4, 'Eastern Solar Transition Project', 'RENEWABLE_ENERGY', 'Odisha, India',
 18000.00, 'VERIFIED', '2025-04-01', '2032-03-31'),
(1, 'Kolkata Organic Waste Methane Capture', 'METHANE_CAPTURE', 'Kolkata, India',
 7500.00, 'PENDING', '2026-01-01', '2031-12-31');

INSERT INTO carbon_credits
(project_id, owner_company_id, serial_number, vintage_year,
 total_tons, available_tons, price_per_ton)
VALUES
(1, 1, 'IND-WB-MANGROVE-2025-0001', 2025, 5000.00, 5000.00, 850.00),
(2, 4, 'IND-OD-SOLAR-2025-0001', 2025, 8000.00, 8000.00, 720.00);

INSERT INTO certificates
(certificate_number, certificate_type, company_id, project_id,
 issued_by_agency_id, issue_date, expiry_date, certificate_status)
VALUES
('CERT-PV-2025-001', 'PROJECT_VERIFICATION', 1, 1, 1, '2025-12-10', '2030-12-09', 'VALID'),
('CERT-PV-2025-002', 'PROJECT_VERIFICATION', 4, 2, 1, '2025-12-20', '2030-12-19', 'VALID');

INSERT INTO government_audits
(agency_id, entity_type, entity_id, audit_type, audit_status, findings, audit_date)
VALUES
(1, 'PROJECT', 1, 'VERIFICATION', 'PASSED', 'Satellite and field evidence validated.', '2025-12-10'),
(1, 'PROJECT', 2, 'VERIFICATION', 'PASSED', 'Generation and grid-displacement records validated.', '2025-12-20');
