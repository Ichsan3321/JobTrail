import 'package:flutter/material.dart';

import '../core/constants/app_tokens.dart';
import '../core/theme/app_palette.dart';

class InputField extends StatelessWidget {
  const InputField({
    super.key,
    required this.label,
    required this.controller,
    this.validator,
    this.keyboardType,
    this.maxLines = 1,
    this.enabled = true,
    this.focusNode,
    this.onChanged,
    this.helperText,
    this.obscureText = false,
    this.suffixIcon,
  }) : search = false;

  const InputField.search({
    super.key,
    required this.label,
    required this.controller,
    this.focusNode,
    this.onChanged,
    this.suffixIcon,
    this.enabled = true,
  }) : search = true,
       maxLines = 1,
       validator = null,
       keyboardType = TextInputType.text,
       helperText = null,
       obscureText = false;

  final String label;
  final TextEditingController controller;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final int maxLines;
  final bool enabled;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final String? helperText;
  final bool obscureText;
  final Widget? suffixIcon;
  final bool search;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    validator: validator,
    keyboardType: keyboardType,
    textInputAction: search ? TextInputAction.search : null,
    maxLines: maxLines,
    enabled: enabled,
    focusNode: focusNode,
    onChanged: onChanged,
    obscureText: obscureText,
    decoration: InputDecoration(
      labelText: label,
      helperText: helperText,
      errorMaxLines: 3,
      helperMaxLines: 3,
      prefixIcon: search ? const Icon(Icons.search) : null,
      suffixIcon: suffixIcon,
      focusedBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.button)),
        borderSide: BorderSide(
          color: AppPalette.of(context).focus,
          width: AppControl.focusWidth,
        ),
      ),
      // Keep field error feedback visible and use a thicker ring on focus.
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.button)),
        borderSide: BorderSide(
          color: AppPalette.of(context).error,
          width: AppControl.focusWidth,
        ),
      ),
    ),
  );
}
