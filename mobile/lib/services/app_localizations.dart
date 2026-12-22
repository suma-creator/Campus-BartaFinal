import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

class AppLocalizations {
  final Locale locale;
  const AppLocalizations(this.locale);

  bool get isBangla => locale.languageCode == 'bn';

  /// Translates screen text while keeping English as the fallback.
  String translate(String value) {
    if (!isBangla) return value;
    if (value.endsWith(' module is not connected yet.')) {
      return '${value.replaceFirst(' module is not connected yet.', '')} মডিউলটি এখনো যুক্ত করা হয়নি।';
    }
    if (value.endsWith(' module will be connected to the backend next.')) {
      return '${value.replaceFirst(' module will be connected to the backend next.', '')} মডিউলটি পরবর্তী ধাপে ব্যাকএন্ডের সঙ্গে যুক্ত করা হবে।';
    }
    if (value.endsWith(' will be available in a future update.')) {
      return '${value.replaceFirst(' will be available in a future update.', '')} ভবিষ্যৎ আপডেটে যুক্ত হবে।';
    }
    if (value.endsWith(' is not connected yet.')) {
      return '${value.replaceFirst(' is not connected yet.', '')} এখনো যুক্ত করা হয়নি।';
    }
    const translations = <String, String>{
      'Home': 'হোম',
      'Dashboard': 'ড্যাশবোর্ড',
      'Admin Dashboard': 'অ্যাডমিন ড্যাশবোর্ড',
      'Student Home': 'শিক্ষার্থী হোম',
      'Teacher Home': 'শিক্ষক হোম',
      'Welcome': 'স্বাগতম',
      'Quick access': 'দ্রুত প্রবেশ',
      'My Profile': 'আমার প্রোফাইল',
      'Profile': 'প্রোফাইল',
      'Settings': 'সেটিংস',
      'Change theme': 'থিম পরিবর্তন',
      'Light / dark mode': 'লাইট / ডার্ক মোড',
      'Notifications': 'নোটিফিকেশন',
      'Log out': 'লগআউট',
      'Logout': 'লগআউট',
      'Manage Users': 'ব্যবহারকারী পরিচালনা',
      'Users': 'ব্যবহারকারী',
      'Roles': 'ভূমিকা',
      'Courses': 'কোর্সসমূহ',
      'Assignments': 'অ্যাসাইনমেন্ট',
      'Routine': 'রুটিন',
      'Calendar': 'ক্যালেন্ডার',
      'Academic Calendar': 'একাডেমিক ক্যালেন্ডার',
      'Previous month': 'আগের মাস',
      'Next month': 'পরের মাস',
      'No events this month.': 'এই মাসে কোনো ইভেন্ট নেই।',
      'Could not refresh calendar': 'ক্যালেন্ডার আপডেট করা যায়নি',
      'Add event': 'ইভেন্ট যোগ করুন',
      'Add calendar event': 'ক্যালেন্ডার ইভেন্ট যোগ করুন',
      'Edit calendar event': 'ক্যালেন্ডার ইভেন্ট সম্পাদনা',
      'Event title': 'ইভেন্টের শিরোনাম',
      'Event type': 'ইভেন্টের ধরন',
      'Starts': 'শুরু',
      'Ends': 'শেষ',
      'Location (optional)': 'স্থান (ঐচ্ছিক)',
      'Description (optional)': 'বিবরণ (ঐচ্ছিক)',
      'All-day event': 'সারাদিনের ইভেন্ট',
      'Publish to students and teachers': 'শিক্ষার্থী ও শিক্ষকদের জন্য প্রকাশ',
      'No academic calendar events have been published yet.': 'এখনো কোনো একাডেমিক ক্যালেন্ডার ইভেন্ট প্রকাশ করা হয়নি।',
      'Calendar event saved.': 'ক্যালেন্ডার ইভেন্ট সংরক্ষিত হয়েছে।',
      'Enter an event title': 'ইভেন্টের শিরোনাম লিখুন',
      'Delete event?': 'ইভেন্টটি মুছে ফেলবেন?',
      'Draft / not published': 'খসড়া / প্রকাশিত নয়',
      'Academic': 'একাডেমিক', 'Exam': 'পরীক্ষা', 'Admission': 'ভর্তি', 'Registration': 'রেজিস্ট্রেশন', 'Holiday': 'ছুটি', 'Other': 'অন্যান্য',
      'events': 'টি ইভেন্ট',
      'Results': 'ফলাফল',
      'Notices': 'নোটিশ',
      'CR Announcements': 'সিআর ঘোষণা',
      'Submit CR announcement': 'সিআর ঘোষণা জমা দিন',
      'Title': 'শিরোনাম',
      'Announcement details': 'ঘোষণার বিস্তারিত',
      'Your announcement will be reviewed by an administrator before it becomes public.': 'প্রকাশের আগে আপনার ঘোষণাটি অ্যাডমিন যাচাই করবেন।',
      'Submit for review': 'যাচাইয়ের জন্য জমা দিন',
      'Sent for admin review.': 'অ্যাডমিন যাচাইয়ের জন্য জমা হয়েছে।',
      'Appoint CR representative': 'সিআর প্রতিনিধি নিয়োগ করুন',
      'Student ID / Login ID': 'শিক্ষার্থী আইডি / লগইন আইডি',
      'Appoint': 'নিয়োগ করুন',
      'CR Representatives': 'সিআর প্রতিনিধিরা',
      'No CR representatives appointed yet.': 'এখনো কোনো সিআর প্রতিনিধি নিয়োগ করা হয়নি।',
      'Remove appointment': 'নিয়োগ বাতিল করুন',
      'CR announcements are submitted by appointed class representatives. You can read published announcements here.': 'নিযুক্ত শ্রেণি প্রতিনিধিরা সিআর ঘোষণা জমা দেন। এখানে প্রকাশিত ঘোষণা দেখতে পারবেন।',
      'Pending review': 'যাচাইয়ের অপেক্ষায়',
      'No CR announcements yet.': 'এখনো কোনো সিআর ঘোষণা নেই।',
      'Reject': 'প্রত্যাখ্যান',
      'Approve & publish': 'অনুমোদন ও প্রকাশ',
      'New announcement': 'নতুন ঘোষণা',
      'Moderation': 'মডারেশন',
      'Directory': 'ডিরেক্টরি',
      'Class Routine': 'ক্লাস রুটিন',
      'Attendance': 'উপস্থিতি',
      'My Classes': 'আমার ক্লাস',
      'My Results': 'আমার ফলাফল',
      'Enter Marks': 'নম্বর প্রদান',
      'Marks': 'নম্বর',
      'Updates': 'আপডেট',
      'More': 'আরও',
      'Classes': 'ক্লাসসমূহ',
      'Your teaching space': 'আপনার পাঠদানের স্থান',
      'Manage classes and keep track of your students.': 'ক্লাস পরিচালনা করুন এবং শিক্ষার্থীদের অগ্রগতি দেখুন।',
      "Today's classes": 'আজকের ক্লাস',
      'Your assigned class schedule will appear here when published.': 'প্রকাশিত হলে আপনার নির্ধারিত ক্লাসের সময়সূচি এখানে দেখা যাবে।',
      'Assigned courses': 'নির্ধারিত কোর্স',
      'Take attendance': 'উপস্থিতি নিন',
      'Open menu': 'মেনু খুলুন',
      'Account Management': 'অ্যাকাউন্ট ব্যবস্থাপনা',
      'Course Management': 'কোর্স ব্যবস্থাপনা',
      'Teacher Assignment': 'শিক্ষক নিয়োগ',
      'Result Management': 'ফলাফল ব্যবস্থাপনা',
      'Language Settings': 'ভাষা সেটিংস',
      'Change language': 'ভাষা পরিবর্তন করুন',
      'Choose language': 'ভাষা নির্বাচন করুন',
      'Unable to connect to Campus Barta.': 'Campus Barta-তে সংযোগ করা যাচ্ছে না।',
      'Retry': 'আবার চেষ্টা করুন',
      'Welcome back': 'আবারও স্বাগতম',
      'Email address': 'ইমেইল ঠিকানা',
      'Password': 'পাসওয়ার্ড',
      'Login': 'লগইন',
      'Forgot password?': 'পাসওয়ার্ড ভুলে গেছেন?',
      'Campus Barta': 'ক্যাম্পাস বার্তা',
      'Save': 'সংরক্ষণ করুন',
      'Cancel': 'বাতিল',
      'Search': 'অনুসন্ধান',
      'Name': 'নাম',
      'Email': 'ইমেইল',
      'Department': 'বিভাগ',
      'Semester': 'সেমিস্টার',
      'Batch': 'ব্যাচ',
      'Student ID': 'শিক্ষার্থী আইডি',
      'Teacher ID': 'শিক্ষক আইডি',
      'No data found': 'কোনো তথ্য পাওয়া যায়নি',
      'Loading...': 'লোড হচ্ছে...',
      'Something went wrong. Please try again.': 'সমস্যা হয়েছে। অনুগ্রহ করে আবার চেষ্টা করুন।',
      'GPA history': 'জিপিএ ইতিহাস',
      'No published results yet.': 'এখনো কোনো প্রকাশিত ফলাফল নেই।',
      'Results appear here after the Controller of Examination publishes them.': 'পরীক্ষা নিয়ন্ত্রক ফলাফল প্রকাশ করার পর এখানে দেখা যাবে।',
      'Download marksheet (PDF)': 'মার্কশিট ডাউনলোড (PDF)',
      'The marksheet is available once every course of this semester is published.': 'এই সেমিস্টারের সব কোর্সের ফলাফল প্রকাশিত হলে মার্কশিট পাওয়া যাবে।',
      'Credits earned': 'অর্জিত ক্রেডিট',
      'Your CGPA is below 2.20, the minimum for good standing. Please talk to your adviser.': 'আপনার CGPA ২.২০-এর কম, যা সন্তোষজনক অবস্থানের ন্যূনতম সীমা। অনুগ্রহ করে আপনার উপদেষ্টার সঙ্গে কথা বলুন।',
      'Search teacher by name': 'শিক্ষকের নাম দিয়ে খুঁজুন',
      'All': 'সব',
      'No teachers found': 'কোনো শিক্ষক পাওয়া যায়নি',
      'Admin': 'অ্যাডমিন',
      'Administrator': 'প্রশাসক',
      'Student · Campus Barta': 'শিক্ষার্থী · ক্যাম্পাস বার্তা',
      'Teacher · Campus Barta': 'শিক্ষক · ক্যাম্পাস বার্তা',
      'Controller of Examination Office': 'পরীক্ষা নিয়ন্ত্রকের কার্যালয়',
      'University administration at a glance': 'বিশ্ববিদ্যালয় প্রশাসনের সারসংক্ষেপ',
      'Pending results': 'অপ্রকাশিত ফলাফল',
      'Approvals': 'অনুমোদন',
      'Reports': 'রিপোর্ট',
      'Manage': 'পরিচালনা',
      'Needs attention': 'যেসব বিষয়ে মনোযোগ প্রয়োজন',
      'Live queue': 'সাম্প্রতিক তালিকা',
      'No pending items to display': 'দেখানোর মতো কোনো pending কাজ নেই',
      'Pending results and correction requests will appear here when the admin API is connected.': 'Admin API যুক্ত হলে অপ্রকাশিত ফলাফল ও সংশোধনের অনুরোধ এখানে দেখা যাবে।',
      'Create account': 'অ্যাকাউন্ট তৈরি করুন',
      'Full name': 'সম্পূর্ণ নাম',
      'University email': 'বিশ্ববিদ্যালয়ের ইমেইল',
      'Change password': 'পাসওয়ার্ড পরিবর্তন',
      'Theme': 'থিম',
      'System': 'সিস্টেম',
      'Light': 'লাইট',
      'Dark': 'ডার্ক',
      'Choose theme': 'থিম নির্বাচন করুন',
      'Log out?': 'লগআউট করবেন?',
      'You will need to sign in again.': 'আবার প্রবেশ করতে আপনাকে লগইন করতে হবে।',
      'First time here? Set your password': 'প্রথমবার? আপনার পাসওয়ার্ড সেট করুন',
      'Your campus, connected.': 'আপনার ক্যাম্পাস, এখন আরও কাছে।',
      'Chandpur Science and Technology University': 'চাঁদপুর বিজ্ঞান ও প্রযুক্তি বিশ্ববিদ্যালয়',
      'My profile': 'আমার প্রোফাইল',
      'Audit log': 'অডিট লগ',
      'Track who changed academic records': 'একাডেমিক রেকর্ডে কে পরিবর্তন করেছেন তা দেখুন',
      'Content': 'কনটেন্ট',
      'Question Bank': 'প্রশ্নব্যাংক',
      'Clubs': 'ক্লাবসমূহ',
      'My classes': 'আমার ক্লাস',
      'Marks Upload': 'নম্বর আপলোড',
      'Account': 'অ্যাকাউন্ট',
      'Preferences': 'পছন্দসমূহ',
      'Continue': 'চালিয়ে যান',
      'Choose your language': 'ভাষা নির্বাচন করুন',
      'Use the app in English': 'অ্যাপটি ইংরেজিতে ব্যবহার করুন',
      'Select your preferred language for Campus Barta.': 'Campus Barta ব্যবহারের জন্য আপনার পছন্দের ভাষা নির্বাচন করুন।',
    };
    return translations[value] ?? value;
  }

  static AppLocalizations of(BuildContext context) =>
      Localizations.of<AppLocalizations>(context, AppLocalizations)!;

  String get chooseLanguage => isBangla ? 'ভাষা নির্বাচন করুন' : 'Choose language';
  String get changeLanguage => isBangla ? 'ভাষা পরিবর্তন করুন' : 'Change language';
  String get language => isBangla ? 'ভাষা' : 'Language';
  String get settings => isBangla ? 'সেটিংস' : 'Settings';
  String get profile => isBangla ? 'প্রোফাইল' : 'Profile';
  String get home => isBangla ? 'হোম' : 'Home';
  String get users => isBangla ? 'ব্যবহারকারী' : 'Users';
  String get results => isBangla ? 'ফলাফল' : 'Results';
  String get logout => isBangla ? 'লগআউট' : 'Logout';
  String get retry => isBangla ? 'আবার চেষ্টা করুন' : 'Retry';
  String get unableToConnect => isBangla ? 'Campus Barta-তে সংযোগ করা যাচ্ছে না।' : 'Unable to connect to Campus Barta.';
  String get welcome => isBangla ? 'স্বাগতম' : 'Welcome';
  String get welcomeBack => isBangla ? 'আবারও স্বাগতম' : 'Welcome back';
  String get signInSubtitle => isBangla ? 'আপনার বিশ্ববিদ্যালয় অ্যাকাউন্ট দিয়ে প্রবেশ করুন' : 'Sign in with your university account';
  String get emailAddress => isBangla ? 'ইমেইল ঠিকানা' : 'Email address';
  String get password => isBangla ? 'পাসওয়ার্ড' : 'Password';
  String get forgotPassword => isBangla ? 'পাসওয়ার্ড ভুলে গেছেন?' : 'Forgot password?';
  String get login => isBangla ? 'লগইন' : 'Login';
  String get enterEmailPassword => isBangla ? 'ইমেইল ও পাসওয়ার্ড লিখুন।' : 'Enter your email and password.';
  String get enterRegisteredEmail => isBangla ? 'প্রথমে আপনার নিবন্ধিত ইমেইল লিখুন।' : 'Enter your registered email first.';
  String get connecting => isBangla ? 'Campus Barta-তে সংযোগ করা হচ্ছে...' : 'Connecting to Campus Barta...';
  String get wakingServer => isBangla ? 'সার্ভার চালু হচ্ছে। অনুগ্রহ করে অপেক্ষা করুন...' : 'Waking up server. Please wait...';
  String get recoverySent => isBangla ? 'এই ইমেইলের জন্য অ্যাকাউন্ট থাকলে পাসওয়ার্ড পুনরুদ্ধারের লিংক পাঠানো হয়েছে। ইনবক্স ও স্প্যাম ফোল্ডার দেখুন।' : 'If an account exists for this email, a password recovery link has been sent. Check your inbox and spam folder.';
  String get showPassword => isBangla ? 'পাসওয়ার্ড দেখান' : 'Show password';
  String get hidePassword => isBangla ? 'পাসওয়ার্ড লুকান' : 'Hide password';
  String get changeTheme => isBangla ? 'থিম পরিবর্তন' : 'Change theme';
  String get secureAccount => isBangla ? 'আপনার অ্যাকাউন্ট সুরক্ষিত করুন' : 'Secure your account';
  String get changeTemporaryPassword => isBangla ? 'অস্থায়ী পাসওয়ার্ড পরিবর্তন করুন' : 'Change your temporary password';
  String get newPassword => isBangla ? 'নতুন পাসওয়ার্ড' : 'New password';
  String get confirmNewPassword => isBangla ? 'নতুন পাসওয়ার্ড নিশ্চিত করুন' : 'Confirm new password';
  String get passwordMinLength => isBangla ? 'কমপক্ষে ৮ অক্ষরের পাসওয়ার্ড ব্যবহার করুন।' : 'Use at least 8 characters.';
  String get changePasswordContinue => isBangla ? 'পাসওয়ার্ড পরিবর্তন করে এগিয়ে যান' : 'Change password and continue';
  String get passwordTooShort => isBangla ? 'পাসওয়ার্ড কমপক্ষে ৮ অক্ষরের হতে হবে।' : 'Password must contain at least 8 characters.';
  String get passwordsMismatch => isBangla ? 'পাসওয়ার্ড দুটি মেলেনি।' : 'The passwords do not match.';
  String get passwordUpdateUnconfirmed => isBangla ? 'পাসওয়ার্ড পরিবর্তন নিশ্চিত করা যায়নি। আবার চেষ্টা করুন।' : 'Password update is not confirmed. Please try again.';

}

class AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => const ['en', 'bn'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture<AppLocalizations>(AppLocalizations(locale));

  @override
  bool shouldReload(AppLocalizationsDelegate old) => false;
}
