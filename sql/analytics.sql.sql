USE ROLE SYSADMIN;
USE WAREHOUSE VAIDYO_WH;
USE DATABASE VAIDYO_DB;
USE SCHEMA ANALYTICS;

ALTER SESSION SET TIMEZONE = 'UTC';

INSERT INTO VAIDYO_DB.CORE.AVAILABILITY (
    doctor_id,
    start_time,
    end_time,
    is_available
)
WITH DAYS AS (
    SELECT
        ROW_NUMBER() OVER (ORDER BY SEQ4()) AS day_offset
    FROM TABLE(GENERATOR(ROWCOUNT => 30))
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
                -dy.day_offset,
                CURRENT_DATE()
            )::TIMESTAMP_NTZ
        ) AS start_time_utc
    FROM VAIDYO_DB.CORE.DOCTORS d
    CROSS JOIN DAYS dy
    CROSS JOIN TIME_SLOTS t
)
SELECT
    doctor_id,
    start_time_utc::TIMESTAMP_TZ,
    DATEADD(MINUTE, 30, start_time_utc)::TIMESTAMP_TZ,
    TRUE
FROM GENERATED_SLOTS;

INSERT INTO VAIDYO_DB.CORE.APPOINTMENTS (
    patient_id,
    slot_id,
    status,
    booked_at,
    cancelled_at
)
WITH PATIENT_LIST AS (
    SELECT
        patient_id,
        ROW_NUMBER() OVER (
            ORDER BY patient_id
        ) AS patient_num
    FROM VAIDYO_DB.CORE.PATIENTS
),
PATIENT_COUNT AS (
    SELECT COUNT(*) AS total
    FROM PATIENT_LIST
),
SAMPLED_SLOTS AS (
    SELECT
        a.slot_id,
        a.start_time,
        UNIFORM(1, 100, RANDOM()) AS booking_chance,
        UNIFORM(1, 100, RANDOM()) AS status_chance,
        UNIFORM(1, 7, RANDOM()) AS lead_days,
        UNIFORM(0, 999999, RANDOM()) AS patient_seed
    FROM VAIDYO_DB.CORE.AVAILABILITY a
    WHERE a.start_time < CURRENT_TIMESTAMP()
      AND NOT EXISTS (
          SELECT 1
          FROM VAIDYO_DB.CORE.APPOINTMENTS ap
          WHERE ap.slot_id = a.slot_id
      )
),
CLASSIFIED AS (
    SELECT
        *,
        CASE
            WHEN status_chance <= 75 THEN 'COMPLETED'
            WHEN status_chance <= 90 THEN 'CANCELLED'
            ELSE 'NO_SHOW'
        END AS appointment_status
    FROM SAMPLED_SLOTS
    WHERE booking_chance <= 75
)
SELECT
    p.patient_id,
    s.slot_id,
    s.appointment_status,
    DATEADD(DAY, -s.lead_days, s.start_time)::TIMESTAMP_LTZ,
    CASE
        WHEN s.appointment_status = 'CANCELLED'
        THEN DATEADD(HOUR, -2, s.start_time)::TIMESTAMP_LTZ
        ELSE NULL
    END
FROM CLASSIFIED s
CROSS JOIN PATIENT_COUNT pc
JOIN PATIENT_LIST p
    ON p.patient_num =
        MOD(s.patient_seed, pc.total) + 1;

INSERT INTO VAIDYO_DB.CORE.AVAILABILITY (
    doctor_id,
    start_time,
    end_time,
    is_available
)
WITH DAYS AS (
    SELECT
        ROW_NUMBER() OVER (ORDER BY SEQ4()) AS day_offset
    FROM TABLE(GENERATOR(ROWCOUNT => 30))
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
                -dy.day_offset,
                CURRENT_DATE()
            )::TIMESTAMP_NTZ
        ) AS start_time_utc
    FROM VAIDYO_DB.CORE.DOCTORS d
    CROSS JOIN DAYS dy
    CROSS JOIN TIME_SLOTS t
)
SELECT
    doctor_id,
    start_time_utc::TIMESTAMP_TZ,
    DATEADD(MINUTE, 30, start_time_utc)::TIMESTAMP_TZ,
    TRUE
FROM GENERATED_SLOTS;

INSERT INTO VAIDYO_DB.CORE.APPOINTMENTS (
    patient_id,
    slot_id,
    status,
    booked_at,
    cancelled_at
)
WITH PATIENT_LIST AS (
    SELECT
        patient_id,
        ROW_NUMBER() OVER (
            ORDER BY patient_id
        ) AS patient_num
    FROM VAIDYO_DB.CORE.PATIENTS
),
PATIENT_COUNT AS (
    SELECT COUNT(*) AS total
    FROM PATIENT_LIST
),
SAMPLED_SLOTS AS (
    SELECT
        a.slot_id,
        a.start_time,
        UNIFORM(1, 100, RANDOM()) AS booking_chance,
        UNIFORM(1, 100, RANDOM()) AS status_chance,
        UNIFORM(1, 7, RANDOM()) AS lead_days,
        UNIFORM(0, 999999, RANDOM()) AS patient_seed
    FROM VAIDYO_DB.CORE.AVAILABILITY a
    WHERE a.start_time < CURRENT_TIMESTAMP()
      AND NOT EXISTS (
          SELECT 1
          FROM VAIDYO_DB.CORE.APPOINTMENTS ap
          WHERE ap.slot_id = a.slot_id
      )
),
CLASSIFIED AS (
    SELECT
        *,
        CASE
            WHEN status_chance <= 75 THEN 'COMPLETED'
            WHEN status_chance <= 90 THEN 'CANCELLED'
            ELSE 'NO_SHOW'
        END AS appointment_status
    FROM SAMPLED_SLOTS
    WHERE booking_chance <= 75
)
SELECT
    p.patient_id,
    s.slot_id,
    s.appointment_status,
    DATEADD(DAY, -s.lead_days, s.start_time)::TIMESTAMP_LTZ,
    CASE
        WHEN s.appointment_status = 'CANCELLED'
        THEN DATEADD(HOUR, -2, s.start_time)::TIMESTAMP_LTZ
        ELSE NULL
    END
FROM CLASSIFIED s
CROSS JOIN PATIENT_COUNT pc
JOIN PATIENT_LIST p
    ON p.patient_num =
        MOD(s.patient_seed, pc.total) + 1;

UPDATE VAIDYO_DB.CORE.AVAILABILITY
SET is_available = FALSE
WHERE slot_id IN (
    SELECT slot_id
    FROM VAIDYO_DB.CORE.APPOINTMENTS
    WHERE status IN (
        'BOOKED',
        'COMPLETED',
        'NO_SHOW'
    )
);

SELECT
    status,
    COUNT(*) AS total
FROM VAIDYO_DB.CORE.APPOINTMENTS
GROUP BY status;

CREATE SCHEMA IF NOT EXISTS VAIDYO_DB.ANALYTICS;

CREATE OR REPLACE VIEW VAIDYO_DB.ANALYTICS.APPOINTMENT_KPIS AS
SELECT
    COUNT(*) AS total_appointments,

    COUNT(CASE
        WHEN status = 'BOOKED' THEN 1
    END) AS booked_appointments,

    COUNT(CASE
        WHEN status = 'COMPLETED' THEN 1
    END) AS completed_appointments,

    COUNT(CASE
        WHEN status = 'CANCELLED' THEN 1
    END) AS cancelled_appointments,

    COUNT(CASE
        WHEN status = 'NO_SHOW' THEN 1
    END) AS no_show_appointments,

    ROUND(
        100.0 * COUNT(CASE
            WHEN status = 'CANCELLED' THEN 1
        END) / NULLIF(COUNT(*), 0),
        2
    ) AS cancellation_rate,

    ROUND(
        100.0 * COUNT(CASE
            WHEN status = 'NO_SHOW' THEN 1
        END) / NULLIF(
            COUNT(CASE
                WHEN status IN ('COMPLETED', 'NO_SHOW')
                THEN 1
            END), 0
        ),
        2
    ) AS no_show_rate,

    COALESCE(SUM(CASE
        WHEN status = 'COMPLETED'
        THEN consultation_fee
        ELSE 0
    END), 0) AS estimated_revenue

FROM VAIDYO_DB.CORE.APPOINTMENT_DETAILS;

SELECT * FROM VAIDYO_DB.ANALYTICS.APPOINTMENT_KPIS;

CREATE OR REPLACE VIEW VAIDYO_DB.ANALYTICS.DAILY_APPOINTMENTS AS
SELECT
    TO_DATE(
        CONVERT_TIMEZONE('UTC', start_time)
    ) AS appointment_date,

    COUNT(*) AS total_appointments,

    COUNT(CASE
        WHEN status = 'COMPLETED' THEN 1
    END) AS completed,

    COUNT(CASE
        WHEN status = 'CANCELLED' THEN 1
    END) AS cancelled,

    COUNT(CASE
        WHEN status = 'NO_SHOW' THEN 1
    END) AS no_show,

    COUNT(CASE
        WHEN status = 'BOOKED' THEN 1
    END) AS booked

FROM VAIDYO_DB.CORE.APPOINTMENT_DETAILS
GROUP BY 1;

CREATE OR REPLACE VIEW VAIDYO_DB.ANALYTICS.SPECIALTY_PERFORMANCE AS
SELECT
    specialty,

    COUNT(DISTINCT doctor_id) AS doctors_with_appointments,

    COUNT(*) AS total_appointments,

    COUNT(CASE
        WHEN status = 'COMPLETED' THEN 1
    END) AS completed_appointments,

    COUNT(CASE
        WHEN status = 'CANCELLED' THEN 1
    END) AS cancelled_appointments,

    COUNT(CASE
        WHEN status = 'NO_SHOW' THEN 1
    END) AS no_show_appointments,

    SUM(CASE
        WHEN status = 'COMPLETED'
        THEN consultation_fee
        ELSE 0
    END) AS estimated_revenue

FROM VAIDYO_DB.CORE.APPOINTMENT_DETAILS
GROUP BY specialty;

CREATE OR REPLACE VIEW VAIDYO_DB.ANALYTICS.DOCTOR_UTILIZATION AS
SELECT
    d.doctor_id,
    d.doctor_name,
    d.specialty,

    COUNT(DISTINCT a.slot_id) AS total_slots,

    COUNT(DISTINCT CASE
        WHEN ap.status IN ('COMPLETED', 'NO_SHOW')
        THEN a.slot_id
    END) AS utilized_slots,

    COUNT(DISTINCT CASE
        WHEN ap.status = 'COMPLETED'
        THEN a.slot_id
    END) AS completed_slots,

    ROUND(
        100.0 * COUNT(DISTINCT CASE
            WHEN ap.status IN ('COMPLETED', 'NO_SHOW')
            THEN a.slot_id
        END) / NULLIF(
            COUNT(DISTINCT a.slot_id), 0
        ),
        2
    ) AS utilization_rate

FROM VAIDYO_DB.CORE.DOCTORS d

LEFT JOIN VAIDYO_DB.CORE.AVAILABILITY a
    ON d.doctor_id = a.doctor_id
    AND a.end_time <= CURRENT_TIMESTAMP()

LEFT JOIN VAIDYO_DB.CORE.APPOINTMENTS ap
    ON a.slot_id = ap.slot_id

GROUP BY
    d.doctor_id,
    d.doctor_name,
    d.specialty;

CREATE OR REPLACE VIEW VAIDYO_DB.ANALYTICS.PEAK_HOURS AS
SELECT
    DAYNAME(
        CONVERT_TIMEZONE('UTC', start_time)
    ) AS day_of_week,

    DAYOFWEEKISO(
        CONVERT_TIMEZONE('UTC', start_time)
    ) AS day_number,

    HOUR(
        CONVERT_TIMEZONE('UTC', start_time)
    ) AS appointment_hour,

    COUNT(*) AS total_appointments

FROM VAIDYO_DB.CORE.APPOINTMENT_DETAILS
WHERE status != 'CANCELLED'
GROUP BY 1, 2, 3;

CREATE OR REPLACE VIEW VAIDYO_DB.ANALYTICS.BOOKING_LEAD_TIME AS
SELECT
    specialty,

    COUNT(*) AS total_appointments,

    ROUND(
        AVG(
            DATEDIFF(
                HOUR,
                booked_at,
                start_time
            ) / 24.0
        ), 2
    ) AS avg_lead_days,

    ROUND(
        MEDIAN(
            DATEDIFF(
                HOUR,
                booked_at,
                start_time
            ) / 24.0
        ), 2
    ) AS median_lead_days

FROM VAIDYO_DB.CORE.APPOINTMENT_DETAILS
WHERE status != 'CANCELLED'
    AND start_time >= booked_at
GROUP BY specialty;

CREATE OR REPLACE VIEW VAIDYO_DB.ANALYTICS.DAILY_REVENUE AS
SELECT
    TO_DATE(
        CONVERT_TIMEZONE('UTC', start_time)
    ) AS consultation_date,

    COUNT(*) AS completed_consultations,

    SUM(consultation_fee) AS estimated_revenue,

    ROUND(AVG(consultation_fee), 2)
        AS average_consultation_value

FROM VAIDYO_DB.CORE.APPOINTMENT_DETAILS
WHERE status = 'COMPLETED'
GROUP BY 1;

SHOW VIEWS IN SCHEMA VAIDYO_DB.ANALYTICS;
