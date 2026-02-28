import 'dart:core';

import 'package:dart_wing_mobile/dart_wing_apps_routers.dart';
import 'package:email_validator/email_validator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_multi_formatter/formatters/masked_input_formatter.dart';
import 'package:get_it/get_it.dart';

import 'dart_wing/core/app_state.dart';
import 'dart_wing/gui/notification.dart';
import 'dart_wing/gui/theme/dartwing_theme.dart';
import 'dart_wing/gui/widgets/base_scaffold.dart';
import 'dart_wing/network/dart_wing/data/user.dart';
import 'dart_wing/network/interfaces/i_dart_wing_api.dart';

class AddUserInfoPage extends StatefulWidget {
  const AddUserInfoPage({super.key});

  @override
  _AddUserInfoPageState createState() => _AddUserInfoPageState();
}

class _AddUserInfoPageState extends State<AddUserInfoPage> {
  bool _loadingOverlayEnabled = false;
  final _focusNode = FocusNode();

  AppState get _appState => GetIt.I<AppState>();

  late final TextEditingController _firstNameController = TextEditingController(
      text: _appState.applicationInfo.username.split(" ").first);
  late final TextEditingController _lastNameController = TextEditingController(
      text: _appState.applicationInfo.username.split(" ").last);
  late final TextEditingController _emailController =
      TextEditingController(text: _appState.applicationInfo.userEmail);
  final TextEditingController _cellPhoneController = TextEditingController();
  String? _errorMessage;

  _checkEmailAddress(String email) {
    if (EmailValidator.validate(email)) {
      _errorMessage = null;
    } else {
      _errorMessage = "Please enter a valid email address";
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => FocusScope.of(context).requestFocus(_focusNode));
  }

  @override
  Widget build(BuildContext context) {
    final theme = DartwingTheme.of(context);

    return BaseScaffold(
      loadingOverlayEnabled: _loadingOverlayEnabled,
      appBar: AppBar(
        backgroundColor: theme.lightBackgroundColor,
        title: Row(children: [
          Expanded(
              child: Text("Welcome to DartWing", textAlign: TextAlign.center)),
        ]),
      ),
      body: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  "Let's finish setting up your account",
                  style: const TextStyle(fontSize: 16),
                )),
            Flexible(
                child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: TextFormField(
                      controller: _firstNameController,
                      decoration: InputDecoration(
                        labelText: "First Name",
                        hintText: "[Firstname]",
                        border: const OutlineInputBorder(),
                      ),
                    ))),
            Flexible(
                child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: TextFormField(
                      controller: _lastNameController,
                      decoration: InputDecoration(
                        labelText: "Last Name",
                        hintText: "[Lastname]",
                        border: const OutlineInputBorder(),
                      ),
                    ))),
            Flexible(
                child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: TextFormField(
                      keyboardType: TextInputType.emailAddress,
                      controller: _emailController,
                      decoration: InputDecoration(
                        labelText: "Personal Email",
                        hintText: "E-mail",
                        errorText: _errorMessage,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (text) {
                        _checkEmailAddress(_emailController.text);
                      },
                    ))),
            Flexible(
                child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: TextFormField(
                      keyboardType: TextInputType.phone,
                      controller: _cellPhoneController,
                      autocorrect: false,
                      inputFormatters: [
                        MaskedInputFormatter('+# #### ### ###')
                      ],
                      decoration: InputDecoration(
                        labelText: "Cell Phone",
                        hintText: "[Cell Phone]",
                        border: const OutlineInputBorder(),
                      ),
                    ))),
            Padding(
                padding: const EdgeInsets.all(10),
                child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange[200],
                      minimumSize: const Size.fromHeight(60),
                    ),
                    onPressed: _errorMessage == null &&
                            _emailController.text.isNotEmpty &&
                            _firstNameController.text.isNotEmpty &&
                            _lastNameController.text.isNotEmpty
                        ? () {
                            User user = User();
                            user.firstName = _firstNameController.text;
                            user.lastName = _lastNameController.text;
                            user.email = _emailController.text;
                            if (_cellPhoneController.text.isNotEmpty) {
                              user.phoneNumber = _cellPhoneController.text;
                            }
                            GetIt.I<IDartWingApi>()
                                .createUser(user)
                                .then((user) {
                              Navigator.of(context).pop(user);
                            }).catchError((e) {
                              setState(() {
                                _loadingOverlayEnabled = false;
                              });
                              Navigator.of(context)
                                  .pop(user); // TODO: remove it
                              showWarningNotification(context, e.toString());
                            });
                          }
                        : null,
                    child: Row(children: [
                      Expanded(
                        child: Text(
                          "Done",
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 18),
                        ),
                      )
                    ]))),
          ],
        ),
      ),
    );
  }
}
