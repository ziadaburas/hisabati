import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:hisabati/services/sync_service.dart';
import '../controllers/entries_controller.dart';
import '../models/user_model.dart';
import '../views/login_view.dart';

class AuthService extends GetxService {
  // ==========================================
  // الكائنات والمتغيرات (Instances & Variables)
  // ==========================================
  
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: [
      'email',
      'https://www.googleapis.com/auth/drive.file',
      'https://www.googleapis.com/auth/drive.appdata',
      'https://www.googleapis.com/auth/spreadsheets', // للتعامل مع أسطر الجدول
    ],
  );

  final Rx<UserModel?> user = Rx<UserModel?>(null);
  final RxBool isSigningIn = false.obs;
  final RxString error = ''.obs;
  final RxBool isInitialCheckDone = false.obs;

  // ==========================================
  // خصائص الوصول السريع (Getters)
  // ==========================================
  
  bool get isLoggedIn => user.value != null;
  User? get currentUser => _auth.currentUser;

  // ==========================================
  // دورة الحياة (Lifecycle)
  // ==========================================
  
  @override
  void onInit() {
    super.onInit();
    checkAuth();
  }

  // ==========================================
  // الدوال (Methods)
  // ==========================================

  Future<void> checkAuth() async {
    final firebaseUser = currentUser;
    if (firebaseUser != null) {
      final token = await getAccessToken();
      user.value = UserModel(
        uid: firebaseUser.uid,
        email: firebaseUser.email ?? '',
        displayName: firebaseUser.displayName ?? '',
        photoUrl: firebaseUser.photoURL ?? '',
        accessToken: token,
      );
      //_initAfterLogin();
    }
    isInitialCheckDone.value = true;
  }

  Future<bool> signInWithGoogle() async {
    isSigningIn.value = true;
    error.value = '';
    
    try {
      // 1. تسجيل الدخول بجوجل
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        isSigningIn.value = false;
        return false;
      }

      // 2. الحصول على تفويض جوجل
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      // 3. إنشاء بيانات الاعتماد لفايربيس
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // 4. تسجيل الدخول في فايربيس
      final UserCredential userCredential = await _auth.signInWithCredential(credential);
      final firebaseUser = userCredential.user;
      
      if (firebaseUser == null) {
        isSigningIn.value = false;
        return false;
      }

      // 5. إنشاء نموذج المستخدم وحفظه في الـ Rx
      user.value = UserModel(
        uid: firebaseUser.uid,
        email: firebaseUser.email ?? '',
        displayName: firebaseUser.displayName ?? '',
        photoUrl: firebaseUser.photoURL ?? '',
        accessToken: googleAuth.accessToken,
      );
      
      isSigningIn.value = false;
      initAfterLogin();
      return true;

    } catch (e) {
      error.value = e.toString();
      isSigningIn.value = false;
      return false;
    }
  }

  void initAfterLogin() {
    if (user.value == null) return;

    // Initialize sync controller with access token
    final syncController = Get.find<SyncService>();
    syncController.setAccessToken(user.value!.accessToken);
    
    // Load entries
    final entriesController = Get.find<EntriesController>();
    entriesController.loadEntries(user.value!.uid);

    // تعيين المستخدم الحالي في SyncController لبدء المراقبة التلقائية
    syncController.setCurrentUser(user.value!.uid);
  }

  Future<String?> getAccessToken() async {
    try {
      final googleUser = await _googleSignIn.signInSilently();
      if (googleUser == null) return null;
      final auth = await googleUser.authentication;
      return auth.accessToken;
    } catch (e) {
      return null;
    }
  }

  Future<void> refreshToken() async {
    final token = await getAccessToken();
    if (token != null && user.value != null) {
      user.value = UserModel(
        uid: user.value!.uid,
        email: user.value!.email,
        displayName: user.value!.displayName,
        photoUrl: user.value!.photoUrl,
        accessToken: token,
      );
      Get.find<SyncService>().setAccessToken(token);
    }
  }

  Future<void> signOut() async {
    // 1. تسجيل الخروج من جوجل وفايربيس
    await _googleSignIn.signOut();
    await _auth.signOut();
    
    // 2. تصفير البيانات محلياً
    user.value = null;
    Get.find<EntriesController>().clearEntries();
    Get.find<SyncService>().reset();
    
    // 3. العودة لصفحة تسجيل الدخول وإزالة كل الصفحات السابقة
    Get.offAll(() => const LoginView());
  }
}