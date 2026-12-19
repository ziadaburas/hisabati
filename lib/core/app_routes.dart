import 'package:get/get.dart';
import 'package:hisabati/services/sync_service.dart';

// ==========================================
// استيراد الشاشات (Views)
// ==========================================
import '../views/splash_view.dart';
import '../views/login_view.dart';
import '../views/home_view.dart';
import '../views/settings_view.dart';
import '../views/access_codes_view.dart';

// ==========================================
// استيراد المتحكمات والخدمات (Controllers & Services)
// ==========================================
import '../controllers/splash_controller.dart';
import '../controllers/login_controller.dart';
import '../controllers/home_controller.dart';
import '../controllers/settings_controller.dart';
import '../controllers/access_codes_controller.dart';
import '../controllers/theme_controller.dart';
import '../controllers/entries_controller.dart';
import '../services/auth_service.dart';

// ==========================================
// مسارات التطبيق (Routes Constants)
// ==========================================
class AppRoutes {
  static const String splash = '/splash';
  static const String login = '/login';
  static const String home = '/home';
  static const String settings = '/settings';
  static const String accessCodes = '/access-codes';
}

// ==========================================
// حقن الخدمات الأساسية (Initial Binding)
// ==========================================
class AppBindings extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ThemeController>()) {
      Get.put(ThemeController(), permanent: true);
    }
    Get.put(AuthService(), permanent: true);
    Get.put(SyncService(), permanent: true);
    Get.put(EntriesController(), permanent: true);
  }
}

// ==========================================
// صفحات التطبيق والروابط (App Pages)
// ==========================================
class AppPages {
  static final routes = [
    // Splash
    GetPage(
      name: AppRoutes.splash,
      page: () => const SplashView(),
      binding: BindingsBuilder(() => Get.lazyPut(() => SplashController())),
    ),

    // Login
    GetPage(
      name: AppRoutes.login,
      page: () => const LoginView(),
      binding: BindingsBuilder(() => Get.lazyPut(() => LoginController())),
    ),

    // Home
    GetPage(
      name: AppRoutes.home,
      page: () => const HomeView(),
      binding: BindingsBuilder(() => Get.lazyPut(() => HomeController())),
    ),

    // Settings
    GetPage(
      name: AppRoutes.settings,
      page: () => const SettingsView(),
      binding: BindingsBuilder(() => Get.lazyPut(() => SettingsController())),
    ),

    // Access Codes (إدارة أكواد الدخول والصلاحيات)
    GetPage(
      name: AppRoutes.accessCodes,
      page: () => const AccessCodesView(),
      binding: BindingsBuilder(() => Get.lazyPut(() => AccessCodesController())),
    ),
  ];
}
