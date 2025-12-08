// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'كشف اللافتات';

  @override
  String get dashboard => 'لوحة التحكم';

  @override
  String get stream => 'البث';

  @override
  String get logs => 'السجلات';

  @override
  String get startStreaming => 'بدء البث';

  @override
  String get stopStreaming => 'إيقاف البث';

  @override
  String get cameraNotAvailable => 'الكاميرا غير متاحة';

  @override
  String get cameraNotAvailableSimulator =>
      'الكاميرا غير متاحة في المحاكي. استخدم جهازًا فعليًا لاختبار الكاميرا.';

  @override
  String get connected => 'متصل';

  @override
  String get disconnected => 'غير متصل';

  @override
  String get connecting => 'جاري الاتصال...';

  @override
  String get streamingStatus => 'حالة البث';

  @override
  String get framesSent => 'الإطارات المرسلة';

  @override
  String get connectionStatus => 'حالة الاتصال';

  @override
  String get backToDashboard => 'العودة إلى لوحة التحكم';

  @override
  String get noLogs => 'لا توجد سجلات';

  @override
  String get clearLogs => 'مسح السجلات';

  @override
  String get language => 'اللغة';

  @override
  String get english => 'الإنجليزية';

  @override
  String get arabic => 'العربية';

  @override
  String get active => 'نشط';

  @override
  String get inactive => 'غير نشط';

  @override
  String get streamDescription => 'بدء بث الفيديو المباشر إلى معالج GPU الخلفي';

  @override
  String get logsDescription => 'عرض سجلات التطبيق والأحداث';

  @override
  String get appStarted => 'تم تشغيل التطبيق بنجاح';

  @override
  String get readyToStream => 'جاهز لبدء بث الفيديو';

  @override
  String get cameraConfigured => 'تم تكوين أذونات الكاميرا';

  @override
  String get backendReady => 'الاتصال بالخادم الخلفي جاهز';

  @override
  String get noCameras => 'لا توجد كاميرات متاحة';

  @override
  String get initializingCamera => 'جاري تهيئة الكاميرا...';

  @override
  String get cameraInitFailed => 'فشل في تهيئة الكاميرا';

  @override
  String get cameraNotInitialized => 'الكاميرا غير مهيأة';

  @override
  String get streamingInProgress => 'البث قيد التقدم بالفعل';

  @override
  String get startingStream => 'بدء بث الفيديو...';

  @override
  String get streamingStarted => 'تم بدء البث';

  @override
  String get streamingFailed => 'فشل في بدء البث';

  @override
  String get streamingStopped => 'تم إيقاف البث';

  @override
  String frameSent(int count) {
    return 'تم إرسال الإطار بنجاح (الإجمالي: $count)';
  }

  @override
  String get sendFrameFailed => 'فشل في إرسال الإطار';

  @override
  String backendStatus(int status) {
    return 'أعاد الخادم الخلفي الحالة: $status';
  }

  @override
  String get clearLogsConfirm => 'هل أنت متأكد أنك تريد مسح جميع السجلات؟';

  @override
  String get cancel => 'إلغاء';

  @override
  String get clear => 'مسح';

  @override
  String get backendNotReady =>
      'قد لا يكون الخادم الخلفي جاهزًا. بدء التشغيل على أي حال...';

  @override
  String get connectionLost => 'فُقد الاتصال. تحقق من خادم الخلفية.';

  @override
  String get cameraCaptureFailed => 'فشل التقاط الإطار';

  @override
  String get settings => 'الإعدادات';

  @override
  String get settingsDescription => 'تكوين خادم الخلفية وتفضيلات التطبيق';

  @override
  String get backendSettings => 'خادم الخلفية';

  @override
  String get backendUrl => 'رابط الخادم الخلفي';

  @override
  String get backendUrlDescription =>
      'أدخل عنوان IP أو اسم المضيف لخادم الخلفية الخاص بك';

  @override
  String get backendUrlHint => 'مثال: http://192.168.1.100:8000';

  @override
  String get save => 'حفظ';

  @override
  String get reset => 'إعادة تعيين';

  @override
  String get invalidUrl =>
      'الرجاء إدخال رابط صحيح (يجب أن يبدأ بـ http:// أو https://)';

  @override
  String get settingsSaved => 'تم حفظ الإعدادات بنجاح';

  @override
  String get saveFailed => 'فشل حفظ الإعدادات';

  @override
  String get resetToDefault => 'إعادة التعيين إلى الافتراضي';

  @override
  String get backendUrlUpdated => 'تم تحديث رابط الخادم الخلفي';

  @override
  String get important => 'مهم';

  @override
  String get backendUrlInfo =>
      'تأكد من أن iPhone وجهاز الخادم الخلفي على نفس شبكة Wi-Fi. إذا تغير عنوان IP للكمبيوتر، قم بتحديثه هنا.';
}
