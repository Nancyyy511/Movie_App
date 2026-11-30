import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/constants/app_assets.dart';
import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/core/utils/ui_helpers.dart';
import 'package:movie/core/utils/validators.dart';
import 'package:movie/core/widgets/app_button.dart';
import 'package:movie/core/widgets/app_text_field.dart';
import 'package:movie/core/widgets/custom_app_bar.dart';
import 'package:movie/features/auth/presentation/cubit/forgot_password_cubit.dart';

class ForgetPasswordScreen extends StatefulWidget {
  const ForgetPasswordScreen({super.key});

  @override
  State<ForgetPasswordScreen> createState() => _ForgetPasswordScreenState();
}

class _ForgetPasswordScreenState extends State<ForgetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _verify() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    context.read<ForgotPasswordCubit>().sendResetEmail(_email.text);
  }

  void _onState(BuildContext context, ForgotPasswordState state) {
    switch (state) {
      case ForgotPasswordSuccess(:final message) ||
          ForgotPasswordFailure(:final message):
        showAppMessage(context, message);
      case ForgotPasswordInitial() || ForgotPasswordLoading():
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return BlocListener<ForgotPasswordCubit, ForgotPasswordState>(
      listener: _onState,
      child: Scaffold(
        appBar: const CustomAppBar(title: 'Forget Password'),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppDimens.screenPadding),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  // Illustration (replacement for the Figma SVG).
                  Image.asset(
                    AppAssets.forgotPassword,
                    width: width * 0.75,
                    height: width * 0.75,
                  ),
                  const SizedBox(height: 24),
                  AppTextField(
                    hint: 'Email',
                    prefixIcon: Icons.email,
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    validator: Validators.email,
                    onSubmitted: (_) => _verify(),
                  ),
                  const SizedBox(height: AppDimens.fieldGap),
                  BlocSelector<ForgotPasswordCubit, ForgotPasswordState, bool>(
                    selector: (state) => state is ForgotPasswordLoading,
                    builder: (context, isLoading) => AppButton(
                      text: 'Verify Email',
                      onPressed: _verify,
                      isLoading: isLoading,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
