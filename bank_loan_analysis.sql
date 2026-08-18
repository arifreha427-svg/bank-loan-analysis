-- =====================================================================
-- BANK LOAN ANALYSIS
-- Standard SQL (MySQL)
-- Author: Reha Arif
-- =====================================================================
-- Dataset assumption: one row per loan application/account, with a
-- current loan_status of 'Fully Paid', 'Charged Off', or 'Current'.
-- =====================================================================


-- =====================================================================
-- SECTION 1: TABLE CREATION
-- =====================================================================

DROP TABLE IF EXISTS loans;
CREATE TABLE loans (
    record_id            SERIAL PRIMARY KEY,                  -- surrogate key per row
    loan_id                 VARCHAR(20)     NOT NULL UNIQUE,     -- business identifier, e.g. 'LN100001'
    customer_id                VARCHAR(20)     NOT NULL,            -- customer reference (a customer may hold multiple loans)
    application_date               DATE            NOT NULL,           -- date the loan application was submitted
    funded_amount                     DECIMAL(12,2)   CHECK (funded_amount > 0),
    amount_received                       DECIMAL(12,2)   CHECK (amount_received >= 0),
    loan_status                              VARCHAR(20)     NOT NULL       -- current status of the loan
                                             CHECK (loan_status IN ('Fully Paid', 'Charged Off', 'Current')),
    term                                        INT             NOT NULL       -- loan term in months
                                                CHECK (term IN (36, 60)),
    interest_rate                                 DECIMAL(5,2)    CHECK (interest_rate BETWEEN 0 AND 40),
    purpose                                          VARCHAR(50),                  -- stated purpose of the loan
    region                                              VARCHAR(50),                  -- geographic region of the borrower
    annual_income                                          DECIMAL(12,2)   CHECK (annual_income >= 0),
    employment_length                                          VARCHAR(20),                  -- e.g. '<1 year', '10+ years'
    grade                                                          VARCHAR(2)      NOT NULL       -- credit grade
                                                                    CHECK (grade IN ('A', 'B', 'C', 'D', 'E', 'F', 'G'))
);

-- Helpful indexes for the analytical queries below
CREATE INDEX idx_loans_status      ON loans (loan_status);
CREATE INDEX idx_loans_grade       ON loans (grade);
CREATE INDEX idx_loans_region      ON loans (region);
CREATE INDEX idx_loans_purpose     ON loans (purpose);
CREATE INDEX idx_loans_app_date    ON loans (application_date);


-- =====================================================================
-- SECTION 2: DATA CLEANING QUERIES
-- =====================================================================

-- 2.1 Find rows with NULL values in key columns
SELECT *
FROM loans
WHERE funded_amount IS NULL
   OR interest_rate IS NULL
   OR annual_income IS NULL
   OR employment_length IS NULL;

-- 2.2 Fill NULL funded_amount, interest_rate, and annual_income with the
--     grade-level average (loan grade is the strongest available proxy
--     for a borrower's typical loan size, rate, and income band)
UPDATE loans l
SET funded_amount = (
    SELECT ROUND(AVG(l2.funded_amount), 2)
    FROM loans l2
    WHERE l2.grade = l.grade
      AND l2.funded_amount IS NOT NULL
)
WHERE l.funded_amount IS NULL;

UPDATE loans l
SET interest_rate = (
    SELECT ROUND(AVG(l2.interest_rate), 2)
    FROM loans l2
    WHERE l2.grade = l.grade
      AND l2.interest_rate IS NOT NULL
)
WHERE l.interest_rate IS NULL;

UPDATE loans l
SET annual_income = (
    SELECT ROUND(AVG(l2.annual_income), 2)
    FROM loans l2
    WHERE l2.grade = l.grade
      AND l2.annual_income IS NOT NULL
)
WHERE l.annual_income IS NULL;

-- 2.3 Fill NULL employment_length with 'Unknown' (a distinct category,
--     rather than guessing a tenure that cannot be reliably inferred)
UPDATE loans
SET employment_length = 'Unknown'
WHERE employment_length IS NULL;

-- 2.4 Identify duplicate loan records (same loan_id appearing more than once)
SELECT loan_id, COUNT(*) AS duplicate_count
FROM loans
GROUP BY loan_id
HAVING COUNT(*) > 1;

-- 2.5 Remove duplicate rows, keeping only the lowest record_id per loan_id
DELETE FROM loans
WHERE record_id NOT IN (
    SELECT MIN(record_id)
    FROM loans
    GROUP BY loan_id
);

-- 2.6 Identify invalid funded_amount / interest_rate values (data entry errors)
SELECT *
FROM loans
WHERE funded_amount <= 0
   OR interest_rate < 0 OR interest_rate > 40;

-- 2.7 Correct invalid values: non-positive funded amounts and out-of-range
--     interest rates are treated as unknown (NULL) so they can be
--     re-imputed using the queries in 2.2
UPDATE loans
SET funded_amount = NULL
WHERE funded_amount <= 0;

UPDATE loans
SET interest_rate = NULL
WHERE interest_rate < 0 OR interest_rate > 40;

-- 2.8 Standardize text fields (trim whitespace, consistent casing)
UPDATE loans
SET loan_status = INITCAP(TRIM(loan_status)),   
    purpose = LOWER(TRIM(purpose)),              
    region = TRIM(region);                       


-- =====================================================================
-- SECTION 3: OVERALL KPIs — TOTAL APPLICATIONS, FUNDED AMOUNT, RECEIVED AMOUNT
-- =====================================================================

SELECT
    COUNT(*)                       AS total_applications,
    SUM(funded_amount)             AS total_funded_amount,
    SUM(amount_received)           AS total_amount_received,
    ROUND(AVG(funded_amount), 2)   AS avg_funded_amount,
    ROUND(AVG(interest_rate), 2)   AS avg_interest_rate
FROM loans;


-- =====================================================================
-- SECTION 4: GOOD LOANS VS BAD LOANS CLASSIFICATION
-- =====================================================================

-- "Good loan" = Fully Paid or Current (performing as expected);
-- "Bad loan" = Charged Off (defaulted).
SELECT
    CASE
        WHEN loan_status IN ('Fully Paid', 'Current') THEN 'Good Loan'
        WHEN loan_status = 'Charged Off' THEN 'Bad Loan'
    END                             AS loan_category,
    COUNT(*)                        AS loan_count,
    SUM(funded_amount)              AS total_funded_amount,
    SUM(amount_received)            AS total_amount_received
FROM loans
GROUP BY loan_category;


-- =====================================================================
-- SECTION 5: GOOD LOAN % AND BAD LOAN % CALCULATION
-- =====================================================================

SELECT
    ROUND(100.0 * SUM(CASE WHEN loan_status IN ('Fully Paid', 'Current') THEN 1 ELSE 0 END) / COUNT(*), 2)  AS good_loan_pct,
    ROUND(100.0 * SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) / COUNT(*), 2)               AS bad_loan_pct
FROM loans;


-- =====================================================================
-- SECTION 6: MONTH-OVER-MONTH AND YEAR-OVER-YEAR APPLICATION TREND
-- =====================================================================

-- 6.1 Monthly application trend with month-over-month growth
WITH monthly_apps AS (
    SELECT
        DATE_TRUNC('month', application_date)  AS app_month,  -- MySQL: DATE_FORMAT(application_date, '%Y-%m-01')
        COUNT(*)                               AS applications,
        SUM(funded_amount)                     AS funded_amount
    FROM loans
    GROUP BY DATE_TRUNC('month', application_date)
)
SELECT
    app_month,
    applications,
    funded_amount,
    LAG(applications) OVER (ORDER BY app_month)  AS prev_month_applications,
    ROUND(
        100.0 * (applications - LAG(applications) OVER (ORDER BY app_month))
        / NULLIF(LAG(applications) OVER (ORDER BY app_month), 0),
        2
    )                                              AS mom_growth_pct
FROM monthly_apps
ORDER BY app_month;

-- 6.2 Yearly application trend with year-over-year growth
WITH yearly_apps AS (
    SELECT
        EXTRACT(YEAR FROM application_date)   AS app_year,
        COUNT(*)                              AS applications,
        SUM(funded_amount)                    AS funded_amount
    FROM loans
    GROUP BY EXTRACT(YEAR FROM application_date)
)
SELECT
    app_year,
    applications,
    funded_amount,
    LAG(applications) OVER (ORDER BY app_year)  AS prev_year_applications,
    ROUND(
        100.0 * (applications - LAG(applications) OVER (ORDER BY app_year))
        / NULLIF(LAG(applications) OVER (ORDER BY app_year), 0),
        2
    )                                             AS yoy_growth_pct
FROM yearly_apps
ORDER BY app_year;


-- =====================================================================
-- SECTION 7: REGION-WISE AND PURPOSE-WISE DISTRIBUTION AND DEFAULT RATE
-- =====================================================================

-- 7.1 By region
SELECT
    region,
    COUNT(*)                                                          AS loan_count,
    SUM(funded_amount)                                                AS total_funded_amount,
    ROUND(100.0 * SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) / COUNT(*), 2)  AS default_rate_pct
FROM loans
GROUP BY region
ORDER BY loan_count DESC;

-- 7.2 By purpose
SELECT
    purpose,
    COUNT(*)                                                          AS loan_count,
    SUM(funded_amount)                                                AS total_funded_amount,
    ROUND(100.0 * SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) / COUNT(*), 2)  AS default_rate_pct
FROM loans
GROUP BY purpose
ORDER BY loan_count DESC;


-- =====================================================================
-- SECTION 8: LOAN APPROVAL/REPAYMENT ANALYSIS BY INCOME AND EMPLOYMENT LENGTH
-- =====================================================================

-- 8.1 By income band
SELECT
    CASE
        WHEN annual_income < 40000                      THEN 'Under $40k'
        WHEN annual_income BETWEEN 40000 AND 69999.99    THEN '$40k - $70k'
        WHEN annual_income BETWEEN 70000 AND 99999.99    THEN '$70k - $100k'
        ELSE '$100k+'
    END                                                    AS income_band,
    COUNT(*)                                               AS loan_count,
    ROUND(100.0 * SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) / COUNT(*), 2)  AS default_rate_pct,
    ROUND(100.0 * SUM(CASE WHEN loan_status = 'Fully Paid' THEN 1 ELSE 0 END) / COUNT(*), 2)   AS fully_paid_rate_pct
FROM loans
GROUP BY income_band
ORDER BY MIN(annual_income);

-- 8.2 By employment length
SELECT
    employment_length,
    COUNT(*)                                                          AS loan_count,
    ROUND(AVG(annual_income), 2)                                      AS avg_income,
    ROUND(100.0 * SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) / COUNT(*), 2)  AS default_rate_pct
FROM loans
GROUP BY employment_length
ORDER BY default_rate_pct DESC;


-- =====================================================================
-- SECTION 9: AVERAGE INTEREST RATE AND FUNDED AMOUNT BY LOAN GRADE
-- =====================================================================

SELECT
    grade,
    COUNT(*)                                                          AS loan_count,
    ROUND(AVG(interest_rate), 2)                                      AS avg_interest_rate,
    ROUND(AVG(funded_amount), 2)                                      AS avg_funded_amount,
    ROUND(100.0 * SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) / COUNT(*), 2)  AS default_rate_pct
FROM loans
GROUP BY grade
ORDER BY grade;


-- =====================================================================
-- SECTION 10: SUMMARY / KPI QUERY
-- =====================================================================

-- Single summary row combining total applications, funded amount,
-- received amount, good loan %, and bad loan %.
SELECT
    COUNT(*)                                                                                     AS total_applications,
    SUM(funded_amount)                                                                            AS total_funded_amount,
    SUM(amount_received)                                                                          AS total_amount_received,
    ROUND(100.0 * SUM(CASE WHEN loan_status IN ('Fully Paid', 'Current') THEN 1 ELSE 0 END) / COUNT(*), 2)  AS good_loan_pct,
    ROUND(100.0 * SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) / COUNT(*), 2)                AS bad_loan_pct
FROM loans;

-- =====================================================================
-- END OF FILE
-- =====================================================================
