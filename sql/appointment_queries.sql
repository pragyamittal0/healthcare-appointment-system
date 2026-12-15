USE ROLE SYSADMIN;
USE WAREHOUSE VAIDYO_WH;
USE DATABASE VAIDYO_DB;
USE SCHEMA CORE;

ALTER SESSION SET TIMEZONE = 'UTC';

SELECT
    doctor_id,
    doctor_name,
    specialty,
    languages,
    consultation_fee
FROM VAIDYO_DB.CORE.DOCTORS
WHERE specialty = 'General Medicine'
    AND is_active = TRUE
ORDER BY consultation_fee;

SELECT
    doctor_id,
    doctor_name,
    specialty,
    languages,
    consultation_fee
FROM VAIDYO_DB.CORE.DOCTORS
WHERE languages ILIKE '%Hindi%'
    AND is_active = TRUE
    ORDER BY consultation_fee;

SELECT
    a.slot_id,
    d.doctor_id,
    d.doctor_name,
    d.specialty,
    a.start_time,
    a.end_time,
    d.consultation_fee
FROM VAIDYO_DB.CORE.AVAILABILITY a
JOIN VAIDYO_DB.CORE.DOCTORS d
    ON a.doctor_id = d.doctor_id
WHERE a.is_available = TRUE
    AND d.is_active = TRUE
    AND a.start_time > CURRENT_TIMESTAMP()
ORDER BY a.start_time, d.doctor_name;

SELECT
    a.slot_id,
    d.doctor_name,
    a.start_time AS utc_time,
    CONVERT_TIMEZONE(
        'America/Los_Angeles',
        a.start_time
    ) AS california_time,
    CONVERT_TIMEZONE(
        'Asia/Kolkata',
        a.start_time
    ) AS india_time
FROM VAIDYO_DB.CORE.AVAILABILITY a
JOIN VAIDYO_DB.CORE.DOCTORS d
    ON a.doctor_id = d.doctor_id
WHERE a.is_available = TRUE
ORDER BY a.start_time;

CREATE OR REPLACE PROCEDURE VAIDYO_DB.CORE.BOOK_APPOINTMENT(
    P_PATIENT_ID INT,
    P_SLOT_ID INT
)
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS CALLER
AS
$$
DECLARE
    patient_count INT;
    updated_rows INT;
BEGIN
    SELECT COUNT(*)
    INTO :patient_count
    FROM VAIDYO_DB.CORE.PATIENTS
    WHERE patient_id = :P_PATIENT_ID;

    IF (patient_count != 1) THEN
        RETURN 'Invalid patient ID';
    END IF;

    BEGIN TRANSACTION;

    UPDATE VAIDYO_DB.CORE.AVAILABILITY
    SET is_available = FALSE
    WHERE slot_id = :P_SLOT_ID
        AND is_available = TRUE
        AND start_time > CURRENT_TIMESTAMP()
        AND doctor_id IN (
            SELECT doctor_id
            FROM VAIDYO_DB.CORE.DOCTORS
            WHERE is_active = TRUE
        );

    updated_rows := SQLROWCOUNT;

    IF (updated_rows != 1) THEN
        ROLLBACK;
        RETURN 'Appointment slot is unavailable';
    END IF;

    INSERT INTO VAIDYO_DB.CORE.APPOINTMENTS (
        patient_id,
        slot_id,
        status
    )
    VALUES (
        :P_PATIENT_ID,
        :P_SLOT_ID,
        'BOOKED'
    );

    COMMIT;

    RETURN 'Appointment booked successfully';

EXCEPTION
    WHEN OTHER THEN
        ROLLBACK;
        RAISE;
END;
$$;

SELECT patient_id, patient_name
FROM VAIDYO_DB.CORE.PATIENTS
ORDER BY patient_id
LIMIT 5;

SELECT slot_id, doctor_id, start_time
FROM VAIDYO_DB.CORE.AVAILABILITY
WHERE is_available = TRUE
    AND start_time > CURRENT_TIMESTAMP()
ORDER BY slot_id
LIMIT 5;

CALL VAIDYO_DB.CORE.BOOK_APPOINTMENT(1, 1);
CALL VAIDYO_DB.CORE.BOOK_APPOINTMENT(2, 1);

CREATE OR REPLACE PROCEDURE VAIDYO_DB.CORE.CANCEL_APPOINTMENT(
    P_APPOINTMENT_ID INT
)
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS CALLER
AS
$$
DECLARE
    updated_rows INT;
    selected_slot_id INT;
BEGIN
    BEGIN TRANSACTION;

    UPDATE VAIDYO_DB.CORE.APPOINTMENTS
    SET
        status = 'CANCELLED',
        cancelled_at = CURRENT_TIMESTAMP()
    WHERE appointment_id = :P_APPOINTMENT_ID
        AND status = 'BOOKED'
        AND slot_id IN (
            SELECT slot_id
            FROM VAIDYO_DB.CORE.AVAILABILITY
            WHERE start_time > CURRENT_TIMESTAMP()
        );

    updated_rows := SQLROWCOUNT;

    IF (updated_rows != 1) THEN
        ROLLBACK;
        RETURN 'Appointment cannot be cancelled';
    END IF;

    SELECT slot_id
    INTO :selected_slot_id
    FROM VAIDYO_DB.CORE.APPOINTMENTS
    WHERE appointment_id = :P_APPOINTMENT_ID;

    UPDATE VAIDYO_DB.CORE.AVAILABILITY
    SET is_available = TRUE
    WHERE slot_id = :selected_slot_id;

    updated_rows := SQLROWCOUNT;

    IF (updated_rows != 1) THEN
        ROLLBACK;
        RETURN 'Unable to release appointment slot';
    END IF;

    COMMIT;

    RETURN 'Appointment cancelled successfully';

EXCEPTION
    WHEN OTHER THEN
        ROLLBACK;
        RAISE;
END;
$$;

SELECT *
FROM VAIDYO_DB.CORE.APPOINTMENTS
WHERE status = 'BOOKED';

CALL VAIDYO_DB.CORE.CANCEL_APPOINTMENT(1);

SELECT *
FROM VAIDYO_DB.CORE.APPOINTMENTS
WHERE appointment_id = 1;

SELECT *
FROM VAIDYO_DB.CORE.AVAILABILITY
WHERE slot_id = 1;

CREATE OR REPLACE VIEW VAIDYO_DB.CORE.APPOINTMENT_DETAILS AS
SELECT
    ap.appointment_id,
    p.patient_id,
    p.patient_name,
    d.doctor_id,
    d.doctor_name,
    d.specialty,
    a.slot_id,
    a.start_time,
    a.end_time,
    CONVERT_TIMEZONE(
        p.timezone,
        a.start_time
    ) AS patient_local_time,
    d.consultation_fee,
    ap.status,
    ap.booked_at,
    ap.cancelled_at
FROM VAIDYO_DB.CORE.APPOINTMENTS ap
JOIN VAIDYO_DB.CORE.PATIENTS p
    ON ap.patient_id = p.patient_id
JOIN VAIDYO_DB.CORE.AVAILABILITY a
    ON ap.slot_id = a.slot_id
JOIN VAIDYO_DB.CORE.DOCTORS d
    ON a.doctor_id = d.doctor_id;

SELECT * FROM VAIDYO_DB.CORE.APPOINTMENT_DETAILS;
