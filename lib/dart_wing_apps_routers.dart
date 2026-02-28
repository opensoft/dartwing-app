import 'dart:io';

import 'package:dart_wing_mobile/add_user_info_page.dart';
import 'package:dart_wing_mobile/document_picker_page.dart';
import 'package:dart_wing_mobile/login_with_email_page.dart';
import 'package:dart_wing_mobile/personal_info_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import 'dart_wing/core/app_state.dart';
import 'dart_wing/core/logging/i_logger.dart';
import 'dart_wing/gui/base_apps_routers.dart';
import 'home_page.dart';
import 'login_page.dart';
import 'otp_login_page.dart';

class DartWingAppsRouters extends BaseAppsRouters {
  static const String loginPage = 'loginPage';
  static const String homePage = 'homePage';
  static const String personalInfoPage = 'personalInfoPage';

  static const String loginWithEmailPage = 'loginWithEmailPage';
  static const String otpLoginPage = 'otpLoginPage';
  static const String addUserInfoPage = 'addUserInfoPage';

  static const String documentPickerPage = "documentPickerPage";

  @override
  static Future<dynamic> showScannerPage(BuildContext context, String pageTitle,
      {bool manualInputAllowed = true}) {
    return BaseAppsRouters.showScannerPage(context, pageTitle,
        manualInputAllowed: manualInputAllowed);
  }

  @override
  Route<dynamic> generateRouters(RouteSettings settings) {
    GetIt.I<ILogger>().info(
        "App version: ${GetIt.I<AppState>().applicationInfo.version} ${kIsWeb ? "WEB" : Platform.operatingSystem.toUpperCase()}, Page: ${settings.name}${settings.arguments != null && settings.arguments.toString().length < 200 ? ", arguments: ${settings.arguments}" : ""}");
    switch (settings.name) {
      case loginPage:
        return MaterialPageRoute(builder: (_) => const LoginPage());
      case homePage:
        return MaterialPageRoute(
            builder: (_) => HomePage(pageTitle: settings.arguments.toString()));
      case personalInfoPage:
        return MaterialPageRoute(builder: (_) => const PersonalInfoPage());
      case loginWithEmailPage:
        return MaterialPageRoute(builder: (_) => const LoginWithEmailPage());
      case otpLoginPage:
        return MaterialPageRoute(builder: (_) => const OtpLoginPage());
      case addUserInfoPage:
        return MaterialPageRoute(builder: (_) => const AddUserInfoPage());
      case documentPickerPage:
        return MaterialPageRoute(builder: (_) => const DocumentPickerPage());
      default:
        return super.generateRouters(settings);
    }
  }
}
