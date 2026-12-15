
# Healthcare Appointment Scheduling & Analytics

healthcare appointment scheduling and operational analytics prototype built with Snowflake, Snowpark, Python and Streamlit. It demonstrates how a cloud data platform can support doctor discovery, appointment management and healthcare reporting using synthetic data.

## Features

- Doctor discovery by medical specialty and preferred language.
- Appointment availability and booking with patient-local time zones.
- Appointment history and cancellation.
- Transactional booking and cancellation stored procedures.
- Operational KPIs, appointment trends, specialty demand and doctor utilization.
- Session-level query caching and cache invalidation after mutations.
- Snowflake warehouse auto-suspension and resource monitoring.

## Technology stack

| Layer | Technology |
| --- | --- |
| Data platform | Snowflake |
| Database logic | SQL, Snowflake Scripting |
| Python integration | Snowpark Python |
| Frontend | Streamlit, HTML, CSS |
| Data processing | pandas |
| Visualization | Streamlit charts |

## Architecture

```mermaid
flowchart TD
    U[Demo user] --> S[Streamlit in Snowflake]
    S --> P[Snowpark Python]
    P --> C[CORE schema]
    P --> A[ANALYTICS schema]
    C --> D[Doctors and patients]
    C --> V[Availability and appointments]
    P --> B[Booking and cancellation procedures]
    B --> V
    C --> A
    A --> K[Operational dashboards]
    W[Snowflake warehouse] -. Compute .-> P
```

## Data model

```mermaid
erDiagram
    DOCTORS ||--o{ AVAILABILITY : offers
    PATIENTS ||--o{ APPOINTMENTS : books
    AVAILABILITY ||--o{ APPOINTMENTS : records
```

A slot may have multiple historical appointment records after cancellation and rebooking. The booking procedure checks current availability before inserting a booking. Standard Snowflake table primary and foreign key constraints are informational, not enforced.

## Repository structure

```text
vaidyo-snowflake-healthcare/
├── sql/
│   ├── 01_setup.sql
│   ├── 02_create_tables.sql
│   ├── 03_insert_data.sql
│   ├── 04_appointment_queries.sql
│   └── 05_analytics.sql
├── app/
│   └── streamlit_app.py
├── screenshots/
├── requirements.txt
├── .gitignore
└── README.md
```

## Snowflake setup

1. Create or use a Snowflake account with the appropriate administrative and development privileges.
2. Execute the SQL scripts in numerical order. Review resource-monitor and warehouse settings before running the setup script.
3. Create a Streamlit in Snowflake application using the warehouse runtime, `VAIDYO_DB.CORE` and `VAIDYO_WH` (or update the configuration to match your environment).
4. Copy `app/streamlit_app.py` into the application editor.
5. Ensure Streamlit, pandas and snowflake-snowpark-python are available in the application environment.
6. Run the application and verify booking, cancellation and both analytics sections.

The app uses `get_active_session()` and is designed for Streamlit in Snowflake; it is not configured for standalone local execution.

## Analytics

| View | Purpose |
| --- | --- |
| APPOINTMENT_KPIS | Appointment counts, cancellation and no-show rates |
| DAILY_APPOINTMENTS | Daily appointment trends |
| SPECIALTY_PERFORMANCE | Appointment demand by specialty |
| DOCTOR_UTILIZATION | Historical slot utilization |

Revenue and patient-behavior dashboards are intentionally excluded from the current UI.

## Cost optimization

- X-Small warehouse with 60-second auto-suspend and auto-resume.
- Monthly warehouse resource monitor configured in the setup workflow.
- Five-minute session-level query cache, cleared after booking or cancellation.
- Analytics queries execute for the selected section only.
- Standard views avoid scheduled refresh compute.

Actual credit usage depends on workload. Resource monitors do not cap every type of Snowflake charge.

## Screenshots

Screenshots of the homepage, doctor discovery, appointment history and analytics dashboard here after verifying the application.
<img width="1069" height="631" alt="find_doctor" src="https://github.com/user-attachments/assets/58d9381f-13e3-4afd-b92e-9d00d9786ce2" />
<img width="1069" height="632" alt="my_appointments" src="https://github.com/user-attachments/assets/40412008-34e3-4270-8faf-5df25604d6e0" />
<img width="1102" height="420" alt="data overview" src="https://github.com/user-attachments/assets/00fc7e27-4b84-4367-83cc-cd066d50b6d8" />
<img width="1113" height="694" alt="trends" src="https://github.com/user-attachments/assets/1f44b57c-5d3a-4c6f-b94b-66a5d460e6f6" />
<img width="1337" height="649" alt="main_page" src="https://github.com/user-attachments/assets/45d00c2c-cd31-4723-ad7b-7dadc295fbde" />
<img width="1350" height="705" alt="first_page" src="https://github.com/user-attachments/assets/f046e3e9-2cf2-4457-8617-e1b96c274155" />


## Limitations and future work

This is a synthetic-data prototype, not a production healthcare service. It does not implement patient authentication, authorization, payments, telemedicine, or verified regulatory compliance. Production use would require stronger concurrency guarantees, security and privacy controls, audit logging, and comprehensive testing. Future appointment slots may need regeneration as demo dates expire.

Potential extensions include authenticated patient and provider portals, multilingual interfaces, appointment reminders and AI-assisted navigation.

## Author

Pragya Mittal

Built as an end-to-end cloud data engineering and healthcare analytics project.
