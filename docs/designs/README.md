# Designs

Screen designs for STS Kehadiran. `UIUX_v1/` holds the first round of
low-fidelity wireframes for every screen; the `_v2` files in this folder are
high-fidelity mockups that replace them screen by screen. UI-IDs and FR-IDs
follow the SRS (`docs/requirements/`), Table 3.1 "Screen inventory".

| File | Screen (UI-ID) | FR-IDs | Fidelity |
|---|---|---|---|
| [1_login.png](UIUX_v1/1_login.png) | Login (UI-01) | FR-01 | Low-fi wireframe |
| [2_mainMenu.png](UIUX_v1/2_mainMenu.png) | Main Menu, teacher: today's attendance, schedule, quick actions (UI-02) | N/A | Low-fi wireframe |
| [3_attendance.png](UIUX_v1/3_attendance.png) | Attendance menu, teacher: take attendance or view records (leads to UI-03, UI-04) | FR-03, FR-04 | Low-fi wireframe |
| [3_attendance2.png](UIUX_v1/3_attendance2.png) | Take Attendance: mark each student present or absent (UI-03) | FR-03 | Low-fi wireframe |
| [3_attendance3.png](UIUX_v1/3_attendance3.png) | Take Attendance: class picker and Submit (UI-03) | FR-03 | Low-fi wireframe |
| [4_viewRecord.png](UIUX_v1/4_viewRecord.png) | View Attendance Record: history by class and month, monthly report, summary (UI-04) | FR-04, FR-AI-01 | Low-fi wireframe |
| [4_viewRecord2.png](UIUX_v1/4_viewRecord2.png) | View Attendance Record: one day's absent students with remarks (UI-04) | FR-04, FR-AI-01 | Low-fi wireframe |
| [5_myStudents.png](UIUX_v1/5_myStudents.png) | Student Management, teacher: student list by class (UI-08) | FR-02, FR-04 | Low-fi wireframe |
| [5_myStudents2.png](UIUX_v1/5_myStudents2.png) | Student Management: student details, guardian contact, attendance log (UI-08) | FR-02, FR-04 | Low-fi wireframe |
| [6_timetable.png](UIUX_v1/6_timetable.png) | Timetable (UI-07) | FR-06 | Low-fi wireframe |
| [7_myprofile.png](UIUX_v1/7_myprofile.png) | My Profile, teacher (UI-10) \* | FR-01 | Low-fi wireframe |
| [8_mainMenuAdmin.png](UIUX_v1/8_mainMenuAdmin.png) | Main Menu, admin: today's agenda, quick actions (UI-02) \* | FR-05, FR-08 | Low-fi wireframe |
| [9_attendanceAdmin.png](UIUX_v1/9_attendanceAdmin.png) | Attendance menu, admin: view submissions or assign teachers (leads to UI-05, UI-06) | FR-05, FR-01 | Low-fi wireframe |
| [9_attendanceAdmin2.png](UIUX_v1/9_attendanceAdmin2.png) | View attendance submission: the day's registers, processed status (UI-05) | FR-05, FR-08, FR-AI-01 | Low-fi wireframe |
| [9_attendanceAdmin3.png](UIUX_v1/9_attendanceAdmin3.png) | View attendance submission: one class's register and Done (UI-05) | FR-05, FR-08, FR-AI-01 | Low-fi wireframe |
| [9_assignTeacherAdmin.png](UIUX_v1/9_assignTeacherAdmin.png) | Assign teacher to class (UI-06) \* | FR-01 | Low-fi wireframe |
| [10_studentMgmtAdmin.png](UIUX_v1/10_studentMgmtAdmin.png) | Student Management menu, admin: student list or transfer (leads to UI-08, UI-09) | FR-02, FR-09 | Low-fi wireframe |
| [10_studentMgmtAdmin2.png](UIUX_v1/10_studentMgmtAdmin2.png) | Transfer Student Record (UI-09) | FR-09 | Low-fi wireframe |
| [10_studentMgmtAdmin3.png](UIUX_v1/10_studentMgmtAdmin3.png) | Student Management, admin: student list by class with Edit (UI-08) | FR-02, FR-04 | Low-fi wireframe |
| [11_myprofileAdmin.png](UIUX_v1/11_myprofileAdmin.png) | My Profile, admin (UI-10) \* | FR-01 | Low-fi wireframe |
| [1_login_v2.png](1_login_v2.png) | Login (UI-01) | FR-01 | Hi-fi mockup |
| [2_signup_v2.png](2_signup_v2.png) | Sign up, teacher registration (no UI-ID in Table 3.1) | FR-01 | Hi-fi mockup |

\* Assign teacher to class, the admin Main Menu (today's agenda) and My
Profile take their FR-IDs from the app code. SRS v2.0 Table 3.1 lists these
three as N/A; Table 3.1 will be updated in SRS v3.0 to match.
