import 'package:flutter/material.dart';

class CleanTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData prefix;
  final TextInputType keyboardType;
  final bool obscureText;
  final Widget? suffix;

  const CleanTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.prefix,
    required this.keyboardType,
    required this.obscureText,
    required this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      style: const TextStyle(color: Color(0xFF0B1B3A)),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(color: Color(0xFF5C6C86)),
        hintStyle: const TextStyle(color: Color(0xFF9AA9C1)),
        prefixIcon: Icon(prefix, color: const Color(0xFF5C6C86)),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFFF6F9FF),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE1EAF6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF0B1B3A), width: 1.3),
        ),
      ),
    );
  }
}
