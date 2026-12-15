
import html
import time
import pandas as pd
import streamlit as st
from snowflake.snowpark.context import get_active_session


# ==================================================
# 1. APPLICATION CONFIGURATION
# ==================================================

st.set_page_config(
    page_title="Demo Healthcare",
    page_icon="🩺",
    layout="wide"
)

session = get_active_session()

CORE = "VAIDYO_DB.CORE"
ANALYTICS = "VAIDYO_DB.ANALYTICS"


# ==================================================
# 2. CUSTOM UI STYLING
# ==================================================

st.markdown("""
<style>

.stApp {
    background: #f5faf8;
    color: #173d37;
}

[data-testid="stSidebar"] {
    background: #e8f4ef;
}

[data-testid="stMetric"] {
    background: white;
    border: 1px solid #dcebe5;
    border-radius: 16px;
    padding: 18px;
}

.stButton button {
    border-radius: 10px;
    min-height: 42px;
}

.stButton button[kind="primary"] {
    background: #087f75;
    color: white;
    border-color: #087f75;
}

.hero {
    background: linear-gradient(
        120deg, #dff3eb, #f1faf6
    );
    padding: 32px;
    border-radius: 20px;
    margin-bottom: 20px;
    color: #173d37;
}

.hero h1 {
    color: #173d37;
    margin: 8px 0;
    font-size: 2.4rem;
}

.eyebrow {
    color: #087f75;
    font-weight: 700;
    letter-spacing: 1.5px;
    font-size: 12px;
}

.profile {
    background: white;
    color: #173d37;
    border: 1px solid #dcebe5;
    border-radius: 14px;
    padding: 20px;
    margin-bottom: 10px;
}

.profile h3 {
    margin: 0 0 8px 0;
    color: #173d37;
    font-size: 20px;
}

.profile p {
    margin: 5px 0;
}

.muted {
    color: #52736b;
    font-size: 14px;
}

.fee {
    color: #087f75;
    font-size: 20px;
    font-weight: 700;
}

.status {
    display: inline-block;
    padding: 5px 12px;
    border-radius: 20px;
    font-size: 12px;
    font-weight: 600;
}

.status-booked {
    background: #e0f2fe;
    color: #0369a1;
}

.status-completed {
    background: #dcfce7;
    color: #166534;
}

.status-cancelled {
    background: #fee2e2;
    color: #991b1b;
}

.status-no-show {
    background: #fef3c7;
    color: #92400e;
}

</style>
""", unsafe_allow_html=True)


# ==================================================
# 3. DATABASE HELPER FUNCTIONS
# ==================================================

# Session-level caching for 5 minutes.
# Reduces unnecessary Snowflake queries.

def query(sql, params=()):

    cache = st.session_state.setdefault(
        "query_cache", {}
    )

    key = (sql, tuple(params))
    now = time.monotonic()

    if (
        key not in cache
        or now - cache[key][0] >= 300
    ):

        cache[key] = (
            now,
            session.sql(
                sql,
                params=list(params)
            ).to_pandas()
        )

    return cache[key][1].copy()


def mutate(sql, params, expected):

    try:

        result = str(
            session.sql(
                sql,
                params=list(params)
            ).collect()[0][0]
        )

        st.session_state["notice"] = (
            result == expected,
            result
        )

    except Exception as exc:

        st.session_state["notice"] = (
            False,
            str(exc)
        )

    finally:

        # Clear cache after database changes.
        st.session_state["query_cache"] = {}

    st.rerun()


def money(value):

    if pd.isna(value):
        return "N/A"

    return f"${float(value):,.2f}"


def percent(value):

    if pd.isna(value):
        return "N/A"

    return f"{float(value):.1f}%"


def number(value):

    if pd.isna(value):
        return "0"

    return f"{int(value):,}"


def esc(value):

    return html.escape(str(value))


def navigate(page):

    st.session_state["page"] = page


def render_html(content):

    # Remove surrounding whitespace to prevent
    # Markdown from interpreting HTML as code.

    st.markdown(
        content.strip(),
        unsafe_allow_html=True
    )


# ==================================================
# 4. SIDEBAR NAVIGATION
# ==================================================

st.session_state.setdefault("page", "Home")

with st.sidebar:

    st.title("🩺 Demo Healthcare")

    st.caption(
        "Far from home, never far from healthcare."
    )

    navigation = [
        ("Home", "🏠"),
        ("Book Appointment", "📅"),
        ("My Appointments", "📋"),
        ("Healthcare Analytics", "📊")
    ]

    for name, icon in navigation:

        st.button(
            f"{icon}  {name}",
            key="nav_" + name,
            use_container_width=True,
            type=(
                "primary"
                if st.session_state.page == name
                else "secondary"
            ),
            on_click=navigate,
            args=(name,)
        )

    st.divider()

    # Retrieve demo patients.

    patients = query(f"""
        SELECT
            patient_id,
            patient_name,
            timezone
        FROM {CORE}.PATIENTS
        ORDER BY patient_id
    """)

    if patients.empty:

        st.error("No demo patients found.")
        st.stop()

    names = {
        int(row.PATIENT_ID): row.PATIENT_NAME
        for row in patients.itertuples()
    }

    patient_id = st.selectbox(
        "Demo patient",
        list(names),
        format_func=lambda x:
            f"{names[x]} (ID: {x})"
    )

    patient = patients.loc[
        patients.PATIENT_ID == patient_id
    ].iloc[0]

    tz = str(patient.TIMEZONE)

    st.caption(f"🌐 Time zone: {tz}")

    if st.button(
        "🔄 Refresh data",
        use_container_width=True
    ):

        st.session_state["query_cache"] = {}
        st.rerun()

    st.info(
        "Demo only. All patient and doctor "
        "records are fictional."
    )


page = st.session_state.page


# Display booking or cancellation messages.

if "notice" in st.session_state:

    ok, message = st.session_state.pop("notice")

    if ok:
        st.success(message)
    else:
        st.warning(message)


# ==================================================
# 5. HOME PAGE
# ==================================================

if page == "Home":

    # Fixed HTML hero section.

    render_html(
        '<div class="hero">'
        '<div class="eyebrow">'
        'HEALTHCARE WITHOUT BORDERS'
        '</div>'
        '<h1>Your health. Your time. Your choice.</h1>'
        '<p>Find the right doctor and manage your '
        'healthcare journey from anywhere.</p>'
        '</div>'
    )

    col1, col2 = st.columns(2)

    col1.button(
        "Find a doctor",
        type="primary",
        use_container_width=True,
        on_click=navigate,
        args=("Book Appointment",)
    )

    col2.button(
        "My appointments",
        use_container_width=True,
        on_click=navigate,
        args=("My Appointments",)
    )

    st.write("")

    # Overview metrics.

    kpi = query(f"""
        SELECT

            (
                SELECT COUNT(*)
                FROM {CORE}.DOCTORS
                WHERE is_active
            ) AS doctors,

            (
                SELECT COUNT(DISTINCT specialty)
                FROM {CORE}.DOCTORS
                WHERE is_active
            ) AS specialties,

            (
                SELECT COUNT(*)
                FROM {CORE}.PATIENTS
            ) AS patients,

            (
                SELECT COUNT(*)
                FROM {CORE}.APPOINTMENTS
            ) AS appointments

    """).iloc[0]

    labels = [
        "Doctors",
        "Specialties",
        "Patients",
        "Appointments"
    ]

    for col, label in zip(
        st.columns(4),
        labels
    ):

        col.metric(
            label,
            number(kpi[label.upper()])
        )

    st.write("")

    st.subheader("How can we help you today?")

    services = [

        (
            "Find a doctor",
            "Search by specialty and language.",
            "Book Appointment"
        ),

        (
            "Manage appointments",
            "View or cancel your bookings.",
            "My Appointments"
        ),

        (
            "Healthcare insights",
            "Explore operational performance.",
            "Healthcare Analytics"
        )
    ]

    # Fixed homepage service cards.

    for col, (title, description, target) in zip(
        st.columns(3),
        services
    ):

        with col:

            render_html(
                f'<div class="profile">'
                f'<h3>{esc(title)}</h3>'
                f'<p>{esc(description)}</p>'
                f'</div>'
            )

            st.button(
                "Explore " + title,
                key="home_" + target,
                use_container_width=True,
                on_click=navigate,
                args=(target,)
            )


# ==================================================
# 6. BOOK APPOINTMENT PAGE
# ==================================================

elif page == "Book Appointment":

    st.title("Find your doctor")

    st.caption(
        f"Booking for {names[patient_id]} · {tz}"
    )

    # Retrieve all active doctors.

    doctors = query(f"""
        SELECT
            doctor_id,
            doctor_name,
            specialty,
            languages,
            consultation_fee
        FROM {CORE}.DOCTORS
        WHERE is_active
        ORDER BY doctor_name
    """)

    col1, col2 = st.columns(2)

    specialties = sorted(
        doctors.SPECIALTY.dropna().unique().tolist()
    )

    specialty = col1.selectbox(
        "Medical specialty",
        ["All"] + specialties
    )

    languages = sorted({
        language.strip()
        for value in doctors.LANGUAGES.dropna()
        for language in value.split(",")
    })

    language = col2.selectbox(
        "Preferred language",
        ["Any"] + languages
    )

    # Filter doctors by specialty.

    if specialty != "All":

        doctors = doctors[
            doctors.SPECIALTY == specialty
        ]

    # Filter doctors by language.

    if language != "Any":

        doctors = doctors[
            doctors.LANGUAGES.fillna("").map(
                lambda value:
                    language in [
                        item.strip()
                        for item in value.split(",")
                    ]
            )
        ]

    st.caption(
        f"{len(doctors)} matching doctor(s)"
    )

    if doctors.empty:

        st.info("No matching doctors.")

    else:

        # Retrieve available slots in one query.

        slots = query(f"""
            SELECT
                slot_id,
                doctor_id,

                TO_CHAR(
                    CONVERT_TIMEZONE(?, start_time),
                    'YYYY-MM-DD HH24:MI TZH:TZM'
                ) AS local_start,

                TO_CHAR(
                    CONVERT_TIMEZONE(?, end_time),
                    'HH24:MI'
                ) AS local_end

            FROM {CORE}.AVAILABILITY

            WHERE is_available
                AND start_time > CURRENT_TIMESTAMP()

            ORDER BY start_time

        """, (tz, tz))

        # Display individual doctor cards.

        for doctor in doctors.itertuples():

            doctor_id = int(doctor.DOCTOR_ID)

            # Fixed doctor profile HTML.
            # Consecutive strings prevent indentation
            # from being interpreted as a code block.

            render_html(
                f'<div class="profile">'
                f'<h3>🩺 {esc(doctor.DOCTOR_NAME)}</h3>'
                f'<p>{esc(doctor.SPECIALTY)}</p>'
                f'<p class="muted">Languages: '
                f'{esc(doctor.LANGUAGES)}</p>'
                f'<p><span class="fee">'
                f'{money(doctor.CONSULTATION_FEE)}'
                f'</span> per consultation</p>'
                f'</div>'
            )

            available = slots[
                slots.DOCTOR_ID == doctor_id
            ]

            if available.empty:

                st.caption(
                    "No upcoming slots available."
                )

                continue

            options = {

                int(row.SLOT_ID):
                    f"{row.LOCAL_START} – {row.LOCAL_END}"

                for row in available.itertuples()
            }

            with st.expander(
                f"📅 View {len(options)} available slots"
            ):

                st.caption(
                    f"All times are displayed in {tz}"
                )

                with st.form(
                    f"book_{doctor_id}_{patient_id}"
                ):

                    slot_id = st.radio(
                        "Select appointment time",
                        list(options),
                        format_func=lambda x: options[x],
                        key=(
                            f"slot_{doctor_id}_{patient_id}"
                        )
                    )

                    submitted = st.form_submit_button(
                        "Confirm appointment",
                        type="primary"
                    )

                if submitted:

                    mutate(
                        f"""
                        CALL {CORE}.BOOK_APPOINTMENT(?, ?)
                        """,
                        (
                            int(patient_id),
                            int(slot_id)
                        ),
                        "Appointment booked successfully"
                    )

            st.write("")


# ==================================================
# 7. MY APPOINTMENTS PAGE
# ==================================================

elif page == "My Appointments":

    st.title("My appointments")

    st.caption(
        f"{names[patient_id]} · {tz}"
    )

    appointments = query(f"""
        SELECT
            appointment_id,
            doctor_name,
            specialty,
            status,
            consultation_fee,

            TO_CHAR(
                patient_local_time,
                'YYYY-MM-DD HH24:MI TZH:TZM'
            ) AS local_time,

            (
                status = 'BOOKED'
                AND start_time > CURRENT_TIMESTAMP()
            ) AS can_cancel

        FROM {CORE}.APPOINTMENT_DETAILS

        WHERE patient_id = ?

        ORDER BY start_time DESC

    """, (int(patient_id),))

    # Appointment summary metrics.

    col1, col2, col3 = st.columns(3)

    col1.metric(
        "Total",
        len(appointments)
    )

    col2.metric(
        "Upcoming",
        int(appointments.CAN_CANCEL.sum())
    )

    col3.metric(
        "Completed",
        int(
            (
                appointments.STATUS == "COMPLETED"
            ).sum()
        )
    )

    st.write("")

    status = st.selectbox(
        "Filter by status",
        [
            "All",
            "BOOKED",
            "COMPLETED",
            "CANCELLED",
            "NO_SHOW"
        ]
    )

    if status == "All":

        shown = appointments

    else:

        shown = appointments[
            appointments.STATUS == status
        ]

    if shown.empty:

        st.info("No matching appointments.")

    # Appointment status styling.

    status_classes = {

        "BOOKED": "status-booked",

        "COMPLETED": "status-completed",

        "CANCELLED": "status-cancelled",

        "NO_SHOW": "status-no-show"
    }

    # Display appointment history.

    for row in shown.itertuples():

        appointment_id = int(row.APPOINTMENT_ID)

        status_class = status_classes.get(
            row.STATUS,
            ""
        )

        status_label = row.STATUS.replace("_", " ")

        # Fixed appointment profile HTML.

        render_html(
            f'<div class="profile">'
            f'<h3>🩺 {esc(row.DOCTOR_NAME)}</h3>'
            f'<p>{esc(row.SPECIALTY)}</p>'
            f'<p class="muted">'
            f'📅 {esc(row.LOCAL_TIME)}</p>'
            f'<p>Appointment ID: {appointment_id}</p>'
            f'<span class="status {status_class}">'
            f'{esc(status_label)}</span>'
            f'<p class="fee">'
            f'{money(row.CONSULTATION_FEE)}</p>'
            f'</div>'
        )

        # Allow cancellation of upcoming bookings.

        if row.CAN_CANCEL:

            with st.expander(
                "Manage appointment",
                expanded=False
            ):

                with st.form(
                    f"cancel_{appointment_id}_{patient_id}"
                ):

                    confirmed = st.checkbox(
                        "I confirm cancellation"
                    )

                    submitted = st.form_submit_button(
                        "Cancel appointment"
                    )

                if submitted:

                    if confirmed:

                        mutate(
                            f"""
                            CALL {CORE}.CANCEL_APPOINTMENT(?)
                            """,
                            (appointment_id,),
                            "Appointment cancelled successfully"
                        )

                    else:

                        st.warning(
                            "Please confirm cancellation first."
                        )

        st.write("")


# ==================================================
# 8. HEALTHCARE ANALYTICS PAGE
# ==================================================

elif page == "Healthcare Analytics":

    st.title("Healthcare intelligence")

    st.caption(
        "All available records · "
        "Synthetic data · Operational insights"
    )

    # Retrieve appointment KPIs.
    # Revenue metrics are excluded.

    kpi = query(f"""
        SELECT
            total_appointments,
            completed_appointments,
            cancelled_appointments,
            no_show_appointments,
            booked_appointments,
            cancellation_rate,
            no_show_rate

        FROM {ANALYTICS}.APPOINTMENT_KPIS

    """).iloc[0]

    metrics = [

        (
            "Appointments",
            "TOTAL_APPOINTMENTS",
            number
        ),

        (
            "Completed",
            "COMPLETED_APPOINTMENTS",
            number
        ),

        (
            "Cancelled",
            "CANCELLED_APPOINTMENTS",
            number
        ),

        (
            "No shows",
            "NO_SHOW_APPOINTMENTS",
            number
        ),

        (
            "Booked status",
            "BOOKED_APPOINTMENTS",
            number
        ),

        (
            "Cancellation rate",
            "CANCELLATION_RATE",
            percent
        ),

        (
            "No-show rate",
            "NO_SHOW_RATE",
            percent
        )
    ]

    # Display KPIs in two rows.

    for offset in (0, 4):

        current_metrics = metrics[
            offset:offset + 4
        ]

        columns = st.columns(
            len(current_metrics)
        )

        for col, (label, key, formatter) in zip(
            columns,
            current_metrics
        ):

            col.metric(
                label,
                formatter(kpi[key])
            )

    st.write("")

    # Only two analytics sections remain.
    # Only the selected section executes queries.

    section = st.radio(
        "Analytics section",
        [
            "Appointment trends",
            "Doctor performance"
        ],
        horizontal=True
    )

    st.divider()


    # ----------------------------------------------
    # 8.1 APPOINTMENT TRENDS
    # ----------------------------------------------

    if section == "Appointment trends":

        daily = query(f"""
            SELECT
                appointment_date,
                total_appointments,
                completed,
                cancelled,
                no_show,
                booked

            FROM {ANALYTICS}.DAILY_APPOINTMENTS

            ORDER BY appointment_date
        """)

        st.subheader("Daily appointment trends")

        st.caption(
            "Appointment dates are displayed in UTC."
        )

        if daily.empty:

            st.info(
                "No appointment trend data available."
            )

        else:

            daily["APPOINTMENT_DATE"] = pd.to_datetime(
                daily["APPOINTMENT_DATE"]
            )

            st.line_chart(
                daily,
                x="APPOINTMENT_DATE",
                y=[
                    "TOTAL_APPOINTMENTS",
                    "COMPLETED",
                    "CANCELLED",
                    "NO_SHOW",
                    "BOOKED"
                ]
            )

        st.subheader("Appointment status distribution")

        status_data = pd.DataFrame({

            "Status": [
                "Booked",
                "Completed",
                "Cancelled",
                "No show"
            ],

            "Count": [

                int(kpi["BOOKED_APPOINTMENTS"]),

                int(kpi["COMPLETED_APPOINTMENTS"]),

                int(kpi["CANCELLED_APPOINTMENTS"]),

                int(kpi["NO_SHOW_APPOINTMENTS"])
            ]
        })

        st.bar_chart(
            status_data,
            x="Status",
            y="Count",
            color="#087f75"
        )

        with st.expander("View daily appointment data"):

            st.dataframe(
                daily,
                hide_index=True,
                use_container_width=True
            )


    # ----------------------------------------------
    # 8.2 DOCTOR PERFORMANCE
    # ----------------------------------------------

    elif section == "Doctor performance":

        specialty = query(f"""
            SELECT
                specialty,
                total_appointments

            FROM {ANALYTICS}.SPECIALTY_PERFORMANCE

            ORDER BY total_appointments DESC
        """)

        utilization = query(f"""
            SELECT
                doctor_id,
                doctor_name,
                specialty,
                total_slots,
                utilized_slots,
                completed_slots,
                utilization_rate

            FROM {ANALYTICS}.DOCTOR_UTILIZATION

            ORDER BY utilization_rate DESC
        """)

        total_slots = utilization.TOTAL_SLOTS.sum()

        utilized_slots = (
            utilization.UTILIZED_SLOTS.sum()
        )

        overall_utilization = (

            100 * utilized_slots / total_slots

            if total_slots

            else None
        )

        col1, col2, col3 = st.columns(3)

        col1.metric(
            "Historical slots",
            number(total_slots)
        )

        col2.metric(
            "Utilized slots",
            number(utilized_slots)
        )

        col3.metric(
            "Overall utilization",
            percent(overall_utilization)
        )

        st.subheader("Specialty demand")

        if specialty.empty:

            st.info("No specialty data available.")

        else:

            st.bar_chart(
                specialty,
                x="SPECIALTY",
                y="TOTAL_APPOINTMENTS",
                color="#087f75"
            )

        st.subheader("Doctor utilization")

        st.caption(
            "Utilization is based on historical "
            "appointment slots."
        )

        if utilization.empty:

            st.info(
                "No doctor utilization data available."
            )

        else:

            st.bar_chart(
                utilization,
                x="DOCTOR_NAME",
                y="UTILIZATION_RATE",
                color="#087f75"
            )

            st.subheader("Doctor performance details")

            st.dataframe(
                utilization,
                hide_index=True,
                use_container_width=True
            )


# ==================================================
# 9. APPLICATION FOOTER
# ==================================================

st.divider()

st.caption(
    "Healthcare · Powered by Snowflake · "
    "Synthetic data demonstration"
)
