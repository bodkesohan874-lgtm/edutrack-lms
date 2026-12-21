> **Project Status:** Currently paused / Work in Progress (core features like authentication, dynamic course/fee loading, and Android build pipeline are working). Further enhancements planned in upcoming iterations.

# EduTrack LMS - Coaching & Institute Management App

A reusable, cross-platform **Flutter & Supabase** Learning Management System (LMS) designed for coaching classes and training institutes to manage student rosters, courses, attendance, and fee tracking.

---

## Features
- **Admin Dashboard & Quick Actions:** Fast access to student management, courses, attendance, and fee views with a slide-over navigation drawer.
- **Serial Student IDs:** Automatic student ID generation starting at `STU-001` (no mandatory email required).
- **Dynamic Course & Fee Management:** Loads courses and fee structures dynamically from **Supabase** with multi-course selection support.
- **Auto-Refreshing Views:** Instant refresh across roster, courses, and fees screens after updates.
- **Attendance & Fee Recovery:** Restricted attendance date editing and streamlined fee recovery views without installment clutter.
- **Authentication:** Separate student and admin login workflows with clear error handling.

---

## Tech Stack
- **Frontend:** Flutter, Dart
- **Backend & Database:** Supabase (PostgreSQL)
- **Security:** Environment variables managed via `.env` (excluded from Git history using `.gitignore`)
- **Tools:** VS Code, Android Studio, Git, GitHub

---

## Getting Started
1. Clone the repository and install dependencies:
   ```bash
   flutter pub get
   ```
2. Add your Supabase credentials in a `.env` file at the project root.
3. Run the app:
   ```bash
   flutter run
   ```

---

## Author
- **Sohan Rajaram Bodke** - [GitHub](https://github.com/bodkesohan874-lgtm)

