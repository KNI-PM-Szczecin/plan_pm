# PlanPM

**PlanPM** is a free, open-source mobile application giving students of the Maritime University of Szczecin (_Politechnika Morska w Szczecinie_) easy access to their class schedules — no login, no paywall, no subscription. Built by students, for students.

![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![Python](https://img.shields.io/badge/Python-3776AB?style=for-the-badge&logo=python&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-3ECF8E?style=for-the-badge&logo=supabase&logoColor=white)
![Flask](https://img.shields.io/badge/Flask-000000?style=for-the-badge&logo=flask&logoColor=white)

---

## Screenshots

Dark theme. iOS: iPhone 17 Pro simulator, Polish. Android: Pixel-class emulator, English.
Home, classes, news, article, sidebar, settings, appearance, language, about; on Android also
the study settings and group selection forms.

### iOS

<table>
  <tr>
    <td><img src="docs/screenshots/app/ios-01.png" width="220" /></td>
    <td><img src="docs/screenshots/app/ios-02.png" width="220" /></td>
    <td><img src="docs/screenshots/app/ios-03.png" width="220" /></td>
    <td><img src="docs/screenshots/app/ios-04.png" width="220" /></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/app/ios-05.png" width="220" /></td>
    <td><img src="docs/screenshots/app/ios-06.png" width="220" /></td>
    <td><img src="docs/screenshots/app/ios-07.png" width="220" /></td>
    <td><img src="docs/screenshots/app/ios-08.png" width="220" /></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/app/ios-09.png" width="220" /></td>
    <td></td>
    <td></td>
    <td></td>
  </tr>
</table>

### Android

<table>
  <tr>
    <td><img src="docs/screenshots/app/android-01.png" width="220" /></td>
    <td><img src="docs/screenshots/app/android-02.png" width="220" /></td>
    <td><img src="docs/screenshots/app/android-03.png" width="220" /></td>
    <td><img src="docs/screenshots/app/android-04.png" width="220" /></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/app/android-05.png" width="220" /></td>
    <td><img src="docs/screenshots/app/android-06.png" width="220" /></td>
    <td><img src="docs/screenshots/app/android-07.png" width="220" /></td>
    <td><img src="docs/screenshots/app/android-08.png" width="220" /></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/app/android-09.png" width="220" /></td>
    <td><img src="docs/screenshots/app/android-10.png" width="220" /></td>
    <td><img src="docs/screenshots/app/android-11.png" width="220" /></td>
    <td></td>
  </tr>
</table>

---

## Features

**Currently available**

- View class schedules filtered by your degree programme (daily and weekly views)
- Lecturer mode — browse your own teaching schedule
- News feed with university announcements
- Native home screen widgets (iOS WidgetKit + Android, three sizes)
- Three languages (Polish, English, Ukrainian), light/dark themes, accent colors

**Planned**

- Push notifications for schedule changes and announcements
- Campus map and navigation
- Grades and academic progress
- Integration with university communication systems
- Secure login with university credentials

---

## Project Structure

The project is split into two parts:

### Frontend — [`frontend/`](frontend/)

A Flutter application targeting Android and iOS. Fetches schedule data from Supabase and presents it in a clean, fast mobile UI.

**Tech:** Flutter (Dart), Supabase client

For local development, use Flutter 3.44.4 (the version pinned in Jenkins) or a
compatible newer version. From `frontend/`, run `flutter pub get`, create
`lib/secrets.dart` using `lib/secrets_example.dart` and your Supabase credentials,
then run `flutter run`.

iOS builds require macOS and Xcode. Swift Package Manager is enabled for this
project in `frontend/pubspec.yaml` (`flutter.config.enable-swift-package-manager`),
so local `flutter run` / `flutter build ios` and CI use the same dependency manager.
No global `flutter config` command is needed. CocoaPods integration has been removed.

### Backend — [`backend/`](backend/)

A Python data pipeline that scrapes the university's Virtual Dean's Office website and loads the data into a Supabase database. Also includes a lightweight admin tool for managing in-app news posts.

**Pipeline:**

```
Mapper → Scrapper → Parser → json2db
```

| Step        | What it does                                                        |
| ----------- | ------------------------------------------------------------------- |
| `mapper/`   | Discovers active schedule IDs via HTTP                              |
| `scrapper/` | Scrapes each schedule page via HTTP POST                            |
| `parser/`   | Normalises raw data, deduplicates, extracts teachers/rooms/subjects |
| `json2db/`  | Upserts everything into Supabase                                    |

A separate `structure_updater/` pipeline keeps the university hierarchy (Faculties → Degree Courses → Specialisations) up to date.

The `admin/` package is a local Flask admin panel (news management, pipeline runner with live logs, store stats, environment switching), and `mcp_server/` exposes the backend as MCP tools for AI agents.

**Tech:** Python, BeautifulSoup, Flask, Supabase (PostgreSQL + Storage)

For full backend documentation see [`backend/README.md`](backend/README.md) and the root [`CLAUDE.md`](CLAUDE.md).

---

## Database Access

If you need access to the Supabase project, reach out on Discord: **schoji**

---

## Contributing

Contributions are welcome — bug reports, feature requests, pull requests, translations, everything. This project belongs to the community.

Open an issue or a PR and let's talk.

---

## License

This project is licensed under the **MIT License** — see [LICENSE](LICENSE).

**In plain words:** you are free to use, copy, modify and distribute the code, as long as you keep the copyright and license notice. The software comes without any warranty.

---

_From students, for students. Free forever._
