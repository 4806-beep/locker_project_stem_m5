/// Centralized concise formal Thai UI copy (minimal text, visual-first, zero backend jargon).
class ThaiCopy {
  ThaiCopy._();

  static const String appTitle = 'ตู้ล็อคเกอร์อัจฉริยะ';
  static const String welcomeBadge = 'ยินดีต้อนรับ';
  static const String welcomeSubtitle = 'ระบบจัดการและปลดล็อคตู้ล็อคเกอร์ปลอดภัย';
  static const String demoBadge = 'โหมดสาธิต';

  // Navigation
  static const String navDashboard = 'หน้าหลัก';
  static const String navActivity = 'ประวัติ';
  static const String navAdmin = 'ผู้ดูแล';
  static const String navSettings = 'ตั้งค่า';

  // Concise status labels (paired with Kubai Line-Duotone icons)
  static const String statusLocked = 'ล็อคอยู่';
  static const String statusOpen = 'เปิดอยู่';
  static const String statusWaitOpen = 'ปลดล็อคแล้ว';
  static const String statusTamper = 'แจ้งเตือนงัดแงะ';
  static const String statusLockout = 'ระงับแป้นพิมพ์';

  // Auth & Google Sign-Up / Sign-In
  static const String loginTitle = 'ตู้ล็อคเกอร์อัจฉริยะ';
  static const String loginSubtitle = '';
  static const String emailLabel = 'อีเมล';
  static const String emailHint = 'name@gmail.com';
  static const String passwordLabel = 'รหัสผ่าน';
  static const String confirmPasswordLabel = 'ยืนยันรหัสผ่าน';
  static const String displayNameLabel = 'ชื่อที่แสดง';
  static const String rememberMeLabel = 'จดจำฉัน';
  static const String loginButton = 'เข้าสู่ระบบ';
  static const String continueWithGoogle = 'ดำเนินการต่อด้วย Google';
  static const String signUpWithGoogle = 'สมัครด้วย Google';
  static const String signUpTitle = 'สมัครสมาชิก';
  static const String signUpSubtitle = 'สมัครด้วยบัญชี Google หรืออีเมล';
  static const String signUpButton = 'สมัครสมาชิก';
  static const String signUpCtaLink = 'สมัครสมาชิก';
  static const String signUpEmailSentTitle = 'ตรวจสอบอีเมล';
  static const String signUpEmailSentBody =
      'ส่งลิงก์ยืนยันไปยังอีเมลของคุณแล้ว กรุณายืนยันก่อนเข้าสู่ระบบ';
  static const String backToLogin = 'กลับหน้าเข้าสู่ระบบ';

  static const String forgotPassword = 'ลืมรหัสผ่าน?';
  static const String forgotPasswordTitle = 'ตั้งรหัสผ่านใหม่';
  static const String forgotPasswordSubtitle = 'กรอกอีเมลเพื่อรับลิงก์ตั้งรหัสผ่านใหม่';
  static const String forgotPasswordSend = 'ส่งลิงก์';
  static const String forgotPasswordSent = 'ส่งลิงก์ตั้งรหัสผ่านใหม่ไปยังอีเมลแล้ว';

  static const String loginInvalidCreds = 'อีเมลหรือรหัสผ่านไม่ถูกต้อง';
  static const String loginDisabledAccount = 'บัญชีถูกระงับ กรุณาติดต่อผู้ดูแล';
  static const String loginLockedOut = 'กรอกผิดเกินกำหนด กรุณารอสักครู่';
  static const String loginNetworkError = 'เชื่อมต่อระบบไม่ได้ กรุณาลองใหม่';
  static const String loginGoogleCanceled = 'ยกเลิกการเข้าสู่ระบบด้วย Google';
  static const String loginGoogleFailed = 'เข้าสู่ระบบด้วย Google ไม่สำเร็จ กรุณาลองใหม่';
  static const String loginTip = 'ตู้ล็อคเกอร์อัจฉริยะ';

  // Pending Assignment
  static const String pendingTitle = 'รอผู้ดูแลระบบกำหนดตู้';
  static const String pendingSubtitle = 'ติดต่อผู้ดูแลระบบเพื่อเปิดสิทธิ์';
  static const String pendingTip = 'รอตรวจสอบ';
  static const String refreshStatus = 'รีเฟรชสถานะ';

  // Actions & dialogs
  static const String cancel = 'ยกเลิก';
  static const String confirm = 'ยืนยัน';
  static const String close = 'ปิด';
  static const String retry = 'ลองใหม่';
  static const String save = 'บันทึก';
  static const String unlockLocker = 'ปลดล็อคตู้';
  static const String unlockConfirmTitle = 'ยืนยันปลดล็อคตู้';
  static const String unlockAll = 'ปลดล็อคทั้ง 2 ตู้';
  static const String clearLockout = 'ยกเลิกระงับแป้นพิมพ์';
  static const String signOut = 'ออกจากระบบ';
  static const String signOutConfirmTitle = 'ออกจากระบบ?';
  static const String signOutConfirmBody = 'ล้างการเข้าสู่ระบบและซ่อนรหัสทันที';

  // Cardless-ATM Single-Use Unlock PIN
  static const String otpTitle = 'รหัสเปิดตู้';
  static const String otpTapToReveal = 'แตะเพื่อแสดงรหัส';
  static const String otpCopy = 'คัดลอก';
  static const String otpCopied = 'คัดลอกแล้ว';
  static const String generatePinButton = 'รับรหัสเปิดตู้';
  static const String regeneratePinButton = 'ขอรหัสใหม่';
  static const String pinEmptyHint = 'รหัส 4 หลัก • ใช้ครั้งเดียว (60 วิ)';
  static const String pinReadyHint = 'กดรหัสที่แป้นหน้าตู้';
  static const String pinWaitCloseHint = 'ปิดประตูตู้ก่อนขอรหัส';
  static const String pinSending = 'กำลังสร้างรหัส';
  static const String pinWaitingAck = 'กำลังส่งไปยังตู้';
  static const String pinGeneratedReady = 'รหัสพร้อมใช้งาน';

  // Command progress
  static const String cmdSending = 'กำลังส่งคำสั่ง';
  static const String cmdWaitingAck = 'รอตู้ตอบรับ';
  static const String cmdSucceeded = 'ดำเนินการสำเร็จ';
  static const String cmdFailed = 'ดำเนินการไม่สำเร็จ กรุณาลองใหม่';
  static const String cmdTimeout = 'หมดเวลารอตอบรับ กรุณาลองใหม่';

  // Activity filters
  static const String filterAll = 'ทั้งหมด';
  static const String filterOpenClose = 'เปิด-ปิด';
  static const String filterAlerts = 'แจ้งเตือน';
  static const String activityEmpty = 'ยังไม่มีรายการ';

  // Admin & User Management
  static const String userMgmtTitle = 'จัดการผู้ใช้';
  static const String userMgmtSubtitle = 'กำหนดสิทธิ์และช่องตู้';

  // Settings
  static const String accountSection = 'บัญชีผู้ใช้';
  static const String notifSection = 'การแจ้งเตือน';
  static const String notifPushToggle = 'แจ้งเตือนบนอุปกรณ์';
  static const String notifTamperToggle = 'แจ้งเตือนงัดแงะ';
  static const String notifOtpLockScreenToggle = 'แสดงรหัสบนหน้าจอล็อค';
  static const String notifOtpPrivacyPreview = 'ซ่อนรหัสบนหน้าจอล็อค';
  static const String wifiGuideTitle = 'ตั้งค่า Wi-Fi ตู้';
  static const String wifiGuideStep1 = 'กดปุ่ม D ค้าง 5 วิ จนหน้าจอขึ้น ConF';
  static const String wifiGuideStep2 = 'เชื่อมต่อ Wi-Fi ชื่อ SmartLocker-Setup';
  static const String wifiGuideStep3 = 'เปิด 192.168.4.1 เพื่อเลือก Wi-Fi 2.4 GHz';

  // Admin servo safety
  static const String servoTuningTitle = 'จูนเซอร์โว 360°';
  static const String servoSafetyBanner =
      'ถอดแขนกลเซอร์โวออกจากสลักประตูก่อนทดสอบทุกครั้ง';
  static const String servoAckCheckbox = 'ถอดแขนกลเซอร์โวแล้ว';
  static const String servoEmergencyStop = 'หยุดฉุกเฉิน';

  static String roleLabel(bool isAdmin, int? lockerId) {
    if (isAdmin) return 'ผู้ดูแลระบบ';
    if (lockerId != null) return 'เจ้าของตู้ที่ $lockerId';
    return 'รอกำหนดตู้';
  }

  static String formatLastSeen(DateTime? lastSeenAt) {
    if (lastSeenAt == null) return 'ออฟไลน์';
    final diff = DateTime.now().difference(lastSeenAt);
    if (diff.inSeconds < 60) return 'ออนไลน์';
    if (diff.inMinutes < 60) return 'ออนไลน์ • ${diff.inMinutes} น.';
    if (diff.inHours < 24) return 'ออนไลน์ • ${diff.inHours} ชม.';
    return 'ออนไลน์ • ${diff.inDays} วัน';
  }
}
