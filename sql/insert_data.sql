USE ROLE SYSADMIN;
USE WAREHOUSE VAIDYO_WH;
USE DATABASE VAIDYO_DB;
USE SCHEMA CORE;

ALTER SESSION SET TIMEZONE = 'UTC';

INSERT INTO VAIDYO_DB.CORE.DOCTORS (
    doctor_name,
    specialty,
    languages,
    consultation_fee
)
VALUES
    ('Dr. Ananya Sharma', 'General Medicine', 'English, Hindi', 25.00),
    ('Dr. Rahul Mehta', 'Dermatology', 'English, Hindi, Gujarati', 35.00),
    ('Dr. Priya Rao', 'Internal Medicine', 'English, Telugu', 40.00),
    ('Dr. Arjun Patel', 'General Medicine', 'English, Gujarati', 25.00),
    ('Dr. Neha Gupta', 'Gynecology', 'English, Hindi', 45.00),
    ('Dr. Vikram Singh', 'Dermatology', 'English, Punjabi', 35.00),
    ('Dr. Sneha Iyer', 'Pediatrics', 'English, Tamil', 30.00),
    ('Dr. Karan Shah', 'Internal Medicine', 'English, Hindi', 40.00),
    ('Dr. Meera Joshi', 'Gynecology', 'English, Marathi', 45.00),
    ('Dr. Aditya Verma', 'Pediatrics', 'English, Hindi', 30.00);

    SELECT * FROM VAIDYO_DB.CORE.DOCTORS;

INSERT INTO VAIDYO_DB.CORE.PATIENTS (
    patient_name,
    email,
    timezone
)
SELECT
    'Patient ' || n,
    'patient' || n || '@example.com',
    CASE MOD(n, 5)
        WHEN 0 THEN 'America/Los_Angeles'
        WHEN 1 THEN 'America/New_York'
        WHEN 2 THEN 'America/Chicago'
        WHEN 3 THEN 'Asia/Kolkata'
        WHEN 4 THEN 'Europe/London'
    END
FROM (
    SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS n
    FROM TABLE(GENERATOR(ROWCOUNT => 50))
);
INSERT INTO VAIDYO_DB.CORE.AVAILABILITY (
    doctor_id,
    start_time,
    end_time,
    is_available
)
WITH DAYS AS (
    SELECT
        ROW_NUMBER() OVER (ORDER BY SEQ4()) AS day_offset
    FROM TABLE(GENERATOR(ROWCOUNT => 5))
),
TIME_SLOTS AS (
    SELECT
        ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1 AS slot_offset
    FROM TABLE(GENERATOR(ROWCOUNT => 4))
),
GENERATED_SLOTS AS (
    SELECT
        d.doctor_id,
        DATEADD(
            MINUTE,
            540 + t.slot_offset * 30,
            DATEADD(
                DAY,
                dy.day_offset,
                CURRENT_DATE()
            )::TIMESTAMP_NTZ
        ) AS start_time_utc
    FROM VAIDYO_DB.CORE.DOCTORS d
    CROSS JOIN DAYS dy
    CROSS JOIN TIME_SLOTS t
    WHERE d.is_active = TRUE
)
SELECT
    doctor_id,
    start_time_utc::TIMESTAMP_TZ,
    DATEADD(MINUTE, 30, start_time_utc)::TIMESTAMP_TZ,
    TRUE
FROM GENERATED_SLOTS;

SELECT
    d.doctor_name,
    d.specialty,
    a.slot_id,
    a.start_time,
    a.end_time,
    a.is_available
FROM VAIDYO_DB.CORE.AVAILABILITY a
JOIN VAIDYO_DB.CORE.DOCTORS d
    ON a.doctor_id = d.doctor_id
ORDER BY d.doctor_name, a.start_time;

SELECT 'DOCTORS' AS table_name, COUNT(*) AS total_records
FROM VAIDYO_DB.CORE.DOCTORS

UNION ALL

SELECT 'PATIENTS', COUNT(*)
FROM VAIDYO_DB.CORE.PATIENTS

UNION ALL

SELECT 'AVAILABILITY', COUNT(*)
FROM VAIDYO_DB.CORE.AVAILABILITY

UNION ALL

SELECT 'APPOINTMENTS', COUNT(*)
FROM VAIDYO_DB.CORE.APPOINTMENTS;
