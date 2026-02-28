import 'dart:core';

import 'package:email_validator/email_validator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_multi_formatter/formatters/masked_input_formatter.dart';
import 'package:get_it/get_it.dart';

import 'dart_wing/core/app_state.dart';
import 'dart_wing/gui/theme/dartwing_theme.dart';
import 'dart_wing/gui/widgets/base_scaffold.dart';

class PersonalInfoPage extends StatefulWidget {
  const PersonalInfoPage({super.key});

  @override
  _PersonalInfoPageState createState() => _PersonalInfoPageState();
}

class _PersonalInfoPageState extends State<PersonalInfoPage> {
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
      _errorMessage = "Enter valid email address";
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
          Expanded(child: Text("Personal info", textAlign: TextAlign.center)),
          InkWell(
            onTap: () {},
            child: Text(
              "Edit",
            ),
          )
        ]),
      ),
      body: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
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
          ],
        ),
      ),
    );
  }
}
