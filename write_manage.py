import re

router_path = "ticket_booking_app/lib/core/router/app_router.dart"
with open(router_path, "r", encoding="utf-8") as f:
    content = f.read()

# Add imports for CreateEventPage and ManageEventPage
old_import = "import '../../features/organizer/presentation/organizer_dashboard_page.dart';"
new_import = """import '../../features/organizer/presentation/create_event_page.dart';
import '../../features/organizer/presentation/manage_event_page.dart';
import '../../features/organizer/presentation/organizer_dashboard_page.dart';"""
content = content.replace(old_import, new_import)

# Update buat-acara route
old_buat = """      GoRoute(
        path: AppRoutes.buatAcara,
        name: 'buat-acara',
        builder: (context, state) =>
            const _PlaceholderPage(title: 'Buat Acara'),
      ),"""
new_buat = """      GoRoute(
        path: AppRoutes.buatAcara,
        name: 'buat-acara',
        builder: (context, state) => const CreateEventPage(),
      ),"""
content = content.replace(old_buat, new_buat)

# Update kelola-acara route
old_kelola = """      GoRoute(
        path: AppRoutes.kelolaAcara,
        name: 'kelola-acara',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return _PlaceholderPage(title: 'Kelola Acara: $id');
        },
      ),"""
new_kelola = """      GoRoute(
        path: AppRoutes.kelolaAcara,
        name: 'kelola-acara',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return ManageEventPage(eventId: id);
        },
      ),"""
content = content.replace(old_kelola, new_kelola)

with open(router_path, "w", encoding="utf-8") as f:
    f.write(content)

print("router updated")
